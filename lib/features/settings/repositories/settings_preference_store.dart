import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Stores account-level settings under the signed-in user's private preference
/// documents. The setting screens can remain usable while loading, but writes
/// require authentication and surface failures to the caller.
class SettingsPreferenceStore {
  SettingsPreferenceStore._();

  static DocumentReference<Map<String, dynamic>> _document(String id) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('Sign in to manage these settings.');
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('preferences')
        .doc(id);
  }

  static Future<Map<String, dynamic>> read(String id) async {
    final snapshot = await _document(id).get();
    return snapshot.data() ?? <String, dynamic>{};
  }

  static Future<void> write(
    String id,
    Map<String, dynamic> values,
  ) async {
    await _document(id).set({
      ...values,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
