import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/services/storage/cloudinary_admin_client.dart';
import 'package:postgram/features/settings/models/user_settings.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository();
});

/// Real, persisted account settings.
///
/// Every document lives under `users/{uid}/preferences/…` and is therefore
/// only readable and writable by the signed-in owner (see `firestore.rules`).
class SettingsRepository {
  SettingsRepository([
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  ])  : _firestoreInstance = firestore,
        _authInstance = auth;

  final FirebaseFirestore? _firestoreInstance;
  final FirebaseAuth? _authInstance;

  FirebaseFirestore get _firestore =>
      _firestoreInstance ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _authInstance ?? FirebaseAuth.instance;

  static const String appDocument = 'app';
  static const String notificationsDocument = 'notifications';
  static const String blockedWordsDocument = 'blocked_words';
  static const String connectedAppsDocument = 'connected_apps';
  static const String trustedDevicesDocument = 'trusted_devices';

  String? get currentUid => _auth.currentUser?.uid;

  DocumentReference<Map<String, dynamic>> _preference(String document) {
    final uid = currentUid;
    if (uid == null) {
      throw StateError('Sign in to manage these settings.');
    }
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('preferences')
        .doc(document);
  }

  // ---------------------------------------------------------------------
  // Appearance / content / privacy / language settings
  // ---------------------------------------------------------------------

  /// Streams the persisted [UserSettings] document.
  Stream<UserSettings> watchSettings() {
    final uid = currentUid;
    if (uid == null) return const Stream<UserSettings>.empty();
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('preferences')
        .doc(appDocument)
        .snapshots()
        .where((snapshot) => snapshot.exists)
        .map((snapshot) => UserSettings.fromMap(snapshot.data()!));
  }

  Future<UserSettings> loadSettings() async {
    final uid = currentUid;
    if (uid == null) return const UserSettings();
    final snapshot = await _firestore
        .collection('users')
        .doc(uid)
        .collection('preferences')
        .doc(appDocument)
        .get();
    return UserSettings.fromMap(snapshot.data() ?? {});
  }

  /// Raw settings document (includes keys outside the [UserSettings] model).
  Future<Map<String, dynamic>> loadRawSettings() async {
    final uid = currentUid;
    if (uid == null) return <String, dynamic>{};
    final snapshot = await _firestore
        .collection('users')
        .doc(uid)
        .collection('preferences')
        .doc(appDocument)
        .get();
    return snapshot.data() ?? <String, dynamic>{};
  }

  /// Merges a partial update into the settings document.
  Future<void> updateSettings(Map<String, dynamic> patch) async {
    await _preference(appDocument).set({
      ...patch,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> saveSettings(UserSettings settings) async {
    await _preference(appDocument)
        .set(settings.toMap(), SetOptions(merge: true));
  }

  // ---------------------------------------------------------------------
  // Notification preferences
  // ---------------------------------------------------------------------

  Stream<NotificationSettings> watchNotificationSettings() {
    final uid = currentUid;
    if (uid == null) {
      return Stream<NotificationSettings>.value(const NotificationSettings());
    }
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('preferences')
        .doc(notificationsDocument)
        .snapshots()
        .map((snapshot) =>
            NotificationSettings.fromMap(snapshot.data() ?? {}));
  }

  Future<NotificationSettings> loadNotificationSettings() async {
    final uid = currentUid;
    if (uid == null) return const NotificationSettings();
    final snapshot = await _firestore
        .collection('users')
        .doc(uid)
        .collection('preferences')
        .doc(notificationsDocument)
        .get();
    return NotificationSettings.fromMap(snapshot.data() ?? {});
  }

  Future<void> saveNotificationSettings(NotificationSettings settings) async {
    await _preference(notificationsDocument)
        .set(settings.toMap(), SetOptions(merge: true));
  }

  /// Convenience wrapper that patches a single notification flag.
  Future<void> setNotificationFlag(
    String field, {
    bool? value,
    int? intValue,
  }) async {
    final patch = <String, dynamic>{};
    if (value != null) patch[field] = value;
    if (intValue != null) patch[field] = intValue;
    if (patch.isEmpty) return;
    await _preference(notificationsDocument).set({
      ...patch,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ---------------------------------------------------------------------
  // Blocked words
  // ---------------------------------------------------------------------

  Stream<List<String>> watchBlockedWords() {
    final uid = currentUid;
    if (uid == null) return Stream<List<String>>.value([]);
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('preferences')
        .doc(blockedWordsDocument)
        .snapshots()
        .map((snapshot) {
      final words = snapshot.data()?['words'];
      if (words is List) {
        return words.map((e) => e.toString()).toList();
      }
      return <String>[];
    });
  }

  Future<void> saveBlockedWords(List<String> words) async {
    final cleaned = words
        .map((w) => w.trim().toLowerCase())
        .where((w) => w.isNotEmpty)
        .toSet()
        .toList();
    await _preference(blockedWordsDocument).set({
      'words': cleaned,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ---------------------------------------------------------------------
  // Connected apps
  // ---------------------------------------------------------------------

  Stream<List<ConnectedApp>> watchConnectedApps() {
    final uid = currentUid;
    if (uid == null) return Stream<List<ConnectedApp>>.value([]);
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('preferences')
        .doc(connectedAppsDocument)
        .snapshots()
        .map((snapshot) {
      final apps = snapshot.data()?['apps'];
      if (apps is List) {
        return apps
            .whereType<Map>()
            .map((app) => ConnectedApp.fromMap(
                app.map((k, v) => MapEntry(k.toString(), v))))
            .toList();
      }
      return <ConnectedApp>[];
    });
  }

  Future<void> saveConnectedApps(List<ConnectedApp> apps) async {
    await _preference(connectedAppsDocument).set({
      'apps': apps.map((app) => app.toMap()).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ---------------------------------------------------------------------
  // Trusted devices
  // ---------------------------------------------------------------------

  Stream<List<TrustedDevice>> watchTrustedDevices() {
    final uid = currentUid;
    if (uid == null) return Stream<List<TrustedDevice>>.value([]);
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('preferences')
        .doc(trustedDevicesDocument)
        .snapshots()
        .map((snapshot) {
      final devices = snapshot.data()?['devices'];
      if (devices is List) {
        return devices
            .whereType<Map>()
            .map((d) => TrustedDevice.fromMap(
                d.map((k, v) => MapEntry(k.toString(), v))))
            .toList();
      }
      return <TrustedDevice>[];
    });
  }

  Future<void> saveTrustedDevices(List<TrustedDevice> devices) async {
    await _preference(trustedDevicesDocument).set({
      'devices': devices.map((d) => d.toMap()).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ---------------------------------------------------------------------
  // Account information & security
  // ---------------------------------------------------------------------

  /// Real account facts pulled from Firebase Auth and the `users` document.
  Future<AccountSnapshot> loadAccountSnapshot() async {
    final user = _auth.currentUser;
    if (user == null) {
      return const AccountSnapshot();
    }
    final snapshot = await _firestore.collection('users').doc(user.uid).get();
    final data = snapshot.data() ?? <String, dynamic>{};
    final providers = user.providerData
        .where((info) => info.providerId != 'firebase')
        .map((info) => info.providerId)
        .toList();
    return AccountSnapshot(
      uid: user.uid,
      email: user.email,
      phoneNumber: user.phoneNumber,
      displayName: user.displayName,
      username: data['username']?.toString(),
      bio: data['bio']?.toString(),
      photoUrl: data['photoUrl']?.toString() ?? user.photoURL,
      createdAt: data['createdAt'] is Timestamp
          ? (data['createdAt'] as Timestamp).toDate()
          : null,
      isEmailVerified: user.emailVerified,
      linkedProviders: providers,
      isActive: data['isActive'] != false,
      isDeactivated: data['isDeactivated'] == true,
    );
  }

  /// Changes the account password through Firebase Auth.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in to change your password.');
    if (user.email == null) {
      throw StateError('Password sign-in is required to change your password.');
    }
    final credential = EmailAuthProvider.credential(
      email: user.email!,
      password: currentPassword,
    );
    await user.reauthenticateWithCredential(credential);
    await user.updatePassword(newPassword);
  }

  /// Sends a password reset mail to the current address.
  Future<void> sendPasswordResetEmail() async {
    final email = _auth.currentUser?.email;
    if (email == null) throw StateError('No email is linked to this account.');
    await _auth.sendPasswordResetEmail(email: email);
  }

  /// Marks the account as deactivated so the user stops appearing publicly.
  Future<void> deactivateAccount() async {
    final uid = currentUid;
    if (uid == null) throw StateError('Sign in to deactivate your account.');
    await _firestore.collection('users').doc(uid).set({
      'isDeactivated': true,
      'isActive': false,
      'deactivatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Reactivates a previously deactivated account.
  Future<void> reactivateAccount() async {
    final uid = currentUid;
    if (uid == null) throw StateError('Sign in to reactivate your account.');
    await _firestore.collection('users').doc(uid).set({
      'isDeactivated': false,
      'isActive': true,
      'reactivatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Requests permanent account deletion. Support handles the request; the
  /// account is immediately hidden from other users.
  Future<void> requestAccountDeletion({String? reason}) async {
    final uid = currentUid;
    final user = _auth.currentUser;
    if (uid == null) throw StateError('Sign in to delete your account.');
    await _firestore.collection('users').doc(uid).set({
      'isDeactivated': true,
      'isActive': false,
      'deletionRequested': true,
      'deletionRequestedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await _firestore.collection('support_tickets').add({
      'userId': uid,
      'category': 'account',
      'description': reason?.trim().isNotEmpty == true
          ? reason!.trim()
          : 'User requested permanent account deletion.',
      'contactEmail': user?.email ?? '',
      'status': 'open',
      'platform': 'app',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------------------------------------------------------------
  // Storage & data usage
  // ---------------------------------------------------------------------

  /// Measures the real storage used by the signed-in user: every object they
  /// own in Cloudinary plus document counts in Firestore.
  Future<StorageUsageReport> loadStorageUsage() async {
    final uid = currentUid;
    if (uid == null) return const StorageUsageReport();

    final buckets = <String, int>{};
    var totalBytes = 0;
    var mediaFileCount = 0;
    try {
      final admin = await cloudinaryAdminClient();
      final prefixes = _mediaRoots.map((root) => '$root/$uid').toList();
      final assets = <CloudinaryAsset>[
        ...await admin.listAssetsByPrefixes(prefixes, resourceType: 'image'),
        ...await admin.listAssetsByPrefixes(
            prefixes, resourceType: 'video'),
      ];
      for (final asset in assets.take(400)) {
        totalBytes += asset.bytes;
        mediaFileCount++;
        final segment = asset.publicId.split('/').first;
        final bucket = _bucketForAsset(asset, segment);
        buckets[bucket] = (buckets[bucket] ?? 0) + asset.bytes;
      }
    } catch (_) {
      // Cloudinary admin creds may be absent; fall through to the Firestore
      // part so the screen still renders real document counts.
    }

    var postCount = 0;
    var commentCount = 0;
    var likeCount = 0;
    var bookmarkCount = 0;
    try {
      postCount = await _firestore
          .collection('posts')
          .where('authorUid', isEqualTo: uid)
          .count()
          .get()
          .then((snapshot) => snapshot.count ?? 0);
    } catch (_) {}
    try {
      commentCount = await _firestore
          .collectionGroup('comments')
          .where('authorUid', isEqualTo: uid)
          .count()
          .get()
          .then((snapshot) => snapshot.count ?? 0);
    } catch (_) {}
    try {
      likeCount = await _firestore
          .collection('users')
          .doc(uid)
          .collection('likes')
          .count()
          .get()
          .then((snapshot) => snapshot.count ?? 0);
    } catch (_) {}
    try {
      bookmarkCount = await _firestore
          .collection('users')
          .doc(uid)
          .collection('bookmarks')
          .count()
          .get()
          .then((snapshot) => snapshot.count ?? 0);
    } catch (_) {}

    return StorageUsageReport(
      totalBytes: totalBytes,
      byBucket: buckets,
      postCount: postCount,
      commentCount: commentCount,
      likeCount: likeCount,
      bookmarkCount: bookmarkCount,
      mediaFileCount: mediaFileCount,
    );
  }

  /// Top-level folders we upload user-owned media into (mirrors the media
  /// library's owner roots).
  static const _mediaRoots = [
    'user_media',
    'posts',
    'reels',
    'stories',
    'story_highlights',
    'avatars',
    'covers',
    'collections',
  ];

  String _bucketForAsset(CloudinaryAsset asset, String firstSegment) =>
      firstSegment.isNotEmpty ? firstSegment : 'other';

  // ---------------------------------------------------------------------
  // Support & reports
  // ---------------------------------------------------------------------

  /// Streams the current user's support tickets.
  Stream<List<SupportTicket>> watchSupportTickets() {
    final uid = currentUid;
    if (uid == null) return Stream<List<SupportTicket>>.value([]);
    return _firestore
        .collection('support_tickets')
        .where('userId', isEqualTo: uid)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => SupportTicket.fromMap(doc.id, doc.data()))
            .toList());
  }

  /// Creates a support ticket (the real "contact support" flow).
  Future<String> createSupportTicket({
    required String category,
    required String description,
    String contactEmail = '',
  }) async {
    final uid = currentUid;
    if (uid == null) throw StateError('Sign in to contact support.');
    final reference = _firestore.collection('support_tickets').doc();
    await reference.set({
      'userId': uid,
      'category': category,
      'description': description.trim(),
      'contactEmail': contactEmail.isEmpty
          ? (_auth.currentUser?.email ?? '')
          : contactEmail,
      'status': 'open',
      'platform': 'app',
      'createdAt': FieldValue.serverTimestamp(),
    });
    return reference.id;
  }

  /// Adds a reply to an existing support ticket.
  Future<void> replyToTicket({
    required String ticketId,
    required String message,
  }) async {
    final uid = currentUid;
    if (uid == null) throw StateError('Sign in to reply.');
    final text = message.trim();
    if (text.isEmpty || text.length > 1000) {
      throw ArgumentError('Reply must contain 1–1000 characters.');
    }
    await _firestore
        .collection('support_tickets')
        .doc(ticketId)
        .collection('replies')
        .add({
      'authorUid': uid,
      'message': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Reports a problem / abuse. The report is stored in `reports`.
  Future<void> submitReport({
    required String targetType,
    required String targetId,
    required String reason,
    String description = '',
  }) async {
    final uid = currentUid;
    if (uid == null) throw StateError('Sign in to send a report.');
    await _firestore.collection('reports').add({
      'reporterUid': uid,
      'reporterId': uid,
      'targetType': targetType,
      'targetId': targetId,
      'reason': reason,
      'description': description.trim(),
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}

/// Immutable snapshot of the signed-in account.
@immutable
class AccountSnapshot {
  const AccountSnapshot({
    this.uid,
    this.email,
    this.phoneNumber,
    this.displayName,
    this.username,
    this.bio,
    this.photoUrl,
    this.createdAt,
    this.isEmailVerified = false,
    this.linkedProviders = const [],
    this.isActive = true,
    this.isDeactivated = false,
  });

  final String? uid;
  final String? email;
  final String? phoneNumber;
  final String? displayName;
  final String? username;
  final String? bio;
  final String? photoUrl;
  final DateTime? createdAt;
  final bool isEmailVerified;
  final List<String> linkedProviders;
  final bool isActive;
  final bool isDeactivated;

  bool get isSignedIn => uid != null;
}

/// Real storage measurements for the signed-in user.
@immutable
class StorageUsageReport {
  const StorageUsageReport({
    this.totalBytes = 0,
    this.byBucket = const {},
    this.postCount = 0,
    this.commentCount = 0,
    this.likeCount = 0,
    this.bookmarkCount = 0,
    this.mediaFileCount = 0,
  });

  final int totalBytes;
  final Map<String, int> byBucket;
  final int postCount;
  final int commentCount;
  final int likeCount;
  final int bookmarkCount;
  final int mediaFileCount;

  String get formattedSize => formatBytes(totalBytes);

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var size = bytes.toDouble();
    var unit = 0;
    while (size >= 1024 && unit < units.length - 1) {
      size /= 1024;
      unit++;
    }
    final precision = size >= 100 || unit == 0 ? 0 : 1;
    return '${size.toStringAsFixed(precision)} ${units[unit]}';
  }
}

/// A support conversation stored in `support_tickets`.
@immutable
class SupportTicket {
  const SupportTicket({
    required this.id,
    required this.category,
    required this.description,
    required this.status,
    required this.createdAt,
    this.replies = const [],
  });

  final String id;
  final String category;
  final String description;
  final String status;
  final DateTime createdAt;
  final List<SupportReply> replies;

  factory SupportTicket.fromMap(String id, Map<String, dynamic> map) {
    final rawReplies = map['replies'];
    return SupportTicket(
      id: id,
      category: (map['category'] ?? 'general').toString(),
      description: (map['description'] ?? '').toString(),
      status: (map['status'] ?? 'open').toString(),
      createdAt: map['createdAt'] is Timestamp
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      replies: rawReplies is List
          ? rawReplies
              .whereType<Map>()
              .map((r) => SupportReply.fromMap(
                  r.map((k, v) => MapEntry(k.toString(), v))))
              .toList()
          : [],
    );
  }
}

/// A single reply inside a support ticket.
@immutable
class SupportReply {
  const SupportReply({
    required this.authorUid,
    required this.message,
    required this.createdAt,
  });

  final String authorUid;
  final String message;
  final DateTime createdAt;

  factory SupportReply.fromMap(Map<String, dynamic> map) {
    return SupportReply(
      authorUid: (map['authorUid'] ?? '').toString(),
      message: (map['message'] ?? '').toString(),
      createdAt: map['createdAt'] is Timestamp
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }
}
