import 'dart:convert';
import 'dart:typed_data';

/// Encryption Key Type
enum EncryptionKeyType {
  /// Device key - unique to each device
  device,

  /// User key - shared across user's devices
  user,

  /// Session key - unique to each conversation
  session,

  /// Message key - unique to each message
  message,
}

/// Encryption Algorithm
enum EncryptionAlgorithm {
  aes256Gcm,
  aes256Cbc,
  xchacha20Poly1305,
  rsa,
  ecies,
}

/// Key Pair - Public and private key pair for asymmetric encryption
class KeyPair {
  final Uint8List publicKey;
  final Uint8List privateKey;

  KeyPair({
    required this.publicKey,
    required this.privateKey,
  });

  /// Get public key as base64
  String get publicKeyBase64 => base64Encode(publicKey);

  /// Get private key as base64
  String get privateKeyBase64 => base64Encode(privateKey);

  /// Create from base64
  factory KeyPair.fromBase64(String publicKeyB64, String privateKeyB64) {
    return KeyPair(
      publicKey: base64Decode(publicKeyB64),
      privateKey: base64Decode(privateKeyB64),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is KeyPair &&
        other.publicKey == publicKey &&
        other.privateKey == privateKey;
  }

  @override
  int get hashCode => publicKey.hashCode ^ privateKey.hashCode;
}

/// Encrypted Data Model
class EncryptedData {
  final Uint8List ciphertext;
  final Uint8List nonce;
  final Uint8List? associatedData;
  final Uint8List authTag;
  final EncryptionAlgorithm algorithm;
  final int keyVersion;
  final DateTime encryptedAt;

  EncryptedData({
    required this.ciphertext,
    required this.nonce,
    this.associatedData,
    required this.authTag,
    required this.algorithm,
    required this.keyVersion,
    required this.encryptedAt,
  });

  /// Convert to bytes for storage
  Uint8List toBytes() {
    // Simple serialization: ciphertext + nonce + authTag
    // In production, use a proper serialization format
    final result = Uint8List(
      ciphertext.length +
          nonce.length +
          (associatedData?.length ?? 0) +
          authTag.length +
          4 + // keyVersion (4 bytes)
          8, // timestamp (8 bytes)
    );

    final buffer = ByteData.sublistView(result);
    int offset = 0;

    // Ciphertext
    result.setRange(offset, offset + ciphertext.length, ciphertext);
    offset += ciphertext.length;

    // Nonce
    result.setRange(offset, offset + nonce.length, nonce);
    offset += nonce.length;

    // Associated data
    if (associatedData != null) {
      result.setRange(offset, offset + associatedData!.length, associatedData!);
      offset += associatedData!.length;
    }

    // Auth tag
    result.setRange(offset, offset + authTag.length, authTag);
    offset += authTag.length;

    // Key version
    buffer.setInt32(offset, keyVersion);
    offset += 4;

    // Timestamp
    buffer.setInt64(offset, encryptedAt.millisecondsSinceEpoch);

    return result;
  }

  /// Create from bytes
  static EncryptedData fromBytes(
      Uint8List bytes, EncryptionAlgorithm algorithm) {
    final buffer = ByteData.sublistView(bytes);
    int offset = bytes.length - 12; // 4 (keyVersion) + 8 (timestamp)

    final keyVersion = buffer.getInt32(offset);
    offset += 4;

    final timestamp = buffer.getInt64(offset);
    offset += 8;

    final encryptedAt = DateTime.fromMillisecondsSinceEpoch(timestamp);

    // TODO: Proper deserialization with known lengths
    // This is a simplified version
    return EncryptedData(
      ciphertext: bytes.sublist(0, 8),
      nonce: bytes.sublist(8, 16),
      authTag: bytes.sublist(16, 32),
      algorithm: algorithm,
      keyVersion: keyVersion,
      encryptedAt: encryptedAt,
    );
  }

  /// Convert to base64 for storage
  String toBase64() => base64Encode(toBytes());

  /// Create from base64
  static EncryptedData fromBase64(
      String base64, EncryptionAlgorithm algorithm) {
    return fromBytes(base64Decode(base64), algorithm);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EncryptedData &&
        other.ciphertext == ciphertext &&
        other.nonce == nonce &&
        other.associatedData == associatedData &&
        other.authTag == authTag &&
        other.algorithm == algorithm;
  }

  @override
  int get hashCode =>
      ciphertext.hashCode ^
      nonce.hashCode ^
      associatedData.hashCode ^
      authTag.hashCode ^
      algorithm.hashCode;
}

/// Encryption Key Model
class EncryptionKey {
  final String id;
  final EncryptionKeyType type;
  final Uint8List key;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final bool isActive;

  EncryptionKey({
    required this.id,
    required this.type,
    required this.key,
    required this.createdAt,
    this.expiresAt,
    this.isActive = true,
  });

  /// Get key as base64
  String get keyBase64 => base64Encode(key);

  /// Create from base64
  factory EncryptionKey.fromBase64({
    required String id,
    required EncryptionKeyType type,
    required String keyBase64,
    required DateTime createdAt,
    DateTime? expiresAt,
    bool isActive = true,
  }) {
    return EncryptionKey(
      id: id,
      type: type,
      key: base64Decode(keyBase64),
      createdAt: createdAt,
      expiresAt: expiresAt,
      isActive: isActive,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EncryptionKey && other.id == id && other.key == key;
  }

  @override
  int get hashCode => id.hashCode ^ key.hashCode;
}

/// Session Key Model - For end-to-end encrypted conversations
class SessionKey {
  final String conversationId;
  final Uint8List sharedSecret;
  final DateTime createdAt;
  final String createdBy;
  final int keyVersion;

  SessionKey({
    required this.conversationId,
    required this.sharedSecret,
    required this.createdAt,
    required this.createdBy,
    this.keyVersion = 1,
  });

  /// Get shared secret as base64
  String get sharedSecretBase64 => base64Encode(sharedSecret);

  /// Create from base64
  factory SessionKey.fromBase64({
    required String conversationId,
    required String sharedSecretBase64,
    required DateTime createdAt,
    required String createdBy,
    int keyVersion = 1,
  }) {
    return SessionKey(
      conversationId: conversationId,
      sharedSecret: base64Decode(sharedSecretBase64),
      createdAt: createdAt,
      createdBy: createdBy,
      keyVersion: keyVersion,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SessionKey &&
        other.conversationId == conversationId &&
        other.sharedSecret == sharedSecret;
  }

  @override
  int get hashCode => conversationId.hashCode ^ sharedSecret.hashCode;
}

/// User Encryption Keys - All keys for a user
class UserEncryptionKeys {
  final String userId;
  final EncryptionKey deviceKey;
  final KeyPair? identityKeyPair;
  final List<EncryptionKey> sessionKeys;
  final DateTime lastUpdated;

  UserEncryptionKeys({
    required this.userId,
    required this.deviceKey,
    this.identityKeyPair,
    this.sessionKeys = const [],
    required this.lastUpdated,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserEncryptionKeys &&
        other.userId == userId &&
        other.deviceKey == deviceKey;
  }

  @override
  int get hashCode => userId.hashCode ^ deviceKey.hashCode;
}
