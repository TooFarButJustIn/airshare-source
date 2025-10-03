import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:path/path.dart' as path;
import '../models/group_model.dart';
import '../models/device_model.dart';
import 'transfer_service.dart';
import 'network_service.dart';

class GroupShareService extends ChangeNotifier {
  static const int maxConcurrentTransfers = 3;
  static const Duration connectionTimeout = Duration(seconds: 10);
  static const Duration transferTimeout = Duration(minutes: 5);

  final TransferService _transferService;
  final NetworkService _networkService;
  final Map<String, GroupShareSession> _activeSessions = {};
  final Map<String, GroupSharePreset> _presets = {};
  final List<GroupShareSession> _sessionHistory = [];

  GroupShareService(this._transferService, this._networkService);

  // Getters
  List<GroupShareSession> get activeSessions => _activeSessions.values.toList();
  List<GroupShareSession> get sessionHistory => List.unmodifiable(_sessionHistory);
  List<GroupSharePreset> get presets => _presets.values.toList();

  /// Start a group share session to multiple devices
  Future<GroupShareSession> startGroupShare({
    required String sessionName,
    required List<String> filePaths,
    required List<Device> targetDevices,
  }) async {
    if (filePaths.isEmpty) {
      throw ArgumentError('No files selected for sharing');
    }
    if (targetDevices.isEmpty) {
      throw ArgumentError('No target devices selected');
    }

    final sessionId = const Uuid().v4();
    final deviceMap = <String, GroupShareDevice>{};
    
    // Convert devices to GroupShareDevice objects
    for (final device in targetDevices) {
      deviceMap[device.id] = GroupShareDevice.fromDevice(device);
    }

    final session = GroupShareSession(
      id: sessionId,
      name: sessionName,
      hostId: _networkService.deviceId,
      hostName: _networkService.deviceName,
      createdAt: DateTime.now(),
      filePaths: filePaths,
      targetDevices: deviceMap,
      status: GroupShareStatus.preparing,
    );

    _activeSessions[sessionId] = session;
    notifyListeners();

    // Start the group share process
    _executeGroupShare(session);

    return session;
  }

  /// Execute the group sharing process
  Future<void> _executeGroupShare(GroupShareSession session) async {
    try {
      session.status = GroupShareStatus.broadcasting;
      notifyListeners();

      // Create a semaphore to limit concurrent transfers
      final semaphore = Semaphore(maxConcurrentTransfers);
      final futures = <Future>[];

      // Start transfers to all devices
      for (final device in session.targetDevices.values) {
        final future = semaphore.acquire().then((_) async {
          try {
            await _transferToDevice(session, device);
          } finally {
            semaphore.release();
          }
        });
        futures.add(future);
      }

      // Wait for all transfers to complete
      await Future.wait(futures);

      // Update session status
      if (session.completedDevices == session.totalDevices) {
        session.status = GroupShareStatus.completed;
      } else if (session.completedDevices > 0) {
        session.status = GroupShareStatus.completed; // Partial success
      } else {
        session.status = GroupShareStatus.failed;
      }

      // Move to history
      _sessionHistory.insert(0, session);
      if (_sessionHistory.length > 50) {
        _sessionHistory.removeLast();
      }

      session.updateOverallProgress();
      notifyListeners();

    } catch (e) {
      session.status = GroupShareStatus.failed;
      session.errorMessage = e.toString();
      notifyListeners();
    }
  }

  /// Transfer files to a specific device
  Future<void> _transferToDevice(GroupShareSession session, GroupShareDevice device) async {
    try {
      device.status = DeviceShareStatus.connecting;
      device.startedAt = DateTime.now();
      notifyListeners();

      // Test connection to device
      final socket = await Socket.connect(
        device.address,
        device.port,
        timeout: connectionTimeout,
      );
      await socket.close();

      device.status = DeviceShareStatus.transferring;
      notifyListeners();

      // Transfer each file
      for (int i = 0; i < session.filePaths.length; i++) {
        final filePath = session.filePaths[i];
        final fileName = path.basename(filePath);
        
        device.currentFileName = fileName;
        device.currentFileIndex = i;
        notifyListeners();

        // Create file item for transfer
        final file = File(filePath);
        final fileItem = FileItem(
          name: fileName,
          path: filePath,
          size: await file.length(),
          mimeType: _getFileType(fileName),
          lastModified: await file.lastModified(),
        );

        // Start transfer with progress tracking
        final targetDevice = Device(
          id: device.deviceId,
          name: device.deviceName,
          type: device.deviceType,
          address: device.address,
          port: device.port,
          lastSeen: DateTime.now(),
        );
        
        await for (final progress in _transferService.sendFiles([fileItem], targetDevice)) {
          // Calculate overall progress for this device
          final fileProgress = (i + progress.progress) / session.filePaths.length;
          device.progress = fileProgress;
          session.updateOverallProgress();
          notifyListeners();
          
          if (progress.status == TransferStatus.failed) {
            throw Exception(progress.error ?? 'Transfer failed');
          }
        }
      }

      // Transfer completed successfully
      device.status = DeviceShareStatus.completed;
      device.progress = 1.0;
      device.completedAt = DateTime.now();
      session.updateOverallProgress();
      notifyListeners();

    } catch (e) {
      device.status = DeviceShareStatus.failed;
      device.errorMessage = e.toString();
      debugPrint('Transfer to ${device.deviceName} failed: $e');
      session.updateOverallProgress();
      notifyListeners();
    }
  }

  /// Cancel a group share session
  Future<void> cancelGroupShare(String sessionId) async {
    final session = _activeSessions[sessionId];
    if (session == null) return;

    session.status = GroupShareStatus.cancelled;
    
    // Cancel all device transfers
    for (final device in session.targetDevices.values) {
      if (device.status == DeviceShareStatus.pending ||
          device.status == DeviceShareStatus.connecting ||
          device.status == DeviceShareStatus.transferring) {
        device.status = DeviceShareStatus.cancelled;
      }
    }

    notifyListeners();
  }

  /// Retry failed transfers in a session
  Future<void> retryFailedTransfers(String sessionId) async {
    final session = _activeSessions[sessionId];
    if (session == null) return;

    final failedDevices = session.targetDevices.values
        .where((d) => d.status == DeviceShareStatus.failed)
        .toList();

    if (failedDevices.isEmpty) return;

    // Reset failed devices
    for (final device in failedDevices) {
      device.status = DeviceShareStatus.pending;
      device.progress = 0.0;
      device.errorMessage = null;
      device.currentFileName = null;
      device.currentFileIndex = null;
    }

    session.status = GroupShareStatus.broadcasting;
    notifyListeners();

    // Retry transfers
    final semaphore = Semaphore(maxConcurrentTransfers);
    final futures = <Future>[];

    for (final device in failedDevices) {
      final future = semaphore.acquire().then((_) async {
        try {
          await _transferToDevice(session, device);
        } finally {
          semaphore.release();
        }
      });
      futures.add(future);
    }

    await Future.wait(futures);
    session.updateOverallProgress();
    notifyListeners();
  }

  /// Save a group of devices as a preset
  Future<void> savePreset({
    required String name,
    required String description,
    required List<String> deviceIds,
  }) async {
    final presetId = const Uuid().v4();
    final preset = GroupSharePreset(
      id: presetId,
      name: name,
      description: description,
      deviceIds: deviceIds,
      createdAt: DateTime.now(),
      lastUsed: DateTime.now(),
    );

    _presets[presetId] = preset;
    notifyListeners();
    
    // TODO: Persist to storage
  }

  /// Delete a preset
  Future<void> deletePreset(String presetId) async {
    _presets.remove(presetId);
    notifyListeners();
    
    // TODO: Remove from storage
  }

  /// Update preset last used time
  void updatePresetUsage(String presetId) {
    final preset = _presets[presetId];
    if (preset != null) {
      _presets[presetId] = GroupSharePreset(
        id: preset.id,
        name: preset.name,
        description: preset.description,
        deviceIds: preset.deviceIds,
        createdAt: preset.createdAt,
        lastUsed: DateTime.now(),
      );
      notifyListeners();
    }
  }

  /// Get devices for a preset that are currently available
  List<Device> getAvailableDevicesForPreset(String presetId) {
    final preset = _presets[presetId];
    if (preset == null) return [];

    final availableDevices = _networkService.discoveredDevices;
    return availableDevices
        .where((device) => preset.deviceIds.contains(device.id))
        .toList();
  }

  /// Clear session history
  void clearHistory() {
    _sessionHistory.clear();
    notifyListeners();
  }

  /// Remove a session from active sessions
  void removeActiveSession(String sessionId) {
    _activeSessions.remove(sessionId);
    notifyListeners();
  }

  String _getFileType(String fileName) {
    final extension = path.extension(fileName).toLowerCase();
    if (['.jpg', '.jpeg', '.png', '.gif', '.bmp', '.webp'].contains(extension)) {
      return 'image';
    } else if (['.mp4', '.avi', '.mov', '.mkv', '.wmv'].contains(extension)) {
      return 'video';
    } else if (['.mp3', '.wav', '.flac', '.aac', '.ogg'].contains(extension)) {
      return 'audio';
    } else if (['.pdf', '.doc', '.docx', '.txt', '.rtf'].contains(extension)) {
      return 'document';
    }
    return 'file';
  }
}

/// Simple semaphore implementation for limiting concurrent operations
class Semaphore {
  final int maxCount;
  int _currentCount;
  final Queue<Completer<void>> _waitQueue = Queue<Completer<void>>();

  Semaphore(this.maxCount) : _currentCount = maxCount;

  Future<void> acquire() async {
    if (_currentCount > 0) {
      _currentCount--;
      return;
    }

    final completer = Completer<void>();
    _waitQueue.add(completer);
    return completer.future;
  }

  void release() {
    if (_waitQueue.isNotEmpty) {
      final completer = _waitQueue.removeFirst();
      completer.complete();
    } else {
      _currentCount++;
    }
  }
}
