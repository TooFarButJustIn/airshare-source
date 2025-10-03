import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/device_model.dart';
import '../models/group_model.dart';
import '../services/group_share_service.dart';
import '../services/network_service.dart';
import '../services/file_service.dart';
import '../widgets/device_selection_card.dart';
import '../widgets/group_share_card.dart';
import '../widgets/group_share_progress_dialog.dart';

class GroupShareScreen extends StatefulWidget {
  const GroupShareScreen({Key? key}) : super(key: key);

  @override
  State<GroupShareScreen> createState() => _GroupShareScreenState();
}

class _GroupShareScreenState extends State<GroupShareScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  final Set<String> _selectedDeviceIds = {};
  final TextEditingController _sessionNameController = TextEditingController();
  bool _isStartingShare = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _sessionNameController.text = 'Group Share ${DateTime.now().day}/${DateTime.now().month}';
  }

  @override
  void dispose() {
    _tabController.dispose();
    _sessionNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Group Share'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.broadcast_on_personal), text: 'Broadcast'),
            Tab(icon: Icon(Icons.history), text: 'Active'),
            Tab(icon: Icon(Icons.bookmark), text: 'Presets'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildBroadcastTab(),
          _buildActiveTab(),
          _buildPresetsTab(),
        ],
      ),
    );
  }

  Widget _buildBroadcastTab() {
    return Consumer3<NetworkService, FileService, GroupShareService>(
      builder: (context, networkService, fileService, groupShareService, _) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSessionNameInput(),
              const SizedBox(height: 16),
              _buildSelectedFilesInfo(fileService),
              const SizedBox(height: 16),
              _buildDeviceSelection(networkService),
              const Spacer(),
              _buildBroadcastButton(fileService, groupShareService),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSessionNameInput() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Session Name',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _sessionNameController,
              decoration: InputDecoration(
                hintText: 'Enter a name for this broadcast session',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.3),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectedFilesInfo(FileService fileService) {
    if (fileService.selectedFiles.isEmpty) {
      return Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: Colors.orange.withOpacity(0.3),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                Icons.warning_amber,
                color: Colors.orange,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'No Files Selected',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: Colors.orange,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Go to the Files tab to select files for broadcasting',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.orange.withOpacity(0.8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: Colors.green.withOpacity(0.3),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.folder,
                color: Colors.green,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${fileService.selectedFiles.length} Files Ready',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Total size: ${fileService.totalSizeFormatted}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceSelection(NetworkService networkService) {
    return Expanded(
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Select Devices',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  if (_selectedDeviceIds.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_selectedDeviceIds.length} selected',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: networkService.discoveredDevices.isEmpty
                    ? _buildEmptyDevicesState(networkService)
                    : _buildDevicesList(networkService.discoveredDevices),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyDevicesState(NetworkService networkService) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            networkService.isDiscovering ? Icons.radar : Icons.devices,
            size: 64,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
          ),
          const SizedBox(height: 16),
          Text(
            networkService.isDiscovering ? 'Searching for devices...' : 'No devices found',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Make sure devices are on the same network\nand have AirShare running',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
            ),
            textAlign: TextAlign.center,
          ),
          if (!networkService.isDiscovering) ...[
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => networkService.startDiscovery(),
              icon: const Icon(Icons.refresh),
              label: const Text('Start Discovery'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDevicesList(List<Device> devices) {
    return ListView.separated(
      itemCount: devices.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final device = devices[index];
        return DeviceSelectionCard(
          device: device,
          isSelected: _selectedDeviceIds.contains(device.id),
          onSelectionChanged: (selected) {
            setState(() {
              if (selected) {
                _selectedDeviceIds.add(device.id);
              } else {
                _selectedDeviceIds.remove(device.id);
              }
            });
          },
        ).animate().fadeIn(delay: (index * 50).ms).slideX(begin: 0.2);
      },
    );
  }

  Widget _buildBroadcastButton(FileService fileService, GroupShareService groupShareService) {
    final canBroadcast = fileService.selectedFiles.isNotEmpty &&
        _selectedDeviceIds.isNotEmpty &&
        _sessionNameController.text.trim().isNotEmpty &&
        !_isStartingShare;

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: canBroadcast ? () => _startGroupShare(fileService, groupShareService) : null,
        icon: _isStartingShare
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    Theme.of(context).colorScheme.onPrimary,
                  ),
                ),
              )
            : const Icon(Icons.broadcast_on_personal),
        label: Text(_isStartingShare ? 'Starting Broadcast...' : 'Start Broadcast'),
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Theme.of(context).colorScheme.onPrimary,
        ),
      ),
    );
  }

  Widget _buildActiveTab() {
    return Consumer<GroupShareService>(
      builder: (context, groupShareService, _) {
        final activeSessions = groupShareService.activeSessions;
        
        if (activeSessions.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.broadcast_on_personal,
                  size: 64,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                ),
                const SizedBox(height: 16),
                Text(
                  'No Active Broadcasts',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Active broadcast sessions will appear here',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: activeSessions.length,
          separatorBuilder: (context, index) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final session = activeSessions[index];
            return GroupShareCard(
              session: session,
              onTap: () => _showProgressDialog(session, groupShareService),
              onCancel: () => groupShareService.cancelGroupShare(session.id),
              onRetry: () => groupShareService.retryFailedTransfers(session.id),
            );
          },
        );
      },
    );
  }

  Widget _buildPresetsTab() {
    return Consumer<GroupShareService>(
      builder: (context, groupShareService, _) {
        final presets = groupShareService.presets;
        
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Text(
                    'Device Groups',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: _showCreatePresetDialog,
                    icon: const Icon(Icons.add),
                    tooltip: 'Create Preset',
                  ),
                ],
              ),
            ),
            Expanded(
              child: presets.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.bookmark_border,
                            size: 64,
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No Device Groups',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Save frequently used device combinations\nfor quick broadcasting',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: presets.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final preset = presets[index];
                        return _buildPresetCard(preset, groupShareService);
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPresetCard(GroupSharePreset preset, GroupShareService groupShareService) {
    final availableDevices = groupShareService.getAvailableDevicesForPreset(preset.id);
    
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
        ),
      ),
      child: InkWell(
        onTap: () => _usePreset(preset, availableDevices),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.bookmark,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      preset.name,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  PopupMenuButton(
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete, color: Colors.red),
                            const SizedBox(width: 8),
                            Text('Delete'),
                          ],
                        ),
                      ),
                    ],
                    onSelected: (value) {
                      if (value == 'delete') {
                        groupShareService.deletePreset(preset.id);
                      }
                    },
                  ),
                ],
              ),
              if (preset.description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  preset.description,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${preset.deviceIds.length} devices',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Colors.blue,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: availableDevices.isNotEmpty ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${availableDevices.length} available',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: availableDevices.isNotEmpty ? Colors.green : Colors.red,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _startGroupShare(FileService fileService, GroupShareService groupShareService) async {
    setState(() {
      _isStartingShare = true;
    });

    try {
      final networkService = context.read<NetworkService>();
      final selectedDevices = networkService.discoveredDevices
          .where((device) => _selectedDeviceIds.contains(device.id))
          .toList();

      final filePaths = fileService.selectedFiles.map((file) => file.path).toList();

      final session = await groupShareService.startGroupShare(
        sessionName: _sessionNameController.text.trim(),
        filePaths: filePaths,
        targetDevices: selectedDevices,
      );

      // Switch to active tab and show progress dialog
      _tabController.animateTo(1);
      _showProgressDialog(session, groupShareService);

      // Clear selections
      setState(() {
        _selectedDeviceIds.clear();
      });

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to start broadcast: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        _isStartingShare = false;
      });
    }
  }

  void _showProgressDialog(GroupShareSession session, GroupShareService groupShareService) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => GroupShareProgressDialog(
        session: session,
        onCancel: () {
          groupShareService.cancelGroupShare(session.id);
          Navigator.of(context).pop();
        },
        onClose: () => Navigator.of(context).pop(),
      ),
    );
  }

  void _showCreatePresetDialog() {
    if (_selectedDeviceIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select devices first'),
        ),
      );
      return;
    }

    final nameController = TextEditingController();
    final descriptionController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create Device Group'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Group Name',
                hintText: 'e.g., Classroom Devices',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: descriptionController,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
                hintText: 'Brief description of this group',
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (nameController.text.trim().isNotEmpty) {
                context.read<GroupShareService>().savePreset(
                  name: nameController.text.trim(),
                  description: descriptionController.text.trim(),
                  deviceIds: _selectedDeviceIds.toList(),
                );
                Navigator.of(context).pop();
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _usePreset(GroupSharePreset preset, List<Device> availableDevices) {
    if (availableDevices.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No devices from this preset are currently available'),
        ),
      );
      return;
    }

    setState(() {
      _selectedDeviceIds.clear();
      _selectedDeviceIds.addAll(availableDevices.map((d) => d.id));
    });

    context.read<GroupShareService>().updatePresetUsage(preset.id);
    _tabController.animateTo(0);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Selected ${availableDevices.length} devices from "${preset.name}"'),
      ),
    );
  }
}
