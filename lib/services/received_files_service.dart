import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:uuid/uuid.dart';
import '../models/received_file_model.dart';

class ReceivedFilesService with ChangeNotifier {
  static const String _metadataFileName = 'received_files.json';
  
  List<ReceivedFile> _receivedFiles = [];
  String? _receivedFilesDirectory;
  bool _isInitialized = false;

  List<ReceivedFile> get receivedFiles => List.unmodifiable(_receivedFiles);
  String? get receivedFilesDirectory => _receivedFilesDirectory;
  bool get isInitialized => _isInitialized;

  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      final directory = await getApplicationDocumentsDirectory();
      _receivedFilesDirectory = path.join(directory.path, 'AirShare', 'Received');
      await Directory(_receivedFilesDirectory!).create(recursive: true);
      
      await _loadReceivedFiles();
      _isInitialized = true;
      notifyListeners();
    } catch (e) {
      debugPrint('Error initializing ReceivedFilesService: $e');
    }
  }

  Future<void> _loadReceivedFiles() async {
    if (_receivedFilesDirectory == null) return;

    try {
      final metadataFile = File(path.join(_receivedFilesDirectory!, _metadataFileName));
      
      if (await metadataFile.exists()) {
        final jsonString = await metadataFile.readAsString();
        final List<dynamic> jsonList = jsonDecode(jsonString);
        
        _receivedFiles = jsonList
            .map((json) => ReceivedFile.fromJson(json))
            .where((file) => file.exists) // Only keep files that still exist
            .toList();
        
        // Sort by received date (newest first)
        _receivedFiles.sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
      }
    } catch (e) {
      debugPrint('Error loading received files: $e');
      _receivedFiles = [];
    }
  }

  Future<void> _saveMetadata() async {
    if (_receivedFilesDirectory == null) return;

    try {
      final metadataFile = File(path.join(_receivedFilesDirectory!, _metadataFileName));
      final jsonList = _receivedFiles.map((file) => file.toJson()).toList();
      await metadataFile.writeAsString(jsonEncode(jsonList));
    } catch (e) {
      debugPrint('Error saving received files metadata: $e');
    }
  }

  Future<ReceivedFile> addReceivedFile({
    required String fileName,
    required String filePath,
    required int fileSize,
    required String mimeType,
    required String senderName,
    String? senderDeviceId,
    String? transferId,
  }) async {
    final receivedFile = ReceivedFile(
      id: const Uuid().v4(),
      name: fileName,
      path: filePath,
      size: fileSize,
      mimeType: mimeType,
      receivedAt: DateTime.now(),
      senderName: senderName,
      senderDeviceId: senderDeviceId,
      transferId: transferId,
    );

    _receivedFiles.insert(0, receivedFile); // Add to beginning (newest first)
    await _saveMetadata();
    notifyListeners();
    
    return receivedFile;
  }

  Future<void> removeReceivedFile(String fileId) async {
    final fileIndex = _receivedFiles.indexWhere((file) => file.id == fileId);
    if (fileIndex == -1) return;

    final file = _receivedFiles[fileIndex];
    
    // Delete the actual file
    try {
      final fileToDelete = File(file.path);
      if (await fileToDelete.exists()) {
        await fileToDelete.delete();
      }
    } catch (e) {
      debugPrint('Error deleting file: $e');
    }

    // Remove from list
    _receivedFiles.removeAt(fileIndex);
    await _saveMetadata();
    notifyListeners();
  }

  Future<void> clearAllReceivedFiles() async {
    // Delete all files
    for (final file in _receivedFiles) {
      try {
        final fileToDelete = File(file.path);
        if (await fileToDelete.exists()) {
          await fileToDelete.delete();
        }
      } catch (e) {
        debugPrint('Error deleting file ${file.name}: $e');
      }
    }

    _receivedFiles.clear();
    await _saveMetadata();
    notifyListeners();
  }

  List<ReceivedFile> getFilesBySender(String senderName) {
    return _receivedFiles.where((file) => file.senderName == senderName).toList();
  }

  List<ReceivedFile> getFilesByType(String type) {
    switch (type.toLowerCase()) {
      case 'image':
        return _receivedFiles.where((file) => file.isImage).toList();
      case 'video':
        return _receivedFiles.where((file) => file.isVideo).toList();
      case 'audio':
        return _receivedFiles.where((file) => file.isAudio).toList();
      case 'document':
        return _receivedFiles.where((file) => file.isDocument).toList();
      default:
        return _receivedFiles;
    }
  }

  int get totalFiles => _receivedFiles.length;
  
  int get totalSize => _receivedFiles.fold(0, (sum, file) => sum + file.size);
  
  String get totalSizeFormatted {
    final bytes = totalSize;
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  Future<void> refreshFiles() async {
    await _loadReceivedFiles();
    notifyListeners();
  }

  // Clean up files that no longer exist on disk
  Future<void> cleanupMissingFiles() async {
    final existingFiles = <ReceivedFile>[];
    
    for (final file in _receivedFiles) {
      if (file.exists) {
        existingFiles.add(file);
      }
    }
    
    if (existingFiles.length != _receivedFiles.length) {
      _receivedFiles = existingFiles;
      await _saveMetadata();
      notifyListeners();
    }
  }
}
