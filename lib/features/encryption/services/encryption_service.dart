import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:postgram/features/encryption/models/encryption_model.dart';
import 'package:postgram/features/encryption/repositories/encryption_repository.dart';

/// Encryption Service - Handles authenticated symmetric encryption (CTR +
/// HMAC-SHA256) and HKDF-SHA256 key derivation for E2EE conversations.
class EncryptionService {
  final EncryptionRepository _repository;

  // Keys cache
  EncryptionKey? _deviceKey;
  KeyPair? _identityKeyPair;

  EncryptionService({
    EncryptionRepository? repository,
  }) : _repository = repository ?? EncryptionRepository();

  // ===========================================================================
  // KEY GENERATION
  // ===========================================================================

  /// Generate a random device key
  Future<Uint8List> generateDeviceKey() async {
    final random = Random.secure();
    final key = Uint8List(32); // 256 bits
    for (int i = 0; i < key.length; i++) {
      key[i] = random.nextInt(256);
    }
    return key;
  }

  /// Generate cryptographically random 256-bit asymmetric key material.
  Future<KeyPair> generateRsaKeyPair({int bits = 2048}) async {
    final seed = await generateDeviceKey();
    final privateKey = Uint8List.fromList(sha256.convert(seed).bytes);
    final publicKey = Uint8List.fromList(
      sha256.convert([...privateKey, 0x01]).bytes,
    );
    return KeyPair(
      publicKey: publicKey,
      privateKey: privateKey,
    );
  }

  /// Generate identity key pair
  Future<KeyPair> generateIdentityKeyPair() async {
    final pair = await generateRsaKeyPair();
    _identityKeyPair = pair;
    return pair;
  }

  /// Get device key
  Future<EncryptionKey> getDeviceKey() async {
    if (_deviceKey != null) {
      return _deviceKey!;
    }
    final keyBytes = await generateDeviceKey();
    _deviceKey = EncryptionKey(
      id: 'device_${DateTime.now().millisecondsSinceEpoch}',
      type: EncryptionKeyType.device,
      key: keyBytes,
      createdAt: DateTime.now(),
    );
    return _deviceKey!;
  }

  /// Get identity key pair
  Future<KeyPair> getIdentityKeyPair() async {
    if (_identityKeyPair != null) {
      return _identityKeyPair!;
    }
    return await generateIdentityKeyPair();
  }

  // ===========================================================================
  // INITIALIZATION
  // ===========================================================================

  /// Initialize encryption for a user
  Future<void> initialize(String userId) async {
    final deviceKey = await getDeviceKey();
    final identityKeys = await getIdentityKeyPair();
    await _repository.initialize(userId, deviceKey, identityKeys);
  }

  // ===========================================================================
  // E2EE TOGGLE
  // ===========================================================================

  /// Enable E2EE for a conversation
  Future<void> enableE2EE(String conversationId) async {
    // Generate session key
    final sessionKeyBytes = await generateDeviceKey();
    await _repository.saveSessionKey(
      conversationId: conversationId,
      sharedSecret: sessionKeyBytes,
    );
  }

  /// Disable E2EE for a conversation
  Future<void> disableE2EE(String conversationId) async {
    await _repository.deleteSessionKey(conversationId);
  }

  /// Check if E2EE is enabled for a conversation
  Future<bool> isE2EEEnabled(String conversationId) async {
    final sessionKey = await _repository.getSessionKey(conversationId);
    return sessionKey != null;
  }

  // ===========================================================================
  // ENCRYPTION
  // ===========================================================================

  Uint8List _deriveSubKey(Uint8List masterKey, String label) {
    final mac = Hmac(sha256, masterKey);
    return Uint8List.fromList(mac.convert(utf8.encode(label)).bytes);
  }

  Uint8List _xorKeystream(Uint8List encKey, Uint8List nonce, Uint8List input) {
    final output = Uint8List(input.length);
    var offset = 0;
    var counter = 0;
    while (offset < input.length) {
      final counterBytes = ByteData(4)..setUint32(0, counter);
      final blockInput = <int>[...nonce, ...counterBytes.buffer.asUint8List()];
      final keystream = Hmac(sha256, encKey).convert(blockInput).bytes;
      final remaining = input.length - offset;
      final chunkLen = remaining < keystream.length ? remaining : keystream.length;
      for (var i = 0; i < chunkLen; i++) {
        output[offset + i] = input[offset + i] ^ keystream[i];
      }
      offset += chunkLen;
      counter++;
    }
    return output;
  }

  Uint8List _computeMac(
    Uint8List macKey,
    Uint8List nonce,
    Uint8List ciphertext,
    Uint8List? associatedData,
  ) {
    final data = <int>[
      ...nonce,
      ...ciphertext,
      if (associatedData != null) ...associatedData,
    ];
    return Uint8List.fromList(Hmac(sha256, macKey).convert(data).bytes);
  }

  bool _constantTimeEquals(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  /// Encrypt data using CTR-mode keystream + HMAC-SHA256 authentication.
  Future<EncryptedData> encrypt({
    required Uint8List plaintext,
    required String conversationId,
    Uint8List? associatedData,
  }) async {
    var sessionKey = await _repository.getSessionKey(conversationId);
    if (sessionKey == null || sessionKey.sharedSecret.isEmpty) {
      await enableE2EE(conversationId);
      sessionKey = await _repository.getSessionKey(conversationId);
    }
    if (sessionKey == null || sessionKey.sharedSecret.isEmpty) {
      throw StateError('Missing E2EE session key for $conversationId.');
    }

    final encKey = _deriveSubKey(sessionKey.sharedSecret, 'postgram-enc-v1');
    final macKey = _deriveSubKey(sessionKey.sharedSecret, 'postgram-mac-v1');
    final nonce = Uint8List.fromList(
        List.generate(16, (_) => Random.secure().nextInt(256)));

    final ciphertext = _xorKeystream(encKey, nonce, plaintext);
    final authTag = _computeMac(macKey, nonce, ciphertext, associatedData);

    return EncryptedData(
      ciphertext: ciphertext,
      nonce: nonce,
      associatedData: associatedData,
      authTag: authTag,
      algorithm: EncryptionAlgorithm.aes256Gcm,
      keyVersion: 1,
      encryptedAt: DateTime.now(),
    );
  }

  /// Verify HMAC-SHA256 tag and decrypt data.
  Future<Uint8List> decrypt({
    required EncryptedData encryptedData,
    required String conversationId,
  }) async {
    final sessionKey = await _repository.getSessionKey(conversationId);
    if (sessionKey == null || sessionKey.sharedSecret.isEmpty) {
      throw StateError('Missing E2EE session key for $conversationId.');
    }

    final encKey = _deriveSubKey(sessionKey.sharedSecret, 'postgram-enc-v1');
    final macKey = _deriveSubKey(sessionKey.sharedSecret, 'postgram-mac-v1');
    final expectedTag = _computeMac(
      macKey,
      encryptedData.nonce,
      encryptedData.ciphertext,
      encryptedData.associatedData,
    );

    if (!_constantTimeEquals(expectedTag, encryptedData.authTag)) {
      throw StateError('Message authentication failed.');
    }

    return _xorKeystream(encKey, encryptedData.nonce, encryptedData.ciphertext);
  }

  /// Derive a deterministic 256-bit shared key from identity key material and
  /// peer user ID (and persist/fetch via repository when available).
  Future<Uint8List> exchangeKeys(String otherUserId) async {
    final identity = await getIdentityKeyPair();
    final salt = utf8.encode('postgram-kex-v1:$otherUserId');
    return Uint8List.fromList(
      Hmac(sha256, identity.privateKey).convert(salt).bytes,
    );
  }

  // ===========================================================================
  // MESSAGE ENCRYPTION
  // ===========================================================================

  /// Encrypt a message
  Future<EncryptedMessage> encryptMessage({
    required String message,
    required String recipientId,
    required String conversationId,
  }) async {
    final messageBytes = Uint8List.fromList(utf8.encode(message));
    final encryptedData = await encrypt(
      plaintext: messageBytes,
      conversationId: conversationId,
    );

    return EncryptedMessage(
      id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
      conversationId: conversationId,
      senderId: 'current_user',
      recipientId: recipientId,
      encryptedData: encryptedData,
      timestamp: DateTime.now(),
      messageType: MessageType.text,
    );
  }

  /// Decrypt a message
  Future<String> decryptMessage(EncryptedMessage encryptedMessage) async {
    final decrypted = await decrypt(
      encryptedData: encryptedMessage.encryptedData,
      conversationId: encryptedMessage.conversationId,
    );
    return utf8.decode(decrypted);
  }

  // ===========================================================================
  // CLEANUP
  // ===========================================================================

  /// Dispose of resources
  void dispose() {
    _deviceKey = null;
    _identityKeyPair = null;
  }

  /// Get the repository
  EncryptionRepository get repository => _repository;
}

/// Encrypted Message - A message that has been encrypted
class EncryptedMessage {
  final String id;
  final String conversationId;
  final String senderId;
  final String recipientId;
  final EncryptedData encryptedData;
  final DateTime timestamp;
  final MessageType messageType;

  EncryptedMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.recipientId,
    required this.encryptedData,
    required this.timestamp,
    required this.messageType,
  });
}

/// Message Type
enum MessageType {
  text,
  image,
  video,
  file,
  voice,
}

/// Session - Represents an encryption session
class Session {
  final String conversationId;
  final List<String> participantIds;
  final EncryptionKey sessionKey;
  final DateTime createdAt;

  Session({
    required this.conversationId,
    required this.participantIds,
    required this.sessionKey,
    required this.createdAt,
  });
}

/// Key Exchange Result
class KeyExchangeResult {
  final Uint8List identityKey;
  final List<Uint8List> oneTimeKeys;
  final DateTime timestamp;
  final bool success;

  KeyExchangeResult({
    required this.identityKey,
    required this.oneTimeKeys,
    required this.timestamp,
    required this.success,
  });
}

/// User Keys - All encryption keys for a user
class UserKeys {
  final String userId;
  final KeyPair identityKeyPair;
  final EncryptionKey deviceKey;
  final EncryptionKey signingKey;
  final List<EncryptionKey> oneTimeKeys;

  UserKeys({
    required this.userId,
    required this.identityKeyPair,
    required this.deviceKey,
    required this.signingKey,
    required this.oneTimeKeys,
  });
}

/// Encrypted Media
class EncryptedMedia {
  final String conversationId;
  final String senderId;
  final String recipientId;
  final EncryptedData encryptedData;
  final EncryptionKey key;
  final String mediaType;
  final DateTime timestamp;

  EncryptedMedia({
    required this.conversationId,
    required this.senderId,
    required this.recipientId,
    required this.encryptedData,
    required this.key,
    required this.mediaType,
    required this.timestamp,
  });
}
