import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/group_model.dart';

class GroupShareProgressDialog extends StatelessWidget {
  final GroupShareSession session;
  final VoidCallback? onCancel;
  final VoidCallback? onClose;

  const GroupShareProgressDialog({
    Key? key,
    required this.session,
    this.onCancel,
    this.onClose,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Container(
        width: MediaQuery.of(context).size.width * 0.9,
        constraints: const BoxConstraints(maxWidth: 500),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(context),
            const SizedBox(height: 20),
            _buildOverallProgress(context),
            const SizedBox(height: 20),
            _buildDeviceList(context),
            const SizedBox(height: 20),
            _buildActions(context),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            Icons.broadcast_on_personal,
            color: Theme.of(context).colorScheme.primary,
            size: 24,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Broadcasting Files',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                session.name,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                ),
              ),
            ],
          ),
        ),
        if (session.status == GroupShareStatus.completed ||
            session.status == GroupShareStatus.failed ||
            session.status == GroupShareStatus.cancelled)
          IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.close),
            tooltip: 'Close',
          ),
      ],
    );
  }

  Widget _buildOverallProgress(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.3),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Overall Progress',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '${(session.overallProgress * 100).toInt()}%',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: session.overallProgress,
            backgroundColor: Theme.of(context).colorScheme.surfaceVariant,
            valueColor: AlwaysStoppedAnimation<Color>(
              Theme.of(context).colorScheme.primary,
            ),
            borderRadius: BorderRadius.circular(4),
            minHeight: 8,
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildProgressStat(
                context,
                'Completed',
                session.completedDevices.toString(),
                Colors.green,
              ),
              _buildProgressStat(
                context,
                'Failed',
                session.failedDevices.toString(),
                Colors.red,
              ),
              _buildProgressStat(
                context,
                'Pending',
                session.pendingDevices.toString(),
                Colors.orange,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProgressStat(
    BuildContext context,
    String label,
    String value,
    Color color,
  ) {
    return Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
          ),
        ),
      ],
    );
  }

  Widget _buildDeviceList(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxHeight: 300),
      child: ListView.separated(
        shrinkWrap: true,
        itemCount: session.targetDevices.length,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final device = session.targetDevices.values.elementAt(index);
          return _buildDeviceItem(context, device, index);
        },
      ),
    );
  }

  Widget _buildDeviceItem(BuildContext context, GroupShareDevice device, int index) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _getDeviceStatusColor(device.status).withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: _getDeviceStatusColor(device.status).withOpacity(0.3),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                _getDeviceStatusIcon(device.status),
                color: _getDeviceStatusColor(device.status),
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      device.deviceName,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (device.currentFileName != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Transferring: ${device.currentFileName}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              Text(
                '${(device.progress * 100).toInt()}%',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: _getDeviceStatusColor(device.status),
                ),
              ),
            ],
          ),
          if (device.status == DeviceShareStatus.transferring ||
              device.status == DeviceShareStatus.connecting) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: device.progress,
              backgroundColor: Theme.of(context).colorScheme.surfaceVariant,
              valueColor: AlwaysStoppedAnimation<Color>(
                _getDeviceStatusColor(device.status),
              ),
              borderRadius: BorderRadius.circular(2),
            ),
          ],
          if (device.errorMessage != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.error_outline,
                    color: Colors.red,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      device.errorMessage!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.red,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    ).animate().fadeIn(delay: (index * 100).ms);
  }

  Widget _buildActions(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (session.status == GroupShareStatus.broadcasting && onCancel != null)
          TextButton(
            onPressed: onCancel,
            child: const Text('Cancel'),
          ),
        if (session.status == GroupShareStatus.completed ||
            session.status == GroupShareStatus.failed ||
            session.status == GroupShareStatus.cancelled)
          ElevatedButton(
            onPressed: onClose,
            child: const Text('Close'),
          ),
      ],
    );
  }

  Color _getDeviceStatusColor(DeviceShareStatus status) {
    switch (status) {
      case DeviceShareStatus.pending:
        return Colors.grey;
      case DeviceShareStatus.connecting:
        return Colors.blue;
      case DeviceShareStatus.transferring:
        return Colors.orange;
      case DeviceShareStatus.completed:
        return Colors.green;
      case DeviceShareStatus.failed:
        return Colors.red;
      case DeviceShareStatus.cancelled:
        return Colors.grey;
    }
  }

  IconData _getDeviceStatusIcon(DeviceShareStatus status) {
    switch (status) {
      case DeviceShareStatus.pending:
        return Icons.schedule;
      case DeviceShareStatus.connecting:
        return Icons.link;
      case DeviceShareStatus.transferring:
        return Icons.upload;
      case DeviceShareStatus.completed:
        return Icons.check_circle;
      case DeviceShareStatus.failed:
        return Icons.error;
      case DeviceShareStatus.cancelled:
        return Icons.cancel;
    }
  }
}
