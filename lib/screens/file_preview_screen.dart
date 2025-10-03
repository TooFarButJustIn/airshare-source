import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import '../models/received_file_model.dart';

class FilePreviewScreen extends StatefulWidget {
  final ReceivedFile file;

  const FilePreviewScreen({
    Key? key,
    required this.file,
  }) : super(key: key);

  @override
  State<FilePreviewScreen> createState() => _FilePreviewScreenState();
}

class _FilePreviewScreenState extends State<FilePreviewScreen> {
  String? _textContent;
  bool _isLoadingText = false;

  @override
  void initState() {
    super.initState();
    if (_isTextFile()) {
      _loadTextContent();
    }
  }

  bool _isTextFile() {
    const textExtensions = ['txt', 'md', 'json', 'xml', 'csv', 'log'];
    return textExtensions.contains(widget.file.fileExtension);
  }

  Future<void> _loadTextContent() async {
    if (!_isTextFile()) return;

    setState(() => _isLoadingText = true);

    try {
      final file = File(widget.file.path);
      if (await file.exists()) {
        final content = await file.readAsString();
        setState(() => _textContent = content);
      }
    } catch (e) {
      debugPrint('Error loading text content: $e');
    } finally {
      setState(() => _isLoadingText = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.file.name,
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
          IconButton(
            onPressed: _shareFile,
            icon: const Icon(Icons.share),
            tooltip: 'Share',
          ),
          IconButton(
            onPressed: _openWithExternalApp,
            icon: const Icon(Icons.open_in_new),
            tooltip: 'Open with...',
          ),
          PopupMenuButton<String>(
            onSelected: _handleMenuAction,
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'info',
                child: ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('File Info'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'copy_path',
                child: ListTile(
                  leading: Icon(Icons.copy),
                  title: Text('Copy Path'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
      body: _buildPreviewContent(),
    );
  }

  Widget _buildPreviewContent() {
    if (!widget.file.exists) {
      return _buildFileNotFound();
    }

    if (widget.file.isImage) {
      return _buildImagePreview();
    } else if (_isTextFile()) {
      return _buildTextPreview();
    } else {
      return _buildGenericPreview();
    }
  }

  Widget _buildFileNotFound() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 16),
          Text(
            'File not found',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'The file may have been moved or deleted',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImagePreview() {
    return InteractiveViewer(
      minScale: 0.5,
      maxScale: 4.0,
      child: Center(
        child: Image.file(
          File(widget.file.path),
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            return _buildPreviewError('Failed to load image');
          },
        ),
      ),
    );
  }

  Widget _buildTextPreview() {
    if (_isLoadingText) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_textContent == null) {
      return _buildPreviewError('Failed to load text content');
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: SelectableText(
        _textContent!,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontFamily: 'monospace',
        ),
      ),
    );
  }

  Widget _buildGenericPreview() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(
              _getFileIcon(),
              size: 64,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            widget.file.name,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            widget.file.sizeFormatted,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Received from ${widget.file.senderName}',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: _openWithExternalApp,
            icon: const Icon(Icons.open_in_new),
            label: const Text('Open with external app'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewError(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 16),
          Text(
            message,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _openWithExternalApp,
            icon: const Icon(Icons.open_in_new),
            label: const Text('Try opening externally'),
          ),
        ],
      ),
    );
  }

  IconData _getFileIcon() {
    if (widget.file.isImage) return Icons.image;
    if (widget.file.isVideo) return Icons.videocam;
    if (widget.file.isAudio) return Icons.audiotrack;
    if (widget.file.isDocument) return Icons.description;
    return Icons.insert_drive_file;
  }

  Future<void> _shareFile() async {
    try {
      await Share.shareXFiles([XFile(widget.file.path)]);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to share file: $e')),
        );
      }
    }
  }

  Future<void> _openWithExternalApp() async {
    try {
      final result = await OpenFilex.open(widget.file.path);
      if (result.type != ResultType.done && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to open file: ${result.message}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to open file: $e')),
        );
      }
    }
  }

  void _handleMenuAction(String action) {
    switch (action) {
      case 'info':
        _showFileInfo();
        break;
      case 'copy_path':
        _copyFilePath();
        break;
    }
  }

  void _showFileInfo() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('File Information'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoRow('Name', widget.file.name),
            _buildInfoRow('Size', widget.file.sizeFormatted),
            _buildInfoRow('Type', widget.file.mimeType),
            _buildInfoRow('Received', _formatDateTime(widget.file.receivedAt)),
            _buildInfoRow('From', widget.file.senderName),
            _buildInfoRow('Path', widget.file.path),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: SelectableText(value),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(DateTime dateTime) {
    return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _copyFilePath() async {
    await Clipboard.setData(ClipboardData(text: widget.file.path));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File path copied to clipboard')),
      );
    }
  }
}
