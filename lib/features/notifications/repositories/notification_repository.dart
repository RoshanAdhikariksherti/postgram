import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/shared/models/notification_model.dart';

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepository(FirebaseFirestore.instance);
});

/// Firestore-backed notifications (`notifications` collection, keyed by
/// `targetUid`). Event creation is invoked from social actions (follow,
/// like, comment, repost) at the repository layer; push delivery via FCM
/// remains a separate concern handled by [NotificationService].
class NotificationRepository {
  final FirebaseFirestore _firestore;

  NotificationRepository(this._firestore);

  DocumentReference<Map<String, dynamic>> _preferenceDocument(String uid) =>
      _userDocument(uid)
          .collection('preferences')
          .doc('notification_preferences');

  Future<Map<String, dynamic>> getNotificationPreferences(String uid) async =>
      (await _preferenceDocument(uid).get()).data() ?? <String, dynamic>{};

  Future<void> saveNotificationPreferences(
    String uid,
    Map<String, dynamic> preferences,
  ) async {
    if (uid.isEmpty) {
      throw StateError('Sign in to save notification preferences.');
    }
    await _preferenceDocument(uid).set({
      ...preferences,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  DocumentReference<Map<String, dynamic>> _userDocument(String uid) {
    return _firestore.collection(AppConstants.usersCollection).doc(uid);
  }

  /// Waits briefly for profile provisioning to finish before registering FCM.
  /// A token write must never create a partial user profile.
  Future<bool> waitForUserDocument(String uid) async {
    if (uid.isEmpty) return false;

    final userDocument = _userDocument(uid);
    try {
      final snapshot = await userDocument.get();
      if (snapshot.exists) return true;

      await userDocument
          .snapshots()
          .firstWhere((snapshot) => snapshot.exists)
          .timeout(const Duration(seconds: 20));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Stores the real FCM token on the existing signed-in user's document.
  Future<void> saveFcmToken(String uid, String token) async {
    if (uid.isEmpty || token.isEmpty) return;

    await _userDocument(uid).update({'fcmToken': token});
  }

  /// Removes this installation's token only if it has not already been
  /// replaced by another token for the same user.
  Future<void> deleteFcmToken(String uid, String expectedToken) async {
    if (uid.isEmpty || expectedToken.isEmpty) return;

    final userDocument = _userDocument(uid);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(userDocument);
      if (!snapshot.exists || snapshot.data()?['fcmToken'] != expectedToken) {
        return;
      }
      transaction.update(userDocument, {
        'fcmToken': FieldValue.delete(),
      });
    });
  }

  Stream<List<NotificationModel>> streamNotifications(String uid) {
    return _firestore
        .collection(AppConstants.notificationsCollection)
        .where('targetUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .asyncMap((snap) async {
      final mutedSnapshot = await _userDocument(uid)
          .collection('muted_notification_senders')
          .get();
      final mutedActors = mutedSnapshot.docs.map((doc) => doc.id).toSet();
      final preferences = await getNotificationPreferences(uid);
      return snap.docs
          .map((doc) => NotificationModel.fromMap(doc.data(), doc.id))
          .where((notification) => !mutedActors.contains(notification.actorUid))
          .where((notification) =>
              _isEnabled(notification.type, preferences))
          .toList();
    });
  }

  /// Maps a notification type onto the preference switches saved by
  /// [NotificationPreferencesScreen].
  bool _isEnabled(
    NotificationType type,
    Map<String, dynamic> preferences,
  ) {
    final push = preferences['push'];
    if (push is! Map) return true;
    final key = switch (type) {
      NotificationType.like => 'Likes',
      NotificationType.comment => 'Comments',
      NotificationType.repost => 'Reposts',
      NotificationType.follow => 'New Followers',
      NotificationType.mention => 'Mentions',
      NotificationType.call => 'Calls',
      NotificationType.liveInvite => 'Live Streams',
      NotificationType.system => null,
    };
    if (key == null) return true;
    final value = push[key];
    if (value is bool) return value;
    return true;
  }

  /// Fire-and-forget event write. Never throws into the caller's flow.
  Future<void> createNotification(NotificationModel notification) async {
    try {
      await _firestore
          .collection(AppConstants.notificationsCollection)
          .add(notification.toMap());
    } catch (e) {
      // Notifications are non-critical side effects.
      assert(false, 'Failed to create notification: $e');
    }
  }

  Future<void> markAllRead(String uid) async {
    final docs = await _firestore
        .collection(AppConstants.notificationsCollection)
        .where('targetUid', isEqualTo: uid)
        .where('isRead', isEqualTo: false)
        .get();
    final batch = _firestore.batch();
    for (final doc in docs.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }
}
