import 'dart:convert';
import 'dart:io';
import 'device_model.dart';

enum GroupShareStatus {
  preparing,
  broadcasting,
  completed,
  failed,
  cancelled,
}

enum DeviceShareStatus {
  pending,
  connecting,
  transferring,
  completed,
  failed,
  cancelled,
}

class GroupShareSession {
  final String id;
  final String name;
  final String hostId;
  final String hostName;
  final DateTime createdAt;
  final List<String> filePaths;
  final Map<String, GroupShareDevice> targetDevices;
  GroupShareStatus status;
  double overallProgress;
  String? errorMessage;

  GroupShareSession({
    required this.id,
    required this.name,
    required this.hostId,
    required this.hostName,
    required this.createdAt,
    required this.filePaths,
    required this.targetDevices,
    this.status = GroupShareStatus.preparing,
    this.overallProgress = 0.0,
    this.errorMessage,
  });

  int get totalDevices => targetDevices.length;
  int get completedDevices => targetDevices.values.where((d) => d.status == DeviceShareStatus.completed).length;
  int get failedDevices => targetDevices.values.where((d) => d.status == DeviceShareStatus.failed).length;
  int get pendingDevices => targetDevices.values.where((d) => d.status == DeviceShareStatus.pending).length;

  bool get isCompleted => completedDevices == totalDevices;
  bool get hasFailures => failedDevices > 0;

  void updateOverallProgress() {
    if (targetDevices.isEmpty) {
      overallProgress = 0.0;
      return;
    }

    double totalProgress = 0.0;
    for (final device in targetDevices.values) {
      totalProgress += device.progress;
    }
    overallProgress = totalProgress / targetDevices.length;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'host_id': hostId,
      'host_name': hostName,
      'created_at': createdAt.millisecondsSinceEpoch,
      'file_paths': filePaths,
      'target_devices': targetDevices.map((key, value) => MapEntry(key, value.toJson())),
      'status': status.index,
      'overall_progress': overallProgress,
      'error_message': errorMessage,
    };
  }

  factory GroupShareSession.fromJson(Map<String, dynamic> json) {
    final devicesMap = <String, GroupShareDevice>{};
    final devicesJson = json['target_devices'] as Map<String, dynamic>;
    
    for (final entry in devicesJson.entries) {
      devicesMap[entry.key] = GroupShareDevice.fromJson(entry.value);
    }

    return GroupShareSession(
      id: json['id'],
      name: json['name'],
      hostId: json['host_id'],
      hostName: json['host_name'],
      createdAt: DateTime.fromMillisecondsSinceEpoch(json['created_at']),
      filePaths: List<String>.from(json['file_paths']),
      targetDevices: devicesMap,
      status: GroupShareStatus.values[json['status']],
      overallProgress: json['overall_progress']?.toDouble() ?? 0.0,
      errorMessage: json['error_message'],
    );
  }
}

class GroupShareDevice {
  final String deviceId;
  final String deviceName;
  final DeviceType deviceType;
  final InternetAddress address;
  final int port;
  DeviceShareStatus status;
  double progress;
  String? currentFileName;
  int? currentFileIndex;
  String? errorMessage;
  DateTime? startedAt;
  DateTime? completedAt;

  GroupShareDevice({
    required this.deviceId,
    required this.deviceName,
    required this.deviceType,
    required this.address,
    required this.port,
    this.status = DeviceShareStatus.pending,
    this.progress = 0.0,
    this.currentFileName,
    this.currentFileIndex,
    this.errorMessage,
    this.startedAt,
    this.completedAt,
  });

  factory GroupShareDevice.fromDevice(Device device) {
    return GroupShareDevice(
      deviceId: device.id,
      deviceName: device.name,
      deviceType: device.type,
      address: device.address!,
      port: device.port,
    );
  }

  Duration? get transferDuration {
    if (startedAt == null) return null;
    final endTime = completedAt ?? DateTime.now();
    return endTime.difference(startedAt!);
  }

  Map<String, dynamic> toJson() {
    return {
      'device_id': deviceId,
      'device_name': deviceName,
      'device_type': deviceType.index,
      'address': address.address,
      'port': port,
      'status': status.index,
      'progress': progress,
      'current_file_name': currentFileName,
      'current_file_index': currentFileIndex,
      'error_message': errorMessage,
      'started_at': startedAt?.millisecondsSinceEpoch,
      'completed_at': completedAt?.millisecondsSinceEpoch,
    };
  }

  factory GroupShareDevice.fromJson(Map<String, dynamic> json) {
    return GroupShareDevice(
      deviceId: json['device_id'],
      deviceName: json['device_name'],
      deviceType: DeviceType.values[json['device_type']],
      address: InternetAddress(json['address']),
      port: json['port'],
      status: DeviceShareStatus.values[json['status']],
      progress: json['progress']?.toDouble() ?? 0.0,
      currentFileName: json['current_file_name'],
      currentFileIndex: json['current_file_index'],
      errorMessage: json['error_message'],
      startedAt: json['started_at'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(json['started_at'])
          : null,
      completedAt: json['completed_at'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(json['completed_at'])
          : null,
    );
  }
}

class GroupSharePreset {
  final String id;
  final String name;
  final String description;
  final List<String> deviceIds;
  final DateTime createdAt;
  final DateTime lastUsed;

  GroupSharePreset({
    required this.id,
    required this.name,
    required this.description,
    required this.deviceIds,
    required this.createdAt,
    required this.lastUsed,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'device_ids': deviceIds,
      'created_at': createdAt.millisecondsSinceEpoch,
      'last_used': lastUsed.millisecondsSinceEpoch,
    };
  }

  factory GroupSharePreset.fromJson(Map<String, dynamic> json) {
    return GroupSharePreset(
      id: json['id'],
      name: json['name'],
      description: json['description'],
      deviceIds: List<String>.from(json['device_ids']),
      createdAt: DateTime.fromMillisecondsSinceEpoch(json['created_at']),
      lastUsed: DateTime.fromMillisecondsSinceEpoch(json['last_used']),
    );
  }
}
