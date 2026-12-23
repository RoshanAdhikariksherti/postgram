import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

final systemStatusRepositoryProvider = Provider<SystemStatusRepository>((ref) {
  return SystemStatusRepository(FirebaseFirestore.instance);
});

final systemStatusProvider = StreamProvider.autoDispose<SystemStatus>((ref) {
  return ref.watch(systemStatusRepositoryProvider).streamStatus();
});

class SystemStatus {
  const SystemStatus({
    this.maintenanceMode = false,
    this.maintenanceMessage =
        'Postgram is currently undergoing scheduled maintenance. Please check back shortly.',
    this.minRequiredVersion = '1.0.0',
    this.latestVersion = '1.0.0',
    this.releaseNotes = '',
    this.androidStoreUrl = '',
    this.iosStoreUrl = '',
    this.webAppUrl = '',
    this.updatedAt,
    this.services = const {
      'Firebase Auth': 'Operational',
      'Cloud Firestore': 'Operational',
      'Cloudinary Media CDN': 'Operational',
      'Cloudinary Cloud Storage': 'Operational',
      'WebRTC Live & Calls': 'Operational',
      'Push Notifications (FCM)': 'Operational',
    },
  });

  final bool maintenanceMode;
  final String maintenanceMessage;
  final String minRequiredVersion;
  final String latestVersion;
  final String releaseNotes;
  final String androidStoreUrl;
  final String iosStoreUrl;
  final String webAppUrl;
  final DateTime? updatedAt;
  final Map<String, String> services;

  bool get hasDegradedService => services.values.any((status) {
        final low = status.toLowerCase();
        return low.contains('down') ||
            low.contains('degraded') ||
            low.contains('outage') ||
            low.contains('maintenance');
      });

  String? get platformUpdateUrl {
    if (kIsWeb) {
      return webAppUrl.trim().isNotEmpty ? webAppUrl.trim() : null;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return androidStoreUrl.trim().isNotEmpty ? androidStoreUrl.trim() : null;
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return iosStoreUrl.trim().isNotEmpty ? iosStoreUrl.trim() : null;
      default:
        return webAppUrl.trim().isNotEmpty ? webAppUrl.trim() : null;
    }
  }

  factory SystemStatus.fromMap(Map<String, dynamic>? data) {
    if (data == null || data.isEmpty) return const SystemStatus();
    final rawServices = data['services'];
    final parsedServices = <String, String>{};
    if (rawServices is Map) {
      for (final entry in rawServices.entries) {
        parsedServices[entry.key.toString()] = entry.value.toString();
      }
    }
    final rawUpdated = data['updatedAt'];
    final updatedAt = rawUpdated is Timestamp ? rawUpdated.toDate() : null;
    return SystemStatus(
      maintenanceMode: data['maintenanceMode'] == true,
      maintenanceMessage:
          (data['maintenanceMessage'] as String?)?.trim().isNotEmpty == true
              ? (data['maintenanceMessage'] as String).trim()
              : const SystemStatus().maintenanceMessage,
      minRequiredVersion: (data['minRequiredVersion'] ?? '1.0.0').toString(),
      latestVersion: (data['latestVersion'] ?? '1.0.0').toString(),
      releaseNotes: (data['releaseNotes'] ?? '').toString().trim(),
      androidStoreUrl: (data['androidStoreUrl'] ?? '').toString().trim(),
      iosStoreUrl: (data['iosStoreUrl'] ?? '').toString().trim(),
      webAppUrl: (data['webAppUrl'] ?? '').toString().trim(),
      updatedAt: updatedAt,
      services: parsedServices.isEmpty
          ? const SystemStatus().services
          : parsedServices,
    );
  }
}

/// Streams live platform status & version config from Cloud Firestore
/// (`app_config/system_status`), checks live server reachability, and resolves
/// deep links.
class SystemStatusRepository {
  SystemStatusRepository([FirebaseFirestore? firestore])
      : _firestoreInstance = firestore;

  final FirebaseFirestore? _firestoreInstance;

  FirebaseFirestore get _firestore =>
      _firestoreInstance ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> get _statusDoc =>
      _firestore.collection('app_config').doc('system_status');

  Stream<SystemStatus> streamStatus() {
    return _statusDoc
        .snapshots()
        .map((doc) => SystemStatus.fromMap(doc.data()))
        .handleError((_) => const SystemStatus());
  }

  Future<SystemStatus> fetchStatusOnce() async {
    try {
      final doc = await _statusDoc
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 6));
      return SystemStatus.fromMap(doc.data());
    } catch (_) {
      return const SystemStatus();
    }
  }

  /// Verifies live connectivity against Cloud Firestore server.
  Future<bool> checkConnection() async {
    try {
      await _statusDoc
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 5));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Best-effort client error logging for signed-in users.
  Future<void> logClientError({
    required String message,
    String? route,
  }) async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null || uid.isEmpty) return;
      await _firestore.collection('client_error_logs').add({
        'userId': uid,
        'message': message.trim(),
        if (route != null && route.isNotEmpty) 'route': route,
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Non-blocking telemetry.
    }
  }

  /// Resolves relative paths, custom-scheme URIs (`postgram://...`), or
  /// HTTPS links (`https://postgram.app/...`) into an in-app GoRouter path.
  static String resolveDeepLink(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return '/home';
    if (trimmed.startsWith('/')) return trimmed;

    final parsed = Uri.tryParse(trimmed);
    if (parsed == null) return '/home';

    if (parsed.scheme == 'postgram') {
      final segments = <String>[
        if (parsed.host.isNotEmpty) parsed.host,
        ...parsed.pathSegments.where((s) => s.isNotEmpty),
      ];
      if (segments.isEmpty) return '/home';
      final path = '/${segments.join('/')}';
      return parsed.hasQuery ? '$path?${parsed.query}' : path;
    }

    if (parsed.hasScheme &&
        (parsed.scheme == 'http' || parsed.scheme == 'https')) {
      final path = parsed.path.isEmpty ? '/home' : parsed.path;
      return parsed.hasQuery ? '$path?${parsed.query}' : path;
    }

    return '/$trimmed';
  }
}
