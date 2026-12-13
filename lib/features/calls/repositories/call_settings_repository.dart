import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final callSettingsRepositoryProvider = Provider<CallSettingsRepository>((ref) {
  return CallSettingsRepository(
    FirebaseFirestore.instance,
    FirebaseAuth.instance,
  );
});

/// Persists per-account call preferences under the user's private preferences.
class CallSettingsRepository {
  CallSettingsRepository(this._firestore, this._auth);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static const defaults = <String, bool>{
    'noiseCancellation': true,
    'echoCancellation': true,
    'incomingNotifications': true,
    'allowGroupCalls': true,
    'autoAnswer': false,
  };

  static const optionDefaults = <String, String>{
    'defaultSpeaker': 'automatic',
    'speakerOutput': 'automatic',
    'cameraSelection': 'front',
    'videoQuality': 'standard',
    'backgroundEffect': 'none',
    'groupGridCamera': 'fill',
  };

  static const optionValues = <String, Set<String>>{
    'defaultSpeaker': {'automatic', 'earpiece', 'speaker'},
    'speakerOutput': {'automatic', 'earpiece', 'speaker'},
    'cameraSelection': {'front', 'back'},
    'videoQuality': {'low', 'standard', 'high'},
    'backgroundEffect': {'none', 'softBlur', 'grayscale'},
    'groupGridCamera': {'fit', 'fill'},
  };

  static const privacyDefaults = <String, String>{
    'whoCanCallMe': 'everyone',
    'callHistoryPrivacy': 'private',
  };

  static const privacyValues = <String, Set<String>>{
    'whoCanCallMe': {'everyone', 'followers', 'following', 'mutuals', 'nobody'},
    'callHistoryPrivacy': {'private', 'followers', 'everyone'},
  };

  /// Missing or unrecognized call-privacy values must not implicitly block
  /// other accounts. Only an explicit supported restriction limits callers.
  static String normalizeWhoCanCallMe(Object? value) {
    final allowed = privacyValues['whoCanCallMe']!;
    return value is String && allowed.contains(value)
        ? value
        : privacyDefaults['whoCanCallMe']!;
  }

  DocumentReference<Map<String, dynamic>>? get _settingsRef {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return null;
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('preferences')
        .doc('call_settings');
  }

  DocumentReference<Map<String, dynamic>>? _privacyRefFor(String uid) {
    if (uid.isEmpty) return null;
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('call_privacy')
        .doc('policy');
  }

  DocumentReference<Map<String, dynamic>>? get _ownPrivacyRef {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return null;
    return _privacyRefFor(uid);
  }

  Future<Map<String, bool>> load() async {
    final ref = _settingsRef;
    if (ref == null) return defaults;
    final snapshot = await ref.get();
    final values = Map<String, bool>.from(defaults);
    final data = snapshot.data();
    if (data != null) {
      for (final key in defaults.keys) {
        if (data[key] is bool) values[key] = data[key] as bool;
      }
    }
    final policyRef = _ownPrivacyRef;
    if (policyRef != null) {
      final policy = await policyRef.get();
      final groupCalls = policy.data()?['allowGroupCalls'];
      if (groupCalls is bool) {
        values['allowGroupCalls'] = groupCalls;
      } else if (data?['allowGroupCalls'] is bool) {
        values['allowGroupCalls'] = data!['allowGroupCalls'] as bool;
        await policyRef.set({
          'allowGroupCalls': values['allowGroupCalls'],
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    }
    return values;
  }

  Future<void> setBool(String key, bool value) async {
    if (!defaults.containsKey(key)) {
      throw ArgumentError.value(key, 'key', 'Unknown call setting');
    }
    final ref = _settingsRef;
    if (ref == null) throw StateError('Sign in to change call settings.');
    final update = {key: value, 'updatedAt': FieldValue.serverTimestamp()};
    if (key == 'allowGroupCalls') {
      final policyRef = _ownPrivacyRef;
      if (policyRef == null) {
        throw StateError('Sign in to change call settings.');
      }
      final batch = _firestore.batch()
        ..set(ref, update, SetOptions(merge: true))
        ..set(policyRef, {
          'allowGroupCalls': value,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      await batch.commit();
      return;
    }
    await ref.set(update, SetOptions(merge: true));
  }

  Future<Map<String, String>> loadOptions() async {
    final ref = _settingsRef;
    if (ref == null) return optionDefaults;
    final snapshot = await ref.get();
    final values = Map<String, String>.from(optionDefaults);
    final data = snapshot.data();
    if (data != null) {
      for (final key in optionDefaults.keys) {
        final value = data[key];
        if (value is String && optionValues[key]!.contains(value)) {
          values[key] = value;
        }
      }
    }
    return values;
  }

  Future<void> setOption(String key, String value) async {
    final allowedValues = optionValues[key];
    if (allowedValues == null || !allowedValues.contains(value)) {
      throw ArgumentError.value(value, key, 'Unsupported call setting value');
    }
    final ref = _settingsRef;
    if (ref == null) throw StateError('Sign in to change call settings.');
    await ref.set({
      key: value,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<Map<String, String>> loadPrivacy() async {
    final ref = _ownPrivacyRef;
    if (ref == null) return privacyDefaults;
    final snapshot = await ref.get();
    final values = Map<String, String>.from(privacyDefaults);
    final data = snapshot.data();
    if (data != null) {
      for (final key in privacyDefaults.keys) {
        final value = data[key];
        if (value is String && privacyValues[key]!.contains(value)) {
          values[key] = value;
        }
      }
    }
    return values;
  }

  Future<void> setPrivacy(String key, String value) async {
    final allowedValues = privacyValues[key];
    if (allowedValues == null || !allowedValues.contains(value)) {
      throw ArgumentError.value(value, key, 'Unsupported privacy value');
    }
    final ref = _ownPrivacyRef;
    if (ref == null) throw StateError('Sign in to change call privacy.');
    await ref.set({
      key: value,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Ensures the signed-in user has an explicit default call privacy policy
  /// (`whoCanCallMe: 'everyone'`, `allowGroupCalls: true`) without overwriting
  /// any existing preference the user has already chosen.
  Future<void> ensureDefaultCallPolicy() async {
    final ref = _ownPrivacyRef;
    if (ref == null) return;
    try {
      final snapshot = await ref.get();
      final data = snapshot.data();
      final updates = <String, dynamic>{};
      if (data == null || !data.containsKey('whoCanCallMe')) {
        updates['whoCanCallMe'] = privacyDefaults['whoCanCallMe'];
      }
      if (data == null || !data.containsKey('allowGroupCalls')) {
        updates['allowGroupCalls'] = defaults['allowGroupCalls'];
      }
      if (updates.isNotEmpty) {
        updates['updatedAt'] = FieldValue.serverTimestamp();
        await ref.set(updates, SetOptions(merge: true));
      }
    } catch (_) {
      // Non-fatal: missing policy is already normalized to 'everyone'.
    }
  }

  Future<Map<String, dynamic>> loadPublicPolicy(String uid) async {
    final ref = _privacyRefFor(uid);
    if (ref == null) return const <String, dynamic>{};
    final snapshot = await ref.get();
    return snapshot.data() ?? const <String, dynamic>{};
  }

  Future<bool> isCallerAllowed({
    required String calleeUid,
    required String callerUid,
  }) async {
    if (calleeUid.isEmpty || callerUid.isEmpty || calleeUid == callerUid) {
      return false;
    }
    try {
      if (_auth.currentUser?.uid == calleeUid &&
          (await getBlockedCallerUids()).contains(callerUid)) {
        return false;
      }

      final policy = await loadPublicPolicy(calleeUid);
      final mode = normalizeWhoCanCallMe(policy['whoCanCallMe']);
      if (mode == 'everyone') return true;
      if (mode == 'nobody') return false;

      final userRef = _firestore.collection('users').doc(calleeUid);
      final callerFollowsCallee = await userRef
          .collection('followers')
          .doc(callerUid)
          .get()
          .then((doc) => doc.exists);
      if (mode == 'followers') return callerFollowsCallee;

      final calleeFollowsCaller = await userRef
          .collection('following')
          .doc(callerUid)
          .get()
          .then((doc) => doc.exists);
      if (mode == 'following') return calleeFollowsCaller;
      if (mode == 'mutuals') return callerFollowsCallee && calleeFollowsCaller;
      return true;
    } catch (_) {
      // Transient Firestore read failures must not block incoming calls by default.
      return true;
    }
  }

  Future<List<String>> getBlockedCallerUids() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return const [];
    final blocked = await _firestore
        .collection('users')
        .doc(uid)
        .collection('blocked_callers')
        .get();
    return blocked.docs.map((doc) => doc.id).toList(growable: false);
  }

  Future<void> blockCaller(String callerUid) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('Sign in to block callers.');
    }
    if (callerUid.isEmpty || callerUid == uid) {
      throw ArgumentError('Choose another account to block.');
    }
    await _firestore
        .collection('users')
        .doc(uid)
        .collection('blocked_callers')
        .doc(callerUid)
        .set({'blockedAt': FieldValue.serverTimestamp()});
  }

  Future<void> unblockCaller(String callerUid) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('Sign in to manage blocked callers.');
    }
    await _firestore
        .collection('users')
        .doc(uid)
        .collection('blocked_callers')
        .doc(callerUid)
        .delete();
  }
}
