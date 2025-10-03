import 'dart:io';
import 'dart:convert';
import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/room_model.dart';
import '../models/device_model.dart';
import 'network_service.dart';
import 'transfer_service.dart';

class RoomService with ChangeNotifier {
  static const int ROOM_PORT = 8891;
  static const int SESSION_DURATION_MINUTES = 1;
  
  final NetworkService _networkService;
  final _uuid = const Uuid();
  
  // Current room state
  Room? _currentRoom;
  RoomParticipant? _currentParticipant;
  
  // Room discovery
  RawDatagramSocket? _roomSocket;
  Timer? _roomBroadcastTimer;
  Timer? _roomExpiryTimer;
  Timer? _roomCleanupTimer;
  
  // Available rooms discovered
  final Map<String, Room> _discoveredRooms = {};
  
  // Room messages/activity
  final List<RoomMessage> _roomMessages = [];
  
  // Getters
  Room? get currentRoom => _currentRoom;
  RoomParticipant? get currentParticipant => _currentParticipant;
  List<Room> get discoveredRooms => _discoveredRooms.values.where((room) => !room.isExpired).toList();
  List<RoomMessage> get roomMessages => List.unmodifiable(_roomMessages);
  bool get isInRoom => _currentRoom != null && !_currentRoom!.isExpired;
  bool get isRoomHost => _currentParticipant?.role == ParticipantRole.host;
  
  RoomService(this._networkService);
  
  /// Generate a unique 6-digit room code
  String _generateRoomCode() {
    final random = Random();
    return (100000 + random.nextInt(900000)).toString();
  }
  
  /// Create a new room with the current device as host
  Future<Room> createRoom() async {
    if (_currentRoom != null) {
      throw Exception('Already in a room. Leave current room first.');
    }
    
    final roomId = _uuid.v4();
    final roomCode = _generateRoomCode();
    final now = DateTime.now();
    final expiresAt = now.add(const Duration(minutes: SESSION_DURATION_MINUTES));
    
    // Create host participant
    final hostParticipant = RoomParticipant(
      id: _networkService.deviceId,
      name: _networkService.deviceName,
      deviceType: _getDeviceTypeString(),
      address: await _getLocalAddress(),
      port: NetworkService.transferPort,
      role: ParticipantRole.host,
      joinedAt: now,
    );
    
    // Create room
    _currentRoom = Room(
      id: roomId,
      code: roomCode,
      hostId: _networkService.deviceId,
      hostName: _networkService.deviceName,
      createdAt: now,
      expiresAt: expiresAt,
      participants: {hostParticipant.id: hostParticipant},
      sharedFiles: [],
    );
    
    _currentParticipant = hostParticipant;
    
    // Start room services
    await _startRoomServices();
    
    // Add creation message
    _addRoomMessage(RoomMessageType.participantJoined, 
        '${hostParticipant.name} created the room');
    
    debugPrint('[ROOM] Created room ${roomCode} (expires in ${SESSION_DURATION_MINUTES} minutes)');
    notifyListeners();
    
    return _currentRoom!;
  }
  
  /// Join an existing room using room code
  Future<Room> joinRoom(String roomCode) async {
    if (_currentRoom != null) {
      throw Exception('Already in a room. Leave current room first.');
    }
    
    // Find room by code
    final room = _discoveredRooms.values.firstWhere(
      (r) => r.code == roomCode && !r.isExpired,
      orElse: () => throw Exception('Room not found or expired'),
    );
    
    // Create participant
    final participant = RoomParticipant(
      id: _networkService.deviceId,
      name: _networkService.deviceName,
      deviceType: _getDeviceTypeString(),
      address: await _getLocalAddress(),
      port: NetworkService.transferPort,
      role: ParticipantRole.participant,
      joinedAt: DateTime.now(),
    );
    
    // Send join request to room host
    await _sendJoinRequest(room, participant);
    
    _currentRoom = room;
    _currentParticipant = participant;
    
    // Start room services
    await _startRoomServices();
    
    debugPrint('[ROOM] Joined room ${roomCode}');
    notifyListeners();
    
    return room;
  }
  
  /// Leave the current room
  Future<void> leaveRoom() async {
    if (_currentRoom == null) return;
    
    final wasHost = isRoomHost;
    
    // Notify other participants
    if (!wasHost) {
      await _sendLeaveNotification();
    }
    
    // Add leave message
    _addRoomMessage(RoomMessageType.participantLeft, 
        '${_currentParticipant?.name ?? 'You'} left the room');
    
    // Stop room services
    await _stopRoomServices();
    
    // Clear current room state
    _currentRoom = null;
    _currentParticipant = null;
    _roomMessages.clear();
    
    debugPrint('[ROOM] Left room');
    notifyListeners();
  }
  
  /// Start room discovery to find available rooms
  Future<void> startRoomDiscovery() async {
    if (_roomSocket != null) return;
    
    try {
      _roomSocket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        ROOM_PORT,
        reusePort: true,
        reuseAddress: true,
      );
      _roomSocket!.broadcastEnabled = true;
      _roomSocket!.listen(_handleRoomMessage);
      
      // Start periodic room scanning
      _roomBroadcastTimer = Timer.periodic(
        const Duration(seconds: 3), 
        (_) => _scanForRooms(),
      );
      
      // Start cleanup timer for expired rooms
      _roomCleanupTimer = Timer.periodic(
        const Duration(seconds: 10),
        (_) => _cleanupExpiredRooms(),
      );
      
      debugPrint('[ROOM] Started room discovery');
    } catch (e) {
      debugPrint('[ROOM] Error starting room discovery: $e');
    }
  }
  
  /// Stop room discovery
  Future<void> stopRoomDiscovery() async {
    _roomSocket?.close();
    _roomSocket = null;
    _roomBroadcastTimer?.cancel();
    _roomCleanupTimer?.cancel();
    _discoveredRooms.clear();
    notifyListeners();
  }
  
  /// Add a file to the current room
  Future<void> shareFileInRoom(FileItem file) async {
    if (_currentRoom == null) {
      throw Exception('Not in a room');
    }
    
    final roomFile = RoomFileItem(
      id: _uuid.v4(),
      name: file.name,
      size: file.size,
      mimeType: file.mimeType,
      uploaderId: _currentParticipant!.id,
      uploaderName: _currentParticipant!.name,
      uploadedAt: DateTime.now(),
      localPath: file.path,
      isDownloaded: true, // We have it locally
    );
    
    _currentRoom!.sharedFiles.add(roomFile);
    
    // Notify other participants
    await _broadcastFileShare(roomFile);
    
    _addRoomMessage(RoomMessageType.fileShared, 
        '${_currentParticipant!.name} shared ${file.name}');
    
    notifyListeners();
  }
  
  /// Download a file from the room
  Future<void> downloadRoomFile(RoomFileItem roomFile, TransferService transferService) async {
    if (_currentRoom == null) {
      throw Exception('Not in a room');
    }
    
    // Find the participant who has this file
    final uploader = _currentRoom!.participants[roomFile.uploaderId];
    if (uploader == null) {
      throw Exception('File uploader not found in room');
    }
    
    // Create a device object for the uploader
    final uploaderDevice = Device(
      id: uploader.id,
      name: uploader.name,
      type: _getDeviceTypeFromString(uploader.deviceType),
      address: uploader.address,
      port: uploader.port,
      lastSeen: DateTime.now(),
    );
    
    // Create a temporary FileItem for the transfer service
    final fileItem = FileItem(
      name: roomFile.name,
      path: roomFile.localPath ?? '',
      size: roomFile.size,
      mimeType: roomFile.mimeType,
      lastModified: roomFile.uploadedAt,
    );
    
    // Use the existing transfer service to download the file
    // Note: This is a simplified approach - in a real implementation,
    // you might want to create a specialized room transfer protocol
    try {
      await for (final progress in transferService.sendFiles([fileItem], uploaderDevice)) {
        if (progress.status == TransferStatus.completed) {
          // Mark file as downloaded
          roomFile.isDownloaded = true;
          
          _addRoomMessage(RoomMessageType.fileDownloaded, 
              'You downloaded ${roomFile.name}');
          
          notifyListeners();
          break;
        } else if (progress.status == TransferStatus.failed) {
          throw Exception('Transfer failed: ${progress.error}');
        }
      }
    } catch (e) {
      throw Exception('Failed to download file: $e');
    }
  }
  
  /// Start room-related services
  Future<void> _startRoomServices() async {
    await startRoomDiscovery();
    
    // Set up room expiry timer
    if (_currentRoom != null) {
      final timeUntilExpiry = _currentRoom!.expiresAt.difference(DateTime.now());
      
      if (timeUntilExpiry.inSeconds > 0) {
        _roomExpiryTimer = Timer(timeUntilExpiry, () {
          _handleRoomExpiry();
        });
        
        // Warning timer (30 seconds before expiry)
        if (timeUntilExpiry.inSeconds > 30) {
          Timer(timeUntilExpiry - const Duration(seconds: 30), () {
            _addRoomMessage(RoomMessageType.roomExpiring, 
                'Room expires in 30 seconds');
            notifyListeners();
          });
        }
      } else {
        // Room already expired
        _handleRoomExpiry();
      }
    }
  }
  
  /// Stop room-related services
  Future<void> _stopRoomServices() async {
    _roomExpiryTimer?.cancel();
    await stopRoomDiscovery();
  }
  
  /// Handle room expiry
  void _handleRoomExpiry() {
    if (_currentRoom != null) {
      _currentRoom!.status = RoomStatus.expired;
      _addRoomMessage(RoomMessageType.roomExpired, 
          'Room session has expired');
      
      // Auto-leave expired room
      leaveRoom();
    }
  }
  
  /// Scan for available rooms
  Future<void> _scanForRooms() async {
    if (kIsWeb) return;
    
    try {
      final message = jsonEncode({
        'type': 'room_discovery',
        'requester_id': _networkService.deviceId,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });
      
      _roomSocket?.send(
        utf8.encode(message),
        InternetAddress('255.255.255.255'),
        ROOM_PORT,
      );
    } catch (e) {
      debugPrint('[ROOM] Error scanning for rooms: $e');
    }
  }
  
  /// Handle incoming room messages
  void _handleRoomMessage(RawSocketEvent event) {
    if (event == RawSocketEvent.read) {
      final datagram = _roomSocket!.receive();
      if (datagram != null) {
        try {
          final message = utf8.decode(datagram.data);
          final data = jsonDecode(message);
          
          switch (data['type']) {
            case 'room_discovery':
              _handleRoomDiscoveryRequest(data, datagram.address);
              break;
            case 'room_announcement':
              _handleRoomAnnouncement(data, datagram.address);
              break;
            case 'join_request':
              _handleJoinRequest(data, datagram.address);
              break;
            case 'join_response':
              _handleJoinResponse(data);
              break;
            case 'participant_update':
              _handleParticipantUpdate(data);
              break;
            case 'file_share':
              _handleFileShare(data);
              break;
            case 'leave_notification':
              _handleLeaveNotification(data);
              break;
          }
        } catch (e) {
          debugPrint('[ROOM] Error parsing room message: $e');
        }
      }
    }
  }
  
  /// Handle room discovery request
  void _handleRoomDiscoveryRequest(Map<String, dynamic> data, InternetAddress address) {
    if (_currentRoom != null && isRoomHost && !_currentRoom!.isExpired) {
      // Respond with room announcement
      final response = jsonEncode({
        'type': 'room_announcement',
        'room': _currentRoom!.toJson(),
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });
      
      _roomSocket?.send(utf8.encode(response), address, ROOM_PORT);
    }
  }
  
  /// Handle room announcement
  void _handleRoomAnnouncement(Map<String, dynamic> data, InternetAddress address) {
    try {
      final room = Room.fromJson(data['room']);
      
      // Only add if not expired and not our own room
      if (!room.isExpired && room.hostId != _networkService.deviceId) {
        _discoveredRooms[room.id] = room;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[ROOM] Error handling room announcement: $e');
    }
  }
  
  /// Send join request to room host
  Future<void> _sendJoinRequest(Room room, RoomParticipant participant) async {
    // Find host participant to get their address
    final host = room.participants[room.hostId];
    if (host?.address == null) {
      throw Exception('Cannot find room host address');
    }
    
    final request = jsonEncode({
      'type': 'join_request',
      'room_id': room.id,
      'participant': participant.toJson(),
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    
    _roomSocket?.send(utf8.encode(request), host!.address!, ROOM_PORT);
  }
  
  /// Handle join request (host only)
  void _handleJoinRequest(Map<String, dynamic> data, InternetAddress address) {
    if (_currentRoom == null || !isRoomHost) return;
    
    try {
      final roomId = data['room_id'];
      if (roomId != _currentRoom!.id) return;
      
      final participant = RoomParticipant.fromJson(data['participant'], address);
      
      // Add participant to room
      _currentRoom!.participants[participant.id] = participant;
      
      // Send acceptance response
      final response = jsonEncode({
        'type': 'join_response',
        'status': 'accepted',
        'room': _currentRoom!.toJson(),
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });
      
      _roomSocket?.send(utf8.encode(response), address, ROOM_PORT);
      
      // Broadcast participant update to all participants
      _broadcastParticipantUpdate();
      
      _addRoomMessage(RoomMessageType.participantJoined, 
          '${participant.name} joined the room');
      
      notifyListeners();
    } catch (e) {
      debugPrint('[ROOM] Error handling join request: $e');
    }
  }
  
  /// Handle join response
  void _handleJoinResponse(Map<String, dynamic> data) {
    if (data['status'] == 'accepted') {
      try {
        _currentRoom = Room.fromJson(data['room']);
        notifyListeners();
      } catch (e) {
        debugPrint('[ROOM] Error handling join response: $e');
      }
    }
  }
  
  /// Handle participant update
  void _handleParticipantUpdate(Map<String, dynamic> data) {
    if (_currentRoom != null) {
      try {
        final updatedRoom = Room.fromJson(data['room']);
        _currentRoom = updatedRoom;
        notifyListeners();
      } catch (e) {
        debugPrint('[ROOM] Error handling participant update: $e');
      }
    }
  }
  
  /// Handle file share notification
  void _handleFileShare(Map<String, dynamic> data) {
    if (_currentRoom != null) {
      try {
        final roomFile = RoomFileItem.fromJson(data['file']);
        _currentRoom!.sharedFiles.add(roomFile);
        
        _addRoomMessage(RoomMessageType.fileShared, 
            '${roomFile.uploaderName} shared ${roomFile.name}');
        
        notifyListeners();
      } catch (e) {
        debugPrint('[ROOM] Error handling file share: $e');
      }
    }
  }
  
  /// Handle leave notification
  void _handleLeaveNotification(Map<String, dynamic> data) {
    if (_currentRoom != null) {
      final participantId = data['participant_id'];
      final participant = _currentRoom!.participants.remove(participantId);
      
      if (participant != null) {
        _addRoomMessage(RoomMessageType.participantLeft, 
            '${participant.name} left the room');
        notifyListeners();
      }
    }
  }
  
  /// Broadcast participant update to all participants
  void _broadcastParticipantUpdate() {
    if (_currentRoom == null || !isRoomHost) return;
    
    final message = jsonEncode({
      'type': 'participant_update',
      'room': _currentRoom!.toJson(),
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    
    for (final participant in _currentRoom!.participants.values) {
      if (participant.id != _networkService.deviceId && participant.address != null) {
        _roomSocket?.send(utf8.encode(message), participant.address!, ROOM_PORT);
      }
    }
  }
  
  /// Broadcast file share to all participants
  Future<void> _broadcastFileShare(RoomFileItem roomFile) async {
    if (_currentRoom == null) return;
    
    final message = jsonEncode({
      'type': 'file_share',
      'file': roomFile.toJson(),
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    
    for (final participant in _currentRoom!.participants.values) {
      if (participant.id != _networkService.deviceId && participant.address != null) {
        _roomSocket?.send(utf8.encode(message), participant.address!, ROOM_PORT);
      }
    }
  }
  
  /// Send leave notification to room host
  Future<void> _sendLeaveNotification() async {
    if (_currentRoom == null || isRoomHost) return;
    
    final host = _currentRoom!.participants[_currentRoom!.hostId];
    if (host?.address == null) return;
    
    final message = jsonEncode({
      'type': 'leave_notification',
      'participant_id': _currentParticipant!.id,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    
    _roomSocket?.send(utf8.encode(message), host!.address!, ROOM_PORT);
  }
  
  /// Clean up expired rooms from discovery
  void _cleanupExpiredRooms() {
    final now = DateTime.now();
    _discoveredRooms.removeWhere((id, room) => room.isExpired);
    
    // Check if current room expired
    if (_currentRoom != null && _currentRoom!.isExpired) {
      _handleRoomExpiry();
    }
    
    notifyListeners();
  }
  
  /// Add a message to room activity
  void _addRoomMessage(RoomMessageType type, String content, [Map<String, dynamic>? data]) {
    final message = RoomMessage(
      id: _uuid.v4(),
      type: type,
      content: content,
      timestamp: DateTime.now(),
      data: data,
    );
    
    _roomMessages.add(message);
    
    // Keep only last 50 messages
    if (_roomMessages.length > 50) {
      _roomMessages.removeAt(0);
    }
  }
  
  /// Get local IP address
  Future<InternetAddress?> _getLocalAddress() async {
    try {
      final interfaces = await NetworkInterface.list();
      for (final interface in interfaces) {
        for (final address in interface.addresses) {
          if (address.type == InternetAddressType.IPv4 && !address.isLoopback) {
            return address;
          }
        }
      }
    } catch (e) {
      debugPrint('[ROOM] Error getting local address: $e');
    }
    return null;
  }
  
  /// Get device type as string
  String _getDeviceTypeString() {
    if (kIsWeb) return 'Web';
    if (Platform.isAndroid) return 'Android';
    if (Platform.isIOS) return 'iPhone';
    if (Platform.isMacOS) return 'Mac';
    if (Platform.isWindows) return 'Windows';
    if (Platform.isLinux) return 'Linux';
    return 'Unknown';
  }
  
  /// Convert device type string to DeviceType enum
  DeviceType _getDeviceTypeFromString(String deviceTypeString) {
    switch (deviceTypeString.toLowerCase()) {
      case 'web':
        return DeviceType.web;
      case 'android':
        return DeviceType.android;
      case 'iphone':
      case 'ios':
        return DeviceType.iOS;
      case 'mac':
      case 'macos':
        return DeviceType.mac;
      case 'windows':
        return DeviceType.windows;
      case 'linux':
        return DeviceType.linux;
      default:
        return DeviceType.unknown;
    }
  }
  
  @override
  void dispose() {
    leaveRoom();
    stopRoomDiscovery();
    super.dispose();
  }
}
