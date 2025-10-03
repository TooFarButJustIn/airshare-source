import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/material.dart';
import 'dart:io' show Platform;

class PermissionService {
  static Future<bool> requestPermissions() async {
    List<Permission> permissions;

    if (Platform.isAndroid) {
      permissions = [
        Permission.storage, // On newer Android, consider manageExternalStorage if needed
        Permission.camera,
        Permission.microphone,
        Permission.location,
        Permission.nearbyWifiDevices,
      ];
    } else if (Platform.isIOS) {
      // iOS does not support storage or nearbyWifiDevices permissions via plugin
      permissions = [
        Permission.photos, // access to photo library
        Permission.camera,
        Permission.microphone,
        Permission.locationWhenInUse,
      ];
    } else {
      permissions = [];
    }

    if (permissions.isEmpty) return true;

    final statuses = await permissions.request();

    return statuses.values.every((status) =>
        status == PermissionStatus.granted ||
        status == PermissionStatus.limited);
  }

  static Future<bool> hasStoragePermission() async {
    return await Permission.storage.isGranted;
  }

  static Future<bool> hasLocationPermission() async {
    return await Permission.location.isGranted;
  }
}
