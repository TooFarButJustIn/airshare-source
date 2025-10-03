import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/group_model.dart';

class GroupShareCard extends StatelessWidget {
  final GroupShareSession session;
  final VoidCallback? onTap;
  final VoidCallback? onCancel;
  final VoidCallback? onRetry;

  const GroupShareCard({
    Key? key,
    required this.session,
    this.onTap,
    this.onCancel,
    this.onRetry,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: _getStatusColor(context).withOpacity(0.3),
          width: 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context),
              const SizedBox(height: 12),
              _buildProgress(context),
              const SizedBox(height: 12),
              _buildDeviceStats(context),
              if (session.status == GroupShareStatus.failed ||
                  session.hasFailures) ...[
                const SizedBox(height: 12),
                _buildActions(context),
              ],
            ],
          ),
        ),
      ),
    ).animate().fadeIn(duration: 300.ms).slideX(begin: 0.2);
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: _getStatusColor(context).withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            _getStatusIcon(),
            color: _getStatusColor(context),
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                session.name,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                _getStatusText(),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: _getStatusColor(context),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        if (session.status == GroupShareStatus.broadcasting && onCancel != null)
          IconButton(
            onPressed: onCancel,
            icon: const Icon(Icons.close),
            iconSize: 20,
            tooltip: 'Cancel',
          ),
      ],
    );
  }

  Widget _buildProgress(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Overall Progress',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
              ),
            ),
            Text(
              '${(session.overallProgress * 100).toInt()}%',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: _getStatusColor(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: session.overallProgress,
          backgroundColor: Theme.of(context).colorScheme.surfaceVariant,
          valueColor: AlwaysStoppedAnimation<Color>(_getStatusColor(context)),
          borderRadius: BorderRadius.circular(4),
        ),
      ],
    );
  }

  Widget _buildDeviceStats(BuildContext context) {
    return Row(
      children: [
        _buildStatChip(
          context,
          Icons.devices,
          '${session.totalDevices}',
          'Total',
          Colors.blue,
        ),
        const SizedBox(width: 8),
        _buildStatChip(
          context,
          Icons.check_circle,
          '${session.completedDevices}',
          'Done',
          Colors.green,
        ),
        if (session.failedDevices > 0) ...[
          const SizedBox(width: 8),
          _buildStatChip(
            context,
            Icons.error,
            '${session.failedDevices}',
            'Failed',
            Colors.red,
          ),
        ],
        if (session.pendingDevices > 0) ...[
          const SizedBox(width: 8),
          _buildStatChip(
            context,
            Icons.pending,
            '${session.pendingDevices}',
            'Pending',
            Colors.orange,
          ),
        ],
      ],
    );
  }

  Widget _buildStatChip(
    BuildContext context,
    IconData icon,
    String count,
    String label,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            count,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 2),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color.withOpacity(0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions(BuildContext context) {
    return Row(
      children: [
        if (session.hasFailures && onRetry != null)
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Retry Failed'),
            style: TextButton.styleFrom(
              foregroundColor: Colors.orange,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            ),
          ),
        const Spacer(),
        if (session.errorMessage != null)
          Tooltip(
            message: session.errorMessage!,
            child: Icon(
              Icons.info_outline,
              size: 16,
              color: Theme.of(context).colorScheme.error,
            ),
          ),
      ],
    );
  }

  Color _getStatusColor(BuildContext context) {
    switch (session.status) {
      case GroupShareStatus.preparing:
        return Colors.blue;
      case GroupShareStatus.broadcasting:
        return Colors.orange;
      case GroupShareStatus.completed:
        return session.hasFailures ? Colors.amber : Colors.green;
      case GroupShareStatus.failed:
        return Colors.red;
      case GroupShareStatus.cancelled:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon() {
    switch (session.status) {
      case GroupShareStatus.preparing:
        return Icons.schedule;
      case GroupShareStatus.broadcasting:
        return Icons.broadcast_on_personal;
      case GroupShareStatus.completed:
        return session.hasFailures ? Icons.warning : Icons.check_circle;
      case GroupShareStatus.failed:
        return Icons.error;
      case GroupShareStatus.cancelled:
        return Icons.cancel;
    }
  }

  String _getStatusText() {
    switch (session.status) {
      case GroupShareStatus.preparing:
        return 'Preparing to broadcast...';
      case GroupShareStatus.broadcasting:
        return 'Broadcasting to ${session.totalDevices} devices';
      case GroupShareStatus.completed:
        if (session.hasFailures) {
          return 'Completed with ${session.failedDevices} failures';
        }
        return 'Successfully shared to all devices';
      case GroupShareStatus.failed:
        return 'Broadcast failed';
      case GroupShareStatus.cancelled:
        return 'Broadcast cancelled';
    }
  }
}
