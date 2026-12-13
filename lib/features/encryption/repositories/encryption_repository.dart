import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/features/encryption/models/encryption_model.dart';

/// Encryption Repository - Handles all data operations for encryption
class EncryptionRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  EncryptionRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  // Collection names
  static const String _encryptionKeysCollection = 'encryption_keys';
  static const String _sessionKeysCollection = 'session_keys';
  static const String _userKeysCollection = 'user_encryption_keys';

  // Get current user ID
  String get _currentUserId => _auth.currentUser?.uid ?? '';

  // ===========================================================================
  // INITIALIZATION
  // ===========================================================================

  /// Initialize encryption for a user
  Future<void> initialize(
    String userId,
    EncryptionKey deviceKey,
    KeyPair identityKeyPair,
  ) async {
    // Override current user for this call
    final currentUserId = userId;

    // Save device key
    await _firestore
        .collection(_encryptionKeysCollection)
        .doc('${currentUserId}_device')
        .set({
      'userId': currentUserId,
      'type': deviceKey.type.name,
      'key': base64Encode(deviceKey.key),
      'createdAt': Timestamp.fromDate(deviceKey.createdAt),
    });

    // Save identity key pair
    await _firestore.collection(_userKeysCollection).doc(currentUserId).set({
      'userId': currentUserId,
      'identityPublicKey': base64Encode(identityKeyPair.publicKey),
      'identityPrivateKey': base64Encode(identityKeyPair.privateKey),
      'createdAt': Timestamp.now(),
    });
  }

  // ===========================================================================
  // USER KEY OPERATIONS
  // ===========================================================================

  /// Save device key for current user
  Future<void> saveDeviceKey(Uint8List deviceKey) async {
    try {
      final keyId = '${_currentUserId}_device';
      final key = EncryptionKey(
        id: keyId,
        type: EncryptionKeyType.device,
        key: deviceKey,
        createdAt: DateTime.now(),
      );

      await _firestore.collection(_encryptionKeysCollection).doc(keyId).set({
        'userId': _currentUserId,
        'type': key.type.name,
        'key': base64Encode(key.key),
        'createdAt': Timestamp.fromDate(key.createdAt),
      });
    } catch (e) {
      throw Exception('Failed to save device key: $e');
    }
  }

  /// Get device key for current user
  Future<EncryptionKey?> getDeviceKey() async {
    try {
      final keyId = '${_currentUserId}_device';
      final doc = await _firestore
          .collection(_encryptionKeysCollection)
          .doc(keyId)
          .get();

      if (doc.exists) {
        final data = doc.data()!;
        return EncryptionKey(
          id: doc.id,
          type: EncryptionKeyType.values.firstWhere(
            (e) => e.name == data['type'],
            orElse: () => EncryptionKeyType.device,
          ),
          key: base64Decode(data['key']),
          createdAt: (data['createdAt'] as Timestamp).toDate(),
        );
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Save identity key pair for current user
  Future<void> saveIdentityKeyPair(KeyPair keyPair) async {
    try {
      final keyId = '${_currentUserId}_identity';
      await _firestore.collection(_encryptionKeysCollection).doc(keyId).set({
        'userId': _currentUserId,
        'type': 'identity',
        'publicKey': base64Encode(keyPair.publicKey),
        'privateKey': base64Encode(keyPair.privateKey),
        'createdAt': Timestamp.now(),
      });
    } catch (e) {
      throw Exception('Failed to save identity key pair: $e');
    }
  }

  /// Get public key for a user
  Future<Uint8List?> getPublicKey(String userId) async {
    try {
      final keyId = '${userId}_identity';
      final doc = await _firestore
          .collection(_encryptionKeysCollection)
          .doc(keyId)
          .get();

      if (doc.exists) {
        return base64Decode(doc.data()!['publicKey']);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Get all user encryption keys
  Future<UserEncryptionKeys?> getUserEncryptionKeys(String userId) async {
    try {
      final query = await _firestore
          .collection(_encryptionKeysCollection)
          .where('userId', isEqualTo: userId)
          .get();

      if (query.docs.isEmpty) return null;

      EncryptionKey? deviceKey;
      KeyPair? identityKeyPair;

      for (final doc in query.docs) {
        final data = doc.data();
        final type = data['type'] as String;

        if (type == 'device') {
          deviceKey = EncryptionKey(
            id: doc.id,
            type: EncryptionKeyType.device,
            key: base64Decode(data['key']),
            createdAt: (data['createdAt'] as Timestamp).toDate(),
          );
        } else if (type == 'identity') {
          identityKeyPair = KeyPair(
            publicKey: base64Decode(data['publicKey']),
            privateKey: base64Decode(data['privateKey']),
          );
        }
      }

      if (deviceKey != null) {
        return UserEncryptionKeys(
          userId: userId,
          deviceKey: deviceKey,
          identityKeyPair: identityKeyPair,
          lastUpdated: DateTime.now(),
        );
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // ===========================================================================
  // SESSION KEY OPERATIONS
  // ===========================================================================

  /// Save session key for a conversation
  Future<void> saveSessionKey({
    required String conversationId,
    required Uint8List sharedSecret,
  }) async {
    try {
      final sessionKey = SessionKey(
        conversationId: conversationId,
        sharedSecret: sharedSecret,
        createdAt: DateTime.now(),
        createdBy: _currentUserId,
      );

      await _firestore
          .collection(_sessionKeysCollection)
          .doc(conversationId)
          .set({
        'conversationId': conversationId,
        'sharedSecret': base64Encode(sharedSecret),
        'createdAt': Timestamp.fromDate(sessionKey.createdAt),
        'createdBy': _currentUserId,
        'keyVersion': 1,
      });
    } catch (e) {
      throw Exception('Failed to save session key: $e');
    }
  }

  /// Get session key for a conversation
  Future<SessionKey?> getSessionKey(String conversationId) async {
    try {
      final doc = await _firestore
          .collection(_sessionKeysCollection)
          .doc(conversationId)
          .get();

      if (doc.exists) {
        final data = doc.data()!;
        return SessionKey(
          conversationId: conversationId,
          sharedSecret: base64Decode(data['sharedSecret']),
          createdAt: (data['createdAt'] as Timestamp).toDate(),
          createdBy: data['createdBy'] ?? '',
          keyVersion: data['keyVersion'] ?? 1,
        );
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Delete session key
  Future<void> deleteSessionKey(String conversationId) async {
    try {
      await _firestore
          .collection(_sessionKeysCollection)
          .doc(conversationId)
          .delete();
    } catch (e) {
      throw Exception('Failed to delete session key: $e');
    }
  }

  /// Rotate session key (create new version)
  Future<void> rotateSessionKey({
    required String conversationId,
    required Uint8List newSharedSecret,
  }) async {
    try {
      final oldKey = await getSessionKey(conversationId);
      final newVersion = (oldKey?.keyVersion ?? 0) + 1;

      final sessionKey = SessionKey(
        conversationId: conversationId,
        sharedSecret: newSharedSecret,
        createdAt: DateTime.now(),
        createdBy: _currentUserId,
        keyVersion: newVersion,
      );

      await _firestore
          .collection(_sessionKeysCollection)
          .doc(conversationId)
          .set({
        'conversationId': conversationId,
        'sharedSecret': base64Encode(newSharedSecret),
        'createdAt': Timestamp.fromDate(sessionKey.createdAt),
        'createdBy': _currentUserId,
        'keyVersion': newVersion,
      });
    } catch (e) {
      throw Exception('Failed to rotate session key: $e');
    }
  }

  // ===========================================================================
  // USER KEY EXCHANGE
  // ===========================================================================

  /// Exchange keys with another user
  Future<void> exchangeKeys({
    required String otherUserId,
    required String sharedSecret,
  }) async {
    try {
      final keyId = _getKeyExchangeId(otherUserId);
      await _firestore.collection('key_exchanges').doc(keyId).set({
        'user1': _currentUserId,
        'user2': otherUserId,
        'sharedSecret':
            base64Encode(Uint8List.fromList(sharedSecret.codeUnits)),
        'createdAt': Timestamp.now(),
        'initiatedBy': _currentUserId,
      });
    } catch (e) {
      throw Exception('Failed to exchange keys: $e');
    }
  }

  /// Get shared secret from key exchange
  Future<Uint8List?> getSharedSecret(String otherUserId) async {
    try {
      final keyId = _getKeyExchangeId(otherUserId);
      final doc = await _firestore.collection('key_exchanges').doc(keyId).get();

      if (doc.exists) {
        return base64Decode(doc.data()!['sharedSecret']);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Get key exchange ID
  String _getKeyExchangeId(String userId) {
    final users = [_currentUserId, userId]..sort();
    return '${users[0]}_${users[1]}';
  }

  // ===========================================================================
  // E2EE STATUS
  // ===========================================================================

  /// Update conversation E2EE status
  Future<void> updateConversationE2EEStatus({
    required String conversationId,
    required bool isEnabled,
  }) async {
    try {
      await _firestore.collection('conversations').doc(conversationId).update({
        'isE2EE': isEnabled,
        'e2eeEnabledAt': isEnabled ? Timestamp.now() : null,
        'e2eeEnabledBy': isEnabled ? _currentUserId : null,
      });
    } catch (e) {
      throw Exception('Failed to update E2EE status: $e');
    }
  }

  /// Check if conversation has E2EE enabled
  Future<bool> isConversationE2EE(String conversationId) async {
    try {
      final doc = await _firestore
          .collection('conversations')
          .doc(conversationId)
          .get();

      if (doc.exists) {
        return doc.data()!['isE2EE'] ?? false;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  /// Get all E2EE enabled conversations for current user
  Future<List<String>> getE2EEConversations() async {
    try {
      final query = await _firestore
          .collection('conversations')
          .where('participants', arrayContains: _currentUserId)
          .where('isE2EE', isEqualTo: true)
          .get();

      return query.docs.map((doc) => doc.id).toList();
    } catch (e) {
      return [];
    }
  }
}
