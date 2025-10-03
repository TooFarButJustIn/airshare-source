import 'dart:convert';
import 'dart:io';

enum RoomStatus {
  active,
  expired,
  closed,
}

enum ParticipantRole {
  host,
  participant,
}

class RoomParticipant {
  final String id;
  final String name;
  final String deviceType;
  final InternetAddress? address;
  final int port;
  final ParticipantRole role;
  final DateTime joinedAt;

  RoomParticipant({
    required this.id,
    required this.name,
    required this.deviceType,
    required this.address,
    required this.port,
    required this.role,
    required this.joinedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'device_type': deviceType,
      'address': address?.address,
      'port': port,
      'role': role.index,
      'joined_at': joinedAt.millisecondsSinceEpoch,
    };
  }

  factory RoomParticipant.fromJson(Map<String, dynamic> json, InternetAddress? address) {
    return RoomParticipant(
      id: json['id'],
      name: json['name'],
      deviceType: json['device_type'],
      address: address ?? (json['address'] != null ? InternetAddress(json['address']) : null),
      port: json['port'],
      role: ParticipantRole.values[json['role']],
      joinedAt: DateTime.fromMillisecondsSinceEpoch(json['joined_at']),
    );
  }
}

class Room {
  final String id;
  final String code;
  final String hostId;
  final String hostName;
  final DateTime createdAt;
  final DateTime expiresAt;
  final Map<String, RoomParticipant> participants;
  final List<RoomFileItem> sharedFiles;
  RoomStatus status;

  Room({
    required this.id,
    required this.code,
    required this.hostId,
    required this.hostName,
    required this.createdAt,
    required this.expiresAt,
    required this.participants,
    required this.sharedFiles,
    this.status = RoomStatus.active,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);
  
  Duration get timeRemaining {
    final now = DateTime.now();
    if (now.isAfter(expiresAt)) return Duration.zero;
    return expiresAt.difference(now);
  }

  int get participantCount => participants.length;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'code': code,
      'host_id': hostId,
      'host_name': hostName,
      'created_at': createdAt.millisecondsSinceEpoch,
      'expires_at': expiresAt.millisecondsSinceEpoch,
      'participants': participants.map((key, value) => MapEntry(key, value.toJson())),
      'shared_files': sharedFiles.map((file) => file.toJson()).toList(),
      'status': status.index,
    };
  }

  factory Room.fromJson(Map<String, dynamic> json) {
    final participantsMap = <String, RoomParticipant>{};
    final participantsJson = json['participants'] as Map<String, dynamic>;
    
    for (final entry in participantsJson.entries) {
      participantsMap[entry.key] = RoomParticipant.fromJson(entry.value, null);
    }

    final sharedFilesJson = json['shared_files'] as List<dynamic>;
    final sharedFiles = sharedFilesJson.map((fileJson) => RoomFileItem.fromJson(fileJson)).toList();

    return Room(
      id: json['id'],
      code: json['code'],
      hostId: json['host_id'],
      hostName: json['host_name'],
      createdAt: DateTime.fromMillisecondsSinceEpoch(json['created_at']),
      expiresAt: DateTime.fromMillisecondsSinceEpoch(json['expires_at']),
      participants: participantsMap,
      sharedFiles: sharedFiles,
      status: RoomStatus.values[json['status']],
    );
  }
}

class RoomFileItem {
  final String id;
  final String name;
  final int size;
  final String mimeType;
  final String uploaderId;
  final String uploaderName;
  final DateTime uploadedAt;
  final String? localPath; // For files we have locally
  bool isDownloaded;

  RoomFileItem({
    required this.id,
    required this.name,
    required this.size,
    required this.mimeType,
    required this.uploaderId,
    required this.uploaderName,
    required this.uploadedAt,
    this.localPath,
    this.isDownloaded = false,
  });

  String get sizeFormatted {
    if (size < 1024) return '${size}B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)}KB';
    if (size < 1024 * 1024 * 1024) return '${(size / (1024 * 1024)).toStringAsFixed(1)}MB';
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(1)}GB';
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'size': size,
      'mime_type': mimeType,
      'uploader_id': uploaderId,
      'uploader_name': uploaderName,
      'uploaded_at': uploadedAt.millisecondsSinceEpoch,
      'local_path': localPath,
      'is_downloaded': isDownloaded,
    };
  }

  factory RoomFileItem.fromJson(Map<String, dynamic> json) {
    return RoomFileItem(
      id: json['id'],
      name: json['name'],
      size: json['size'],
      mimeType: json['mime_type'],
      uploaderId: json['uploader_id'],
      uploaderName: json['uploader_name'],
      uploadedAt: DateTime.fromMillisecondsSinceEpoch(json['uploaded_at']),
      localPath: json['local_path'],
      isDownloaded: json['is_downloaded'] ?? false,
    );
  }
}

enum RoomMessageType {
  participantJoined,
  participantLeft,
  fileShared,
  fileDownloaded,
  roomExpiring,
  roomExpired,
}

class RoomMessage {
  final String id;
  final RoomMessageType type;
  final String content;
  final DateTime timestamp;
  final Map<String, dynamic>? data;

  RoomMessage({
    required this.id,
    required this.type,
    required this.content,
    required this.timestamp,
    this.data,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.index,
      'content': content,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'data': data,
    };
  }

  factory RoomMessage.fromJson(Map<String, dynamic> json) {
    return RoomMessage(
      id: json['id'],
      type: RoomMessageType.values[json['type']],
      content: json['content'],
      timestamp: DateTime.fromMillisecondsSinceEpoch(json['timestamp']),
      data: json['data'],
    );
  }
}
