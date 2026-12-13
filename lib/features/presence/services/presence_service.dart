import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

/// A user counts as online only if they are flagged online AND their heartbeat
/// is recent. The heartbeat stops if the app is killed or the user logs out,
/// so a stale `isOnline: true` never shows as green for long.
const Duration presenceOnlineWindow = Duration(minutes: 3);

bool isUserOnline(Map<String, dynamic>? data, {DateTime? now}) {
  if (data == null || data['isOnline'] != true) return false;
  final lastSeen = data['lastSeen'];
  if (lastSeen is! Timestamp) return false;
  final cutoff = (now ?? DateTime.now()).subtract(presenceOnlineWindow);
  return lastSeen.toDate().isAfter(cutoff);
}

/// Writes the signed-in user's presence to `users/{uid}`.
class PresenceService {
  PresenceService(this._firestore);

  final FirebaseFirestore _firestore;
  Timer? _heartbeat;
  String? _uid;

  Future<void> setOnline(String uid) async {
    _uid = uid;
    _heartbeat?.cancel();
    _heartbeat = Timer.periodic(
      const Duration(seconds: 60),
      (_) => unawaited(_write(true)),
    );
    await _write(true);
  }

  Future<void> setOffline() async {
    _heartbeat?.cancel();
    _heartbeat = null;
    await _write(false);
    _uid = null;
  }

  Future<void> _write(bool online) async {
    final uid = _uid;
    if (uid == null) return;
    try {
      await _firestore.collection('users').doc(uid).set(
        {'isOnline': online, 'lastSeen': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
    } catch (_) {
      // Presence is best-effort and must never break the app.
    }
  }
}
