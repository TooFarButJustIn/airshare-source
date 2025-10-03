import 'dart:io';
import 'dart:convert';
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as path;
import 'package:mime/mime.dart';
import '../models/device_model.dart';
import '../services/received_files_service.dart';

class TransferService with ChangeNotifier {
  static const int CHUNK_SIZE = 64 * 1024; // 64KB chunks
  static const int TIMEOUT_SECONDS = 30;

  final Map<String, TransferProgress> _activeTransfers = {};
  final Map<String, Socket> _activeSockets = {};
  ServerSocket? _receiveServer;
  String? _downloadDirectory;
  ReceivedFilesService? _receivedFilesService;

  Map<String, TransferProgress> get activeTransfers => Map.unmodifiable(_activeTransfers);

  void setReceivedFilesService(ReceivedFilesService service) {
    _receivedFilesService = service;
  }

  Future<void> initialize(String downloadDirectory) async {
    _downloadDirectory = downloadDirectory;
    await Directory(downloadDirectory).create(recursive: true);
  }

  Stream<TransferProgress> sendFiles(List<FileItem> files, Device targetDevice) async* {
    final transferId = DateTime.now().millisecondsSinceEpoch.toString();
    Socket? socket;

    try {
      // Initial progress
      yield TransferProgress(
        fileId: transferId,
        fileName: 'Connecting...',
        totalBytes: 0,
        transferredBytes: 0,
        speed: 0,
        status: TransferStatus.connecting,
      );

      // Connect to target device with timeout
      debugPrint('[SEND] Connecting to ${targetDevice.address?.address ?? 'unknown'}:${targetDevice.port}');
      socket = await Socket.connect(
        targetDevice.address!,
        targetDevice.port,
      ).timeout(const Duration(seconds: TIMEOUT_SECONDS));
      try {
        socket.setOption(SocketOption.tcpNoDelay, true);
      } catch (_) {}
      debugPrint('[SEND] Connected to ${socket.remoteAddress.address}:${socket.remotePort}');

      _activeSockets[transferId] = socket;

      // Initialize a single reader for this socket to avoid multiple listens
      final _SocketReader senderReader = _SocketReader(socket);

      // Calculate total size
      int totalBytes = files.fold(0, (sum, file) => sum + file.size);

      final filesMetadata = <Map<String, dynamic>>[];
      for (final f in files) {
        filesMetadata.add({
          'name': f.name,
          'size': f.size,
          'mime_type': f.mimeType,
          'checksum': await _calculateFileChecksum(f.path),
        });
      }

      // Send transfer metadata
      final metadata = {
        'type': 'file_transfer',
        'version': '1.0',
        'transfer_id': transferId,
        'file_count': files.length,
        'total_size': totalBytes,
        'files': filesMetadata,
        'sender_name': 'This Device', // Will be replaced with actual device name
        'sender_device_id': 'unknown',
      };

      final metadataJson = jsonEncode(metadata);
      final metadataBytes = utf8.encode(metadataJson);

      // Send metadata length first, then metadata
      debugPrint('[SEND] Metadata bytes length=${metadataBytes.length}; sending length prefix + metadata');
      socket.add(_intToBytes(metadataBytes.length));
      socket.add(metadataBytes);
      await socket.flush();

      // Wait for acceptance with timeout using length-prefixed JSON via single reader
      debugPrint('[SEND] Waiting for acceptance from receiver (length-prefixed JSON)...');
      final respLenBytes = await senderReader.readExact(4)
          .timeout(const Duration(seconds: TIMEOUT_SECONDS));
      final respLen = _bytesToInt(respLenBytes);
      final respBytes = await senderReader.readExact(respLen)
          .timeout(const Duration(seconds: TIMEOUT_SECONDS));
      final responseLine = utf8.decode(respBytes);
      debugPrint('[SEND] Acceptance JSON received (${respLen} bytes): $responseLine');
      final response = jsonDecode(responseLine);

      if (response['status'] != 'accepted') {
        throw Exception(response['message'] ?? 'Transfer rejected by target device');
      }

      // Send files
      int transferredBytes = 0;
      final startTime = DateTime.now();

      for (int fileIndex = 0; fileIndex < files.length; fileIndex++) {
        final file = files[fileIndex];
        final fileBytes = await File(file.path).readAsBytes();
        debugPrint('[SEND] Sending file ${file.name} (${fileBytes.length} bytes)');

        // Send file in chunks
        for (int offset = 0; offset < fileBytes.length; offset += CHUNK_SIZE) {
          final chunkEnd = (offset + CHUNK_SIZE < fileBytes.length)
              ? offset + CHUNK_SIZE
              : fileBytes.length;
          final chunk = fileBytes.sublist(offset, chunkEnd);

          socket.add(chunk);
          await socket.flush();

          transferredBytes += chunk.length;
          final elapsed = DateTime.now().difference(startTime).inMilliseconds / 1000;
          final speed = elapsed > 0 ? (transferredBytes / elapsed).toDouble() : 0.0;

          final progress = TransferProgress(
            fileId: transferId,
            fileName: file.name,
            totalBytes: totalBytes,
            transferredBytes: transferredBytes,
            speed: speed,
            status: TransferStatus.transferring,
          );

          _activeTransfers[transferId] = progress;
          notifyListeners();
          yield progress;
        }
      }

      // Send completion signal
      debugPrint('[SEND] All files sent; writing TRANSFER_COMPLETE');
      socket.write('TRANSFER_COMPLETE\n');
      await socket.flush();
      await socket.close();
      debugPrint('[SEND] Socket closed');

      final finalProgress = TransferProgress(
        fileId: transferId,
        fileName: 'Transfer complete',
        totalBytes: totalBytes,
        transferredBytes: totalBytes,
        speed: 0,
        status: TransferStatus.completed,
      );

      _activeTransfers[transferId] = finalProgress;
      notifyListeners();
      yield finalProgress;

    } catch (e) {
      debugPrint('[SEND][ERROR] $e');
      final errorProgress = TransferProgress(
        fileId: transferId,
        fileName: 'Transfer failed',
        totalBytes: 0,
        transferredBytes: 0,
        speed: 0,
        status: TransferStatus.failed,
        error: e.toString(),
      );

      _activeTransfers[transferId] = errorProgress;
      notifyListeners();
      yield errorProgress;
    } finally {
      try { await socket?.close(); } catch (_) {}
      _activeSockets.remove(transferId);
    }
  }

  Future<void> startReceiveServer(int port) async {
    if (_receiveServer != null) return;

    try {
      _receiveServer = await ServerSocket.bind(InternetAddress.anyIPv4, port, shared: true);
      debugPrint('Transfer receive server started on port $port');

      _receiveServer!.listen((Socket client) async {
        await _handleIncomingTransfer(client);
      });
    } catch (e) {
      debugPrint('Error starting receive server: $e');
    }
  }

  Future<void> stopReceiveServer() async {
    await _receiveServer?.close();
    _receiveServer = null;
  }

  Future<void> _handleIncomingTransfer(Socket client) async {
    final transferId = DateTime.now().millisecondsSinceEpoch.toString();

    try {
      final reader = _SocketReader(client);

      // Read metadata length
      debugPrint('[RECV] Client connected from ${client.remoteAddress.address}:${client.remotePort}');
      final lengthBytes = await reader.readExact(4);
      final metadataLength = _bytesToInt(lengthBytes);
      debugPrint('[RECV] Metadata length prefix: $metadataLength');

      // Read metadata
      final metadataBytes = await reader.readExact(metadataLength);
      final metadataJson = utf8.decode(metadataBytes);
      final metadata = jsonDecode(metadataJson);
      debugPrint('[RECV] Metadata: $metadataJson');

      if (metadata['type'] != 'file_transfer') {
        client.write(jsonEncode({'status': 'rejected', 'message': 'Invalid transfer type'}));
        await client.close();
        return;
      }

      final files = metadata['files'] as List;
      final totalBytes = metadata['total_size'] as int;
      final senderName = metadata['sender_name'] as String? ?? 'Unknown Device';
      final senderDeviceId = metadata['sender_device_id'] as String?;

      // Accept transfer using length-prefixed JSON
      final acceptJson = jsonEncode({'status': 'accepted', 'message': 'Ready to receive'});
      final acceptBytes = utf8.encode(acceptJson);
      client.add(_intToBytes(acceptBytes.length));
      client.add(acceptBytes);
      await client.flush();
      debugPrint('[RECV] Acceptance (length=${acceptBytes.length}) sent to sender');

      int receivedBytes = 0;
      final startTime = DateTime.now();

      // Create progress tracking
      final progress = TransferProgress(
        fileId: transferId,
        fileName: 'Receiving files...',
        totalBytes: totalBytes,
        transferredBytes: 0,
        speed: 0,
        status: TransferStatus.transferring,
      );

      _activeTransfers[transferId] = progress;
      notifyListeners();

      // Receive files
      for (int fileIndex = 0; fileIndex < files.length; fileIndex++) {
        final fileInfo = files[fileIndex];
        final fileName = fileInfo['name'] as String;
        final fileSize = fileInfo['size'] as int;

        // Create unique filename if exists
        final filePath = await _getUniqueFilePath(fileName);
        final file = File(filePath);
        final fileSink = file.openWrite();
        debugPrint('[RECV] Receiving file $fileName ($fileSize bytes) -> $filePath');

        int fileReceivedBytes = 0;

        // Receive exactly fileSize bytes
        int remaining = fileSize;
        while (remaining > 0) {
          final chunk = await reader.readUpTo(remaining);
          if (chunk.isEmpty) {
            throw Exception('Connection closed unexpectedly');
          }
          fileSink.add(chunk);
          final int chunkLen = chunk.length;
          fileReceivedBytes += chunkLen;
          receivedBytes += chunkLen;
          remaining -= chunkLen;
          if (remaining % (CHUNK_SIZE * 10) == 0 || remaining == 0) {
            debugPrint('[RECV] $fileName progress received=$fileReceivedBytes/$fileSize total=$receivedBytes/$totalBytes');
          }
          
          final elapsed = DateTime.now().difference(startTime).inMilliseconds / 1000;
          final speed = elapsed > 0 ? (receivedBytes / elapsed).toDouble() : 0.0;

          final updatedProgress = TransferProgress(
            fileId: transferId,
            fileName: fileName,
            totalBytes: totalBytes,
            transferredBytes: receivedBytes,
            speed: speed,
            status: TransferStatus.transferring,
          );

          _activeTransfers[transferId] = updatedProgress;
          notifyListeners();
        }
        await fileSink.close();

        // Add file to received files service
        if (_receivedFilesService != null) {
          try {
            final mimeType = lookupMimeType(filePath) ?? fileInfo['mime_type'] ?? 'application/octet-stream';
            await _receivedFilesService!.addReceivedFile(
              fileName: fileName,
              filePath: filePath,
              fileSize: fileSize,
              mimeType: mimeType,
              senderName: senderName,
              senderDeviceId: senderDeviceId,
              transferId: transferId,
            );
          } catch (e) {
            debugPrint('Error adding file to received files service: $e');
          }
        }
      }

      final finalProgress = TransferProgress(
        fileId: transferId,
        fileName: 'Files received',
        totalBytes: totalBytes,
        transferredBytes: totalBytes,
        speed: 0,
        status: TransferStatus.completed,
      );

      _activeTransfers[transferId] = finalProgress;
      notifyListeners();

    } catch (e) {
      debugPrint('Error handling incoming transfer: $e');
      final errorProgress = TransferProgress(
        fileId: transferId,
        fileName: 'Receive failed',
        totalBytes: 0,
        transferredBytes: 0,
        speed: 0,
        status: TransferStatus.failed,
        error: e.toString(),
      );

      _activeTransfers[transferId] = errorProgress;
      notifyListeners();
    } finally {
      await client.close();
    }
  }

  Future<String> _getUniqueFilePath(String fileName) async {
    if (_downloadDirectory == null) {
      throw Exception('Download directory not initialized');
    }

    String filePath = path.join(_downloadDirectory!, fileName);
    int counter = 1;

    while (await File(filePath).exists()) {
      final nameWithoutExtension = path.basenameWithoutExtension(fileName);
      final extension = path.extension(fileName);
      final newFileName = '${nameWithoutExtension}_$counter$extension';
      filePath = path.join(_downloadDirectory!, newFileName);
      counter++;
    }

    return filePath;
  }

  Future<Uint8List> _readExactBytes(Socket socket, int count) async {
    final bytes = <int>[];
    await for (final chunk in socket) {
      bytes.addAll(chunk);
      if (bytes.length >= count) {
        return Uint8List.fromList(bytes.take(count).toList());
      }
    }
    throw Exception('Connection closed unexpectedly');
  }

  Future<Uint8List> _readExactBytesFromStream(Stream<List<int>> stream, int count) async {
    final completer = Completer<Uint8List>();
    final buffer = <int>[];
    late StreamSubscription<List<int>> sub;
    sub = stream.listen((chunk) {
      buffer.addAll(chunk);
      if (buffer.length >= count) {
        sub.cancel();
        completer.complete(Uint8List.fromList(buffer.take(count).toList()));
      }
    }, onDone: () {
      if (!completer.isCompleted) {
        completer.completeError(Exception('Connection closed unexpectedly'));
      }
    }, onError: (e, st) {
      if (!completer.isCompleted) {
        completer.completeError(e, st);
      }
    }, cancelOnError: true);
    return completer.future;
  }

  

  Uint8List _intToBytes(int value) {
    return Uint8List.fromList([
      (value >> 24) & 0xFF,
      (value >> 16) & 0xFF,
      (value >> 8) & 0xFF,
      value & 0xFF,
    ]);
  }

  int _bytesToInt(Uint8List bytes) {
    return (bytes[0] << 24) | (bytes[1] << 16) | (bytes[2] << 8) | bytes[3];
  }

  Future<String> _calculateFileChecksum(String filePath) async {
    final file = File(filePath);
    final bytes = await file.readAsBytes();
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  void cancelTransfer(String transferId) {
    // Close active socket if exists
    final socket = _activeSockets[transferId];
    socket?.destroy();
    _activeSockets.remove(transferId);

    if (_activeTransfers.containsKey(transferId)) {
      _activeTransfers[transferId] = TransferProgress(
        fileId: transferId,
        fileName: _activeTransfers[transferId]!.fileName,
        totalBytes: _activeTransfers[transferId]!.totalBytes,
        transferredBytes: _activeTransfers[transferId]!.transferredBytes,
        speed: 0,
        status: TransferStatus.cancelled,
      );
      notifyListeners();
    }
  }

  void clearCompletedTransfers() {
    _activeTransfers.removeWhere((id, transfer) =>
    transfer.status == TransferStatus.completed ||
        transfer.status == TransferStatus.failed ||
        transfer.status == TransferStatus.cancelled);
    notifyListeners();
  }

  @override
  void dispose() {
    stopReceiveServer();
    // Close all active sockets
    for (final socket in _activeSockets.values) {
      socket.destroy();
    }
    _activeSockets.clear();
    super.dispose();
  }
}

// SocketReader ensures we only attach ONE subscription and keep a rolling buffer
// so reads of exact sizes won't lose overflow bytes between calls. Top-level class.
class _SocketReader {
  final Socket _socket;
  final List<int> _buffer = [];
  bool _closed = false;
  Completer<void>? _dataCompleter;

  _SocketReader(this._socket) {
    _socket.listen((chunk) {
      _buffer.addAll(chunk);
      _dataCompleter?..complete();
      _dataCompleter = null;
    }, onDone: () {
      _closed = true;
      _dataCompleter?..complete();
      _dataCompleter = null;
    }, onError: (e) {
      _closed = true;
      _dataCompleter?..completeError(e);
      _dataCompleter = null;
    });
  }

  Future<void> _waitForData() async {
    if (_buffer.isNotEmpty) return;
    if (_closed) return;
    _dataCompleter ??= Completer<void>();
    await _dataCompleter!.future;
  }

  Future<Uint8List> readExact(int count) async {
    while (_buffer.length < count) {
      if (_closed) {
        throw Exception('Connection closed unexpectedly');
      }
      await _waitForData();
    }
    final out = Uint8List.fromList(_buffer.sublist(0, count));
    _buffer.removeRange(0, count);
    return out;
  }

  Future<Uint8List> readUpTo(int maxBytes) async {
    while (_buffer.isEmpty) {
      if (_closed) return Uint8List(0);
      await _waitForData();
    }
    final take = maxBytes < _buffer.length ? maxBytes : _buffer.length;
    final out = Uint8List.fromList(_buffer.sublist(0, take));
    _buffer.removeRange(0, take);
    return out;
  }
}
