import 'package:cloud_firestore/cloud_firestore.dart';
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
  final Map<String, String> services;

  factory SystemStatus.fromMap(Map<String, dynamic>? data) {
    if (data == null || data.isEmpty) return const SystemStatus();
    final rawServices = data['services'];
    final parsedServices = <String, String>{};
    if (rawServices is Map) {
      for (final entry in rawServices.entries) {
        parsedServices[entry.key.toString()] = entry.value.toString();
      }
    }
    return SystemStatus(
      maintenanceMode: data['maintenanceMode'] == true,
      maintenanceMessage: (data['maintenanceMessage'] as String?)?.trim().isNotEmpty == true
          ? (data['maintenanceMessage'] as String).trim()
          : const SystemStatus().maintenanceMessage,
      minRequiredVersion: (data['minRequiredVersion'] ?? '1.0.0').toString(),
      latestVersion: (data['latestVersion'] ?? '1.0.0').toString(),
      services: parsedServices.isEmpty
          ? const SystemStatus().services
          : parsedServices,
    );
  }
}

/// Streams live platform status & version config from Cloud Firestore
/// (`app_config/system_status`), falling back to operational defaults if
/// the config document has not been created yet.
class SystemStatusRepository {
  SystemStatusRepository([FirebaseFirestore? firestore])
      : _firestoreInstance = firestore;

  final FirebaseFirestore? _firestoreInstance;

  FirebaseFirestore get _firestore =>
      _firestoreInstance ?? FirebaseFirestore.instance;

  Stream<SystemStatus> streamStatus() {
    return _firestore
        .collection('app_config')
        .doc('system_status')
        .snapshots()
        .map((doc) => SystemStatus.fromMap(doc.data()))
        .handleError((_) => const SystemStatus());
  }
}
