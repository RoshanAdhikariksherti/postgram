import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:postgram/shared/models/user_profile.dart';

class ContactSyncException implements Exception {
  const ContactSyncException(this.message, {this.openSettings = false});

  final String message;
  final bool openSettings;

  @override
  String toString() => message;
}

/// Matches device phone numbers locally and stores only matched Postgram UIDs.
class ContactSyncRepository {
  ContactSyncRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  String get _uid => _auth.currentUser?.uid ?? '';

  CollectionReference<Map<String, dynamic>> _matchesRef(String uid) =>
      _firestore.collection('users').doc(uid).collection('contact_matches');

  DocumentReference<Map<String, dynamic>> _syncStateRef(String uid) =>
      _firestore
          .collection('users')
          .doc(uid)
          .collection('contact_sync')
          .doc('state');

  Future<bool> isSyncEnabled() async {
    final uid = _uid;
    if (uid.isEmpty) return false;
    final snapshot = await _syncStateRef(uid).get();
    return snapshot.data()?['enabled'] == true;
  }

  Future<List<UserProfile>> syncContacts() async {
    final uid = _uid;
    if (uid.isEmpty) {
      throw const ContactSyncException('Sign in to find people from contacts.');
    }
    if (kIsWeb ||
        !{
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.macOS,
        }.contains(defaultTargetPlatform)) {
      throw const ContactSyncException(
        'Contact matching is not available on this device yet.',
      );
    }

    final permission = await FlutterContacts.permissions.request(
      PermissionType.read,
    );
    if (permission != PermissionStatus.granted &&
        permission != PermissionStatus.limited) {
      throw ContactSyncException(
        permission == PermissionStatus.permanentlyDenied ||
                permission == PermissionStatus.restricted
            ? 'Allow contacts access in your device settings to sync contacts.'
            : 'Contacts access was not allowed.',
        openSettings:
            permission == PermissionStatus.permanentlyDenied ||
            permission == PermissionStatus.restricted,
      );
    }

    // Fetch only phone numbers. Names, emails, notes, and photos are not read.
    final contacts = await FlutterContacts.getAll(
      properties: {ContactProperty.phone},
    );
    final currentProfile = await _firestore.collection('users').doc(uid).get();
    final defaultCountry = currentProfile.data()?['country']?.toString();
    final contactNumbers = contacts
        .expand((contact) => contact.phones)
        .map(
          (phone) => _internationalPhoneDigits(
            phone.normalizedNumber ?? phone.number,
            defaultCountry,
          ),
        )
        .where((number) => number.length >= 6)
        .toSet();

    final phoneLinkedProfiles = await _firestore
        .collection('users')
        .where('phoneNumber', isNotEqualTo: '')
        .get();

    final matchedProfiles =
        phoneLinkedProfiles.docs
            .where((doc) => doc.id != uid)
            .where((doc) {
              final data = doc.data();
              final phone = _internationalPhoneDigits(
                data['phoneNumber']?.toString() ?? '',
                data['country']?.toString() ?? defaultCountry,
              );
              return phone.length >= 6 && contactNumbers.contains(phone);
            })
            .map((doc) => UserProfile.fromMap(doc.data(), doc.id))
            .where((profile) => !profile.isDeactivated)
            .toList()
          ..sort(
            (a, b) => a.displayName.toLowerCase().compareTo(
              b.displayName.toLowerCase(),
            ),
          );

    await _saveMatches(
      uid,
      matchedProfiles.map((profile) => profile.uid).toSet(),
    );
    await _syncStateRef(uid).set({
      'enabled': true,
      'lastSyncedAt': FieldValue.serverTimestamp(),
      'matchedCount': matchedProfiles.length,
    });
    return matchedProfiles;
  }

  Future<List<UserProfile>> getSavedMatches() async {
    final uid = _uid;
    if (uid.isEmpty) return [];

    final snapshots = await _matchesRef(uid).get();
    final ids = snapshots.docs.map((doc) => doc.id).toList();
    if (ids.isEmpty) return [];

    final profiles = <UserProfile>[];
    for (var offset = 0; offset < ids.length; offset += 30) {
      final batch = ids.skip(offset).take(30).toList();
      final snapshot = await _firestore
          .collection('users')
          .where(FieldPath.documentId, whereIn: batch)
          .get();
      profiles.addAll(
        snapshot.docs
            .map((doc) => UserProfile.fromMap(doc.data(), doc.id))
            .where((profile) => !profile.isDeactivated),
      );
    }
    profiles.sort(
      (a, b) =>
          a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
    );
    return profiles;
  }

  Future<void> disconnect() async {
    final uid = _uid;
    if (uid.isEmpty) return;
    await _saveMatches(uid, const {});
    await _syncStateRef(uid).delete();
  }

  Future<void> _saveMatches(String uid, Set<String> desiredIds) async {
    final collection = _matchesRef(uid);
    final existing = await collection.get();
    final operations =
        <
          ({
            DocumentReference<Map<String, dynamic>> ref,
            Map<String, dynamic>? data,
          })
        >[];

    for (final doc in existing.docs) {
      if (!desiredIds.contains(doc.id)) {
        operations.add((ref: doc.reference, data: null));
      }
    }
    for (final id in desiredIds) {
      operations.add((
        ref: collection.doc(id),
        data: {'matchedAt': FieldValue.serverTimestamp()},
      ));
    }

    for (var offset = 0; offset < operations.length; offset += 400) {
      final batch = _firestore.batch();
      for (final operation in operations.skip(offset).take(400)) {
        final data = operation.data;
        if (data == null) {
          batch.delete(operation.ref);
        } else {
          batch.set(operation.ref, data);
        }
      }
      await batch.commit();
    }
  }

  String _internationalPhoneDigits(String value, String? country) {
    var digits = value.replaceAll(RegExp(r'\D'), '');
    final hasInternationalPrefix =
        value.trimLeft().startsWith('+') || value.trimLeft().startsWith('00');
    if (digits.startsWith('00')) digits = digits.substring(2);
    if (hasInternationalPrefix) return digits;

    final dialingCode = _countryDialingCodes[country?.trim().toLowerCase()];
    if (dialingCode == null || digits.isEmpty) return digits;
    if (digits.startsWith('0') && dialingCode != '1') {
      digits = digits.substring(1);
    }
    if (digits.startsWith(dialingCode)) return digits;
    return '$dialingCode$digits';
  }

  static const _countryDialingCodes = <String, String>{
    'united states': '1',
    'united kingdom': '44',
    'canada': '1',
    'australia': '61',
    'india': '91',
    'nepal': '977',
    'united arab emirates': '971',
    'germany': '49',
    'france': '33',
    'japan': '81',
    'brazil': '55',
  };
}
