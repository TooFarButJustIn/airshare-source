import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/received_file_model.dart';
import '../services/received_files_service.dart';
import '../widgets/received_file_card.dart';
import 'file_preview_screen.dart';

class ReceivedFilesScreen extends StatefulWidget {
  const ReceivedFilesScreen({Key? key}) : super(key: key);

  @override
  State<ReceivedFilesScreen> createState() => _ReceivedFilesScreenState();
}

class _ReceivedFilesScreenState extends State<ReceivedFilesScreen>
    with TickerProviderStateMixin {
  late AnimationController _animationController;
  String _selectedFilter = 'all';
  bool _isGridView = false;

  final List<Map<String, dynamic>> _filterOptions = [
    {'key': 'all', 'label': 'All Files', 'icon': Icons.folder},
    {'key': 'image', 'label': 'Images', 'icon': Icons.image},
    {'key': 'video', 'label': 'Videos', 'icon': Icons.videocam},
    {'key': 'audio', 'label': 'Audio', 'icon': Icons.audiotrack},
    {'key': 'document', 'label': 'Documents', 'icon': Icons.description},
  ];

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Consumer<ReceivedFilesService>(
        builder: (context, receivedFilesService, _) {
          if (!receivedFilesService.isInitialized) {
            return const Center(child: CircularProgressIndicator());
          }

          final filteredFiles = _getFilteredFiles(receivedFilesService);

          return Column(
            children: [
              _buildHeader(receivedFilesService),
              _buildFilterChips(),
              Expanded(
                child: filteredFiles.isEmpty
                    ? _buildEmptyState()
                    : _buildFilesList(filteredFiles),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(ReceivedFilesService service) {
    return Container(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Received Files',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${service.totalFiles} files • ${service.totalSizeFormatted}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: () => setState(() => _isGridView = !_isGridView),
                    icon: Icon(_isGridView ? Icons.list : Icons.grid_view),
                    tooltip: _isGridView ? 'List view' : 'Grid view',
                  ),
                  IconButton(
                    onPressed: () => service.refreshFiles(),
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Refresh',
                  ),
                  if (service.totalFiles > 0)
                    PopupMenuButton<String>(
                      onSelected: _handleMenuAction,
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'clear_all',
                          child: ListTile(
                            leading: Icon(Icons.delete_sweep, color: Colors.red),
                            title: Text('Clear All Files'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'cleanup',
                          child: ListTile(
                            leading: Icon(Icons.cleaning_services),
                            title: Text('Cleanup Missing Files'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips() {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _filterOptions.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final option = _filterOptions[index];
          final isSelected = _selectedFilter == option['key'];
          
          return FilterChip(
            selected: isSelected,
            onSelected: (selected) {
              setState(() => _selectedFilter = option['key']);
            },
            avatar: Icon(
              option['icon'],
              size: 18,
              color: isSelected
                  ? Theme.of(context).colorScheme.onPrimary
                  : Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            ),
            label: Text(option['label']),
            backgroundColor: Theme.of(context).colorScheme.surface,
            selectedColor: Theme.of(context).colorScheme.primary,
            checkmarkColor: Theme.of(context).colorScheme.onPrimary,
            labelStyle: TextStyle(
              color: isSelected
                  ? Theme.of(context).colorScheme.onPrimary
                  : Theme.of(context).colorScheme.onSurface,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.3),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Icon(
              _selectedFilter == 'all' ? Icons.folder_open : _getFilterIcon(),
              size: 64,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            _selectedFilter == 'all' 
                ? 'No files received yet'
                : 'No ${_selectedFilter} files',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _selectedFilter == 'all'
                ? 'Files you receive will appear here'
                : 'No ${_selectedFilter} files have been received',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms);
  }

  Widget _buildFilesList(List<ReceivedFile> files) {
    if (_isGridView) {
      return _buildGridView(files);
    } else {
      return _buildListView(files);
    }
  }

  Widget _buildListView(List<ReceivedFile> files) {
    return ListView.separated(
      padding: const EdgeInsets.all(24),
      itemCount: files.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(CurvedAnimation(
            parent: _animationController,
            curve: Interval(
              index * 0.1,
              1.0,
              curve: Curves.easeOut,
            ),
          )),
          child: ReceivedFileCard(
            file: files[index],
            onTap: () => _openFile(files[index]),
            onDelete: () => _deleteFile(files[index]),
          ),
        );
      },
    );
  }

  Widget _buildGridView(List<ReceivedFile> files) {
    return GridView.builder(
      padding: const EdgeInsets.all(24),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.8,
      ),
      itemCount: files.length,
      itemBuilder: (context, index) {
        return ScaleTransition(
          scale: Tween<double>(
            begin: 0.8,
            end: 1.0,
          ).animate(CurvedAnimation(
            parent: _animationController,
            curve: Interval(
              index * 0.1,
              1.0,
              curve: Curves.easeOut,
            ),
          )),
          child: ReceivedFileCard(
            file: files[index],
            isGridView: true,
            onTap: () => _openFile(files[index]),
            onDelete: () => _deleteFile(files[index]),
          ),
        );
      },
    );
  }

  List<ReceivedFile> _getFilteredFiles(ReceivedFilesService service) {
    if (_selectedFilter == 'all') {
      return service.receivedFiles;
    }
    return service.getFilesByType(_selectedFilter);
  }

  IconData _getFilterIcon() {
    final option = _filterOptions.firstWhere(
      (opt) => opt['key'] == _selectedFilter,
      orElse: () => _filterOptions.first,
    );
    return option['icon'];
  }

  void _openFile(ReceivedFile file) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => FilePreviewScreen(file: file),
      ),
    );
  }

  void _deleteFile(ReceivedFile file) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete File'),
        content: Text('Are you sure you want to delete "${file.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              context.read<ReceivedFilesService>().removeReceivedFile(file.id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Deleted ${file.name}')),
              );
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _handleMenuAction(String action) {
    final service = context.read<ReceivedFilesService>();
    
    switch (action) {
      case 'clear_all':
        _showClearAllDialog(service);
        break;
      case 'cleanup':
        service.cleanupMissingFiles();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cleaned up missing files')),
        );
        break;
    }
  }

  void _showClearAllDialog(ReceivedFilesService service) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Files'),
        content: const Text(
          'Are you sure you want to delete all received files? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              service.clearAllReceivedFiles();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('All files cleared')),
              );
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
  }
}
