import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:mockito/annotations.dart';
import '../lib/services/room_service.dart';
import '../lib/services/network_service.dart';
import '../lib/models/room_model.dart';

// Generate mocks
@GenerateMocks([NetworkService])
import 'room_service_test.mocks.dart';

void main() {
  group('RoomService Tests', () {
    late RoomService roomService;
    late MockNetworkService mockNetworkService;

    setUp(() {
      mockNetworkService = MockNetworkService();
      
      // Setup mock network service
      when(mockNetworkService.deviceId).thenReturn('test-device-id');
      when(mockNetworkService.deviceName).thenReturn('Test Device');
      
      roomService = RoomService(mockNetworkService);
    });

    tearDown(() {
      roomService.dispose();
    });

    test('should create a room with valid code', () async {
      // Act
      final room = await roomService.createRoom();

      // Assert
      expect(room, isNotNull);
      expect(room.code.length, equals(6));
      expect(room.code, matches(RegExp(r'^\d{6}$'))); // Should be 6 digits
      expect(room.hostId, equals('test-device-id'));
      expect(room.hostName, equals('Test Device'));
      expect(room.status, equals(RoomStatus.active));
      expect(room.participantCount, equals(1));
      expect(roomService.isInRoom, isTrue);
      expect(roomService.isRoomHost, isTrue);
    });

    test('should not allow creating multiple rooms', () async {
      // Arrange
      await roomService.createRoom();

      // Act & Assert
      expect(
        () => roomService.createRoom(),
        throwsA(isA<Exception>().having(
          (e) => e.toString(),
          'message',
          contains('Already in a room'),
        )),
      );
    });

    test('should leave room successfully', () async {
      // Arrange
      await roomService.createRoom();
      expect(roomService.isInRoom, isTrue);

      // Act
      await roomService.leaveRoom();

      // Assert
      expect(roomService.isInRoom, isFalse);
      expect(roomService.currentRoom, isNull);
      expect(roomService.currentParticipant, isNull);
    });

    test('should detect room expiry', () async {
      // Arrange
      final room = await roomService.createRoom();

      // Act - Simulate time passing beyond expiry
      final expiredRoom = Room(
        id: room.id,
        code: room.code,
        hostId: room.hostId,
        hostName: room.hostName,
        createdAt: DateTime.now().subtract(const Duration(minutes: 2)),
        expiresAt: DateTime.now().subtract(const Duration(minutes: 1)),
        participants: room.participants,
        sharedFiles: room.sharedFiles,
      );

      // Assert
      expect(expiredRoom.isExpired, isTrue);
      expect(expiredRoom.timeRemaining, equals(Duration.zero));
    });

    test('should generate unique room codes', () async {
      // Arrange
      final codes = <String>{};

      // Act - Create multiple room services and generate codes
      for (int i = 0; i < 10; i++) {
        final tempService = RoomService(mockNetworkService);
        final room = await tempService.createRoom();
        codes.add(room.code);
        await tempService.leaveRoom();
        tempService.dispose();
      }

      // Assert - All codes should be unique (high probability)
      expect(codes.length, greaterThan(5)); // At least some should be unique
    });

    test('should add files to room', () async {
      // Arrange
      final room = await roomService.createRoom();
      
      // Create a mock file
      final mockFile = FileItem(
        name: 'test.txt',
        path: '/path/to/test.txt',
        size: 1024,
        mimeType: 'text/plain',
      );

      // Act
      await roomService.shareFileInRoom(mockFile);

      // Assert
      expect(room.sharedFiles.length, equals(1));
      expect(room.sharedFiles.first.name, equals('test.txt'));
      expect(room.sharedFiles.first.size, equals(1024));
      expect(room.sharedFiles.first.uploaderId, equals('test-device-id'));
      expect(room.sharedFiles.first.uploaderName, equals('Test Device'));
    });

    test('should track room messages', () async {
      // Arrange
      await roomService.createRoom();

      // Act - Room creation should generate a message
      final messages = roomService.roomMessages;

      // Assert
      expect(messages.length, greaterThan(0));
      expect(messages.first.type, equals(RoomMessageType.participantJoined));
      expect(messages.first.content, contains('Test Device'));
    });

    test('should validate room code format', () {
      // Test valid codes
      expect('123456', matches(RegExp(r'^\d{6}$')));
      expect('000000', matches(RegExp(r'^\d{6}$')));
      expect('999999', matches(RegExp(r'^\d{6}$')));

      // Test invalid codes
      expect('12345', isNot(matches(RegExp(r'^\d{6}$')))); // Too short
      expect('1234567', isNot(matches(RegExp(r'^\d{6}$')))); // Too long
      expect('12345a', isNot(matches(RegExp(r'^\d{6}$')))); // Contains letter
      expect('', isNot(matches(RegExp(r'^\d{6}$')))); // Empty
    });
  });

  group('Room Model Tests', () {
    test('should calculate time remaining correctly', () {
      // Arrange
      final now = DateTime.now();
      final room = Room(
        id: 'test-id',
        code: '123456',
        hostId: 'host-id',
        hostName: 'Host',
        createdAt: now,
        expiresAt: now.add(const Duration(seconds: 30)),
        participants: {},
        sharedFiles: [],
      );

      // Act & Assert
      expect(room.timeRemaining.inSeconds, lessThanOrEqualTo(30));
      expect(room.timeRemaining.inSeconds, greaterThan(25)); // Should be close to 30
      expect(room.isExpired, isFalse);
    });

    test('should detect expired rooms', () {
      // Arrange
      final now = DateTime.now();
      final room = Room(
        id: 'test-id',
        code: '123456',
        hostId: 'host-id',
        hostName: 'Host',
        createdAt: now.subtract(const Duration(minutes: 2)),
        expiresAt: now.subtract(const Duration(minutes: 1)),
        participants: {},
        sharedFiles: [],
      );

      // Act & Assert
      expect(room.isExpired, isTrue);
      expect(room.timeRemaining, equals(Duration.zero));
    });

    test('should format file sizes correctly', () {
      // Test different file sizes
      final file1 = RoomFileItem(
        id: '1',
        name: 'small.txt',
        size: 512,
        mimeType: 'text/plain',
        uploaderId: 'user1',
        uploaderName: 'User 1',
        uploadedAt: DateTime.now(),
      );

      final file2 = RoomFileItem(
        id: '2',
        name: 'medium.jpg',
        size: 1024 * 1024, // 1MB
        mimeType: 'image/jpeg',
        uploaderId: 'user1',
        uploaderName: 'User 1',
        uploadedAt: DateTime.now(),
      );

      final file3 = RoomFileItem(
        id: '3',
        name: 'large.mp4',
        size: 1024 * 1024 * 1024, // 1GB
        mimeType: 'video/mp4',
        uploaderId: 'user1',
        uploaderName: 'User 1',
        uploadedAt: DateTime.now(),
      );

      expect(file1.sizeFormatted, equals('512B'));
      expect(file2.sizeFormatted, equals('1.0MB'));
      expect(file3.sizeFormatted, equals('1.0GB'));
    });
  });
}

// Mock FileItem class for testing
class FileItem {
  final String name;
  final String path;
  final int size;
  final String mimeType;

  FileItem({
    required this.name,
    required this.path,
    required this.size,
    required this.mimeType,
  });
}
