import 'dart:io';

class ReceivedFile {
  final String id;
  final String name;
  final String path;
  final int size;
  final String mimeType;
  final DateTime receivedAt;
  final String senderName;
  final String? senderDeviceId;
  final String? transferId;

  ReceivedFile({
    required this.id,
    required this.name,
    required this.path,
    required this.size,
    required this.mimeType,
    required this.receivedAt,
    required this.senderName,
    this.senderDeviceId,
    this.transferId,
  });

  String get sizeFormatted {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    if (size < 1024 * 1024 * 1024) return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  String get fileExtension {
    final parts = name.split('.');
    return parts.length > 1 ? parts.last.toLowerCase() : '';
  }

  bool get isImage {
    const imageExtensions = ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp', 'svg'];
    return imageExtensions.contains(fileExtension);
  }

  bool get isVideo {
    const videoExtensions = ['mp4', 'avi', 'mov', 'wmv', 'flv', 'webm', 'mkv'];
    return videoExtensions.contains(fileExtension);
  }

  bool get isAudio {
    const audioExtensions = ['mp3', 'wav', 'aac', 'ogg', 'flac', 'm4a'];
    return audioExtensions.contains(fileExtension);
  }

  bool get isDocument {
    const docExtensions = ['pdf', 'doc', 'docx', 'txt', 'rtf', 'xls', 'xlsx', 'ppt', 'pptx'];
    return docExtensions.contains(fileExtension);
  }

  bool get exists => File(path).existsSync();

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'path': path,
      'size': size,
      'mime_type': mimeType,
      'received_at': receivedAt.millisecondsSinceEpoch,
      'sender_name': senderName,
      'sender_device_id': senderDeviceId,
      'transfer_id': transferId,
    };
  }

  factory ReceivedFile.fromJson(Map<String, dynamic> json) {
    return ReceivedFile(
      id: json['id'],
      name: json['name'],
      path: json['path'],
      size: json['size'],
      mimeType: json['mime_type'],
      receivedAt: DateTime.fromMillisecondsSinceEpoch(json['received_at']),
      senderName: json['sender_name'],
      senderDeviceId: json['sender_device_id'],
      transferId: json['transfer_id'],
    );
  }

  ReceivedFile copyWith({
    String? id,
    String? name,
    String? path,
    int? size,
    String? mimeType,
    DateTime? receivedAt,
    String? senderName,
    String? senderDeviceId,
    String? transferId,
  }) {
    return ReceivedFile(
      id: id ?? this.id,
      name: name ?? this.name,
      path: path ?? this.path,
      size: size ?? this.size,
      mimeType: mimeType ?? this.mimeType,
      receivedAt: receivedAt ?? this.receivedAt,
      senderName: senderName ?? this.senderName,
      senderDeviceId: senderDeviceId ?? this.senderDeviceId,
      transferId: transferId ?? this.transferId,
    );
  }
}
