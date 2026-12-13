import 'dart:convert';
import 'dart:io' show HttpClient, Platform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';

const _sessionDeviceIdPreference = 'postgram_session_device_id_v1';

class SessionDeviceMetadata {
  const SessionDeviceMetadata({
    required this.deviceId,
    required this.deviceName,
    required this.deviceType,
    required this.platform,
    required this.ipAddress,
  });

  final String deviceId;
  final String deviceName;
  final String deviceType;
  final String platform;
  final String ipAddress;
}

/// Returns a random, app-install-scoped identifier used only for session records.
Future<String> getOrCreateSessionDeviceId() async {
  final preferences = await SharedPreferences.getInstance();
  final existingId = preferences.getString(_sessionDeviceIdPreference);
  if (existingId != null && existingId.isNotEmpty) return existingId;

  // Firestore generates an auto ID locally; this does not create a document.
  final deviceId =
      FirebaseFirestore.instance.collection('_session_ids').doc().id;
  await preferences.setString(_sessionDeviceIdPreference, deviceId);
  return deviceId;
}

/// Collects real platform, device type, and best-effort public IP metadata.
Future<SessionDeviceMetadata> collectSessionDeviceMetadata({
  bool resolveIp = true,
}) async {
  final deviceId = await getOrCreateSessionDeviceId();

  String platform = 'flutter';
  String deviceType = 'mobile';
  String deviceName = 'Postgram Device';

  if (kIsWeb) {
    platform = 'Web';
    deviceType = 'web';
    deviceName = 'Web Browser';
  } else {
    try {
      if (Platform.isAndroid) {
        platform = 'Android';
        deviceType = 'mobile';
        deviceName = 'Android Device';
      } else if (Platform.isIOS) {
        platform = 'iOS';
        deviceType = 'mobile';
        deviceName = 'iPhone / iPad';
      } else if (Platform.isWindows) {
        platform = 'Windows';
        deviceType = 'desktop';
        deviceName = Platform.localHostname.isNotEmpty
            ? Platform.localHostname
            : 'Windows PC';
      } else if (Platform.isMacOS) {
        platform = 'macOS';
        deviceType = 'desktop';
        deviceName = Platform.localHostname.isNotEmpty
            ? Platform.localHostname
            : 'Mac';
      } else if (Platform.isLinux) {
        platform = 'Linux';
        deviceType = 'desktop';
        deviceName = Platform.localHostname.isNotEmpty
            ? Platform.localHostname
            : 'Linux Desktop';
      }
    } catch (_) {
      // Fall back to defaults if Platform is unavailable.
    }
  }

  var ipAddress = '';
  if (resolveIp && !kIsWeb) {
    ipAddress = await _fetchPublicIpBestEffort();
  }

  return SessionDeviceMetadata(
    deviceId: deviceId,
    deviceName: deviceName,
    deviceType: deviceType,
    platform: platform,
    ipAddress: ipAddress,
  );
}

Future<String> _fetchPublicIpBestEffort() async {
  HttpClient? client;
  try {
    client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    final request =
        await client.getUrl(Uri.parse('https://api.ipify.org?format=json'));
    final response = await request.close().timeout(const Duration(seconds: 2));
    if (response.statusCode != 200) return '';
    final body = await utf8.decodeStream(response);
    final decoded = jsonDecode(body);
    if (decoded is Map && decoded['ip'] is String) {
      return decoded['ip'] as String;
    }
  } catch (_) {
    // Non-fatal when offline or blocked.
  } finally {
    client?.close(force: true);
  }
  return '';
}
