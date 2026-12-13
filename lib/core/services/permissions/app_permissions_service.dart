import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Requests all required app permissions upfront on first install/launch so
/// audio/video calls, live streaming, media uploads, notifications, and
/// contacts work without late permission failures.
class AppPermissionsService {
  AppPermissionsService._();

  static const String _kInitialPermissionsRequested =
      'postgram_initial_permissions_requested_v1';

  static bool _isInFlight = false;

  static bool get _isMobile =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Requests all core permissions once after installation/first launch.
  static Future<void> requestInitialPermissionsIfNeeded() async {
    if (!_isMobile || _isInFlight) return;
    _isInFlight = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_kInitialPermissionsRequested) == true) {
        return;
      }

      final permissions = <Permission>[
        Permission.camera,
        Permission.microphone,
        Permission.notification,
        Permission.photos,
        Permission.videos,
        Permission.contacts,
        if (Platform.isAndroid) Permission.bluetoothConnect,
      ];

      for (final permission in permissions) {
        try {
          final status = await permission.status;
          if (!status.isGranted && !status.isLimited) {
            await permission.request();
          }
        } catch (_) {
          // Ignore OS-specific unsupported permissions.
        }
      }

      await prefs.setBool(_kInitialPermissionsRequested, true);
    } catch (_) {
      // Never block app startup if permission_handler/prefs is unavailable.
    } finally {
      _isInFlight = false;
    }
  }

  /// Ensures microphone (and camera for video calls) are granted before starting
  /// or joining an audio/video call. Returns true if granted.
  static Future<bool> ensureCallPermissions({required bool isVideo}) async {
    if (!_isMobile) return true;
    try {
      final micStatus = await Permission.microphone.status;
      if (!micStatus.isGranted) {
        final requestedMic = await Permission.microphone.request();
        if (!requestedMic.isGranted) return false;
      }

      if (isVideo) {
        final camStatus = await Permission.camera.status;
        if (!camStatus.isGranted) {
          final requestedCam = await Permission.camera.request();
          if (!requestedCam.isGranted) return false;
        }
      }

      if (Platform.isAndroid) {
        try {
          final btStatus = await Permission.bluetoothConnect.status;
          if (!btStatus.isGranted) {
            await Permission.bluetoothConnect.request();
          }
        } catch (_) {}
      }
      return true;
    } catch (_) {
      return true;
    }
  }
}
