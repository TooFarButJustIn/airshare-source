import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/device_model.dart';

class DeviceSelectionCard extends StatelessWidget {
  final Device device;
  final bool isSelected;
  final ValueChanged<bool> onSelectionChanged;
  final bool isEnabled;

  const DeviceSelectionCard({
    Key? key,
    required this.device,
    required this.isSelected,
    required this.onSelectionChanged,
    this.isEnabled = true,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isSelected
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.outline.withOpacity(0.3),
          width: isSelected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: isEnabled ? () => onSelectionChanged(!isSelected) : null,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: isSelected
                ? Theme.of(context).colorScheme.primary.withOpacity(0.05)
                : null,
          ),
          child: Row(
            children: [
              // Device icon
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _getDeviceColor(context).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  _getDeviceIcon(),
                  color: _getDeviceColor(context),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              
              // Device info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      device.name,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isEnabled
                            ? null
                            : Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          Icons.wifi,
                          size: 12,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          device.address?.address ?? 'Unknown',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: _getDeviceColor(context).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            device.type.name.toUpperCase(),
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: _getDeviceColor(context),
                              fontWeight: FontWeight.w500,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              
              // Selection indicator
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                child: isSelected
                    ? Icon(
                        Icons.check_circle,
                        color: Theme.of(context).colorScheme.primary,
                        size: 24,
                      ).animate().scale(duration: 200.ms)
                    : Icon(
                        Icons.radio_button_unchecked,
                        color: Theme.of(context).colorScheme.outline,
                        size: 24,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _getDeviceIcon() {
    switch (device.type) {
      case DeviceType.android:
        return Icons.android;
      case DeviceType.iOS:
        return Icons.phone_iphone;
      case DeviceType.windows:
        return Icons.computer;
      case DeviceType.mac:
        return Icons.laptop_mac;
      case DeviceType.linux:
        return Icons.computer;
      case DeviceType.web:
        return Icons.web;
      default:
        return Icons.device_unknown;
    }
  }

  Color _getDeviceColor(BuildContext context) {
    switch (device.type) {
      case DeviceType.android:
        return Colors.green;
      case DeviceType.iOS:
        return Colors.blue;
      case DeviceType.windows:
        return Colors.indigo;
      case DeviceType.mac:
        return Colors.grey;
      case DeviceType.linux:
        return Colors.orange;
      case DeviceType.web:
        return Colors.purple;
      default:
        return Theme.of(context).colorScheme.primary;
    }
  }
}
