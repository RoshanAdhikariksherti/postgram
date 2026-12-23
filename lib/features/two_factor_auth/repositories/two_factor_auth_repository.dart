import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:crypto/crypto.dart';
import 'package:postgram/features/sessions_management/services/session_device_identity.dart';
import 'package:postgram/features/two_factor_auth/models/two_factor_auth_model.dart';

/// Two-Factor Authentication Repository
/// Handles all data operations for 2FA functionality
class TwoFactorAuthRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  TwoFactorAuthRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  // Collection names
  static const String _twoFactorCollection = 'two_factor_auth';
  static const String _configCollection = 'two_factor_config';
  static const String _trustedDevicesCollection = 'two_factor_trusted_devices';

  // Get current user ID
  String get _currentUserId => _auth.currentUser?.uid ?? '';

  Future<Map<String, dynamic>> _callSecureFunction(
      String functionName, Map<String, dynamic> data) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in first.');
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw StateError('Could not authenticate this request.');
    }
    final projectId = Firebase.app().options.projectId;
    final uri = Uri.https(
      'us-central1-$projectId.cloudfunctions.net',
      functionName,
    );
    final response = await http.post(
      uri,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'data': data}),
    );
    final decoded = jsonDecode(response.body);
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        decoded is! Map ||
        decoded['error'] != null) {
      final error = decoded is Map ? decoded['error'] : null;
      final message = error is Map ? error['message'] : null;
      throw StateError(
          message?.toString() ?? 'Secure 2FA service is unavailable.');
    }
    final result = decoded['result'];
    return result is Map<String, dynamic>
        ? result
        : result is Map
            ? Map<String, dynamic>.from(result)
            : <String, dynamic>{};
  }

  // ===========================================================================
  // CONFIGURATION
  // ===========================================================================

  /// Get 2FA configuration
  Future<TwoFactorConfiguration> getConfiguration() async {
    try {
      final configDoc =
          await _firestore.collection(_configCollection).doc('default').get();

      if (configDoc.exists) {
        final data = configDoc.data() as Map<String, dynamic>;
        return TwoFactorConfiguration(
          id: configDoc.id,
          requireForLogin: data['requireForLogin'] ?? false,
          requireForSensitiveActions:
              data['requireForSensitiveActions'] ?? true,
          allowRememberDevice: data['allowRememberDevice'] ?? true,
          maxFailedAttempts: data['maxFailedAttempts'] ?? 5,
          lockoutDuration: Duration(
            minutes: data['lockoutDurationMinutes'] ?? 30,
          ),
          codeExpiration: Duration(
            minutes: data['codeExpirationMinutes'] ?? 5,
          ),
          backupCodesExpiration: Duration(
            days: data['backupCodesExpirationDays'] ?? 365,
          ),
          backupCodesCount: data['backupCodesCount'] ?? 10,
          enabledMethods: (data['enabledMethods'] as List<dynamic>?)
                  ?.map((e) => TwoFactorMethod.values.firstWhere(
                        (m) => m.name == e,
                        orElse: () => TwoFactorMethod.totp,
                      ))
                  .toList() ??
              [
                TwoFactorMethod.totp,
                TwoFactorMethod.backupCodes,
              ],
          defaultMethods: (data['defaultMethods'] as List<dynamic>?)
                  ?.map((e) => TwoFactorMethod.values.firstWhere(
                        (m) => m.name == e,
                        orElse: () => TwoFactorMethod.totp,
                      ))
                  .toList() ??
              [
                TwoFactorMethod.totp,
                TwoFactorMethod.backupCodes,
              ],
        );
      }

      return TwoFactorConfiguration.defaultConfig();
    } catch (e) {
      return TwoFactorConfiguration.defaultConfig();
    }
  }

  /// Update 2FA configuration
  Future<void> updateConfiguration(TwoFactorConfiguration config) async {
    try {
      await _firestore.collection(_configCollection).doc(config.id).set({
        'requireForLogin': config.requireForLogin,
        'requireForSensitiveActions': config.requireForSensitiveActions,
        'allowRememberDevice': config.allowRememberDevice,
        'maxFailedAttempts': config.maxFailedAttempts,
        'lockoutDurationMinutes': config.lockoutDuration.inMinutes,
        'codeExpirationMinutes': config.codeExpiration.inMinutes,
        'backupCodesExpirationDays': config.backupCodesExpiration.inDays,
        'backupCodesCount': config.backupCodesCount,
        'enabledMethods': config.enabledMethods.map((e) => e.name).toList(),
        'defaultMethods': config.defaultMethods.map((e) => e.name).toList(),
      });
    } catch (e) {
      throw Exception('Failed to update configuration: $e');
    }
  }

  // ===========================================================================
  // 2FA SETUP AND MANAGEMENT
  // ===========================================================================

  /// Get 2FA settings for current user
  Future<TwoFactorAuthModel?> getTwoFactorAuth() async {
    // Not signed in (e.g. during a cold start or in tests): there is no 2FA
    // record. Guard before touching Firestore so we never build an empty
    // document path ("A document path must be a non-empty").
    if (_currentUserId.isEmpty) {
      return null;
    }
    try {
      final doc = await _firestore
          .collection(_twoFactorCollection)
          .doc(_currentUserId)
          .get();

      if (doc.exists) {
        return TwoFactorAuthModel.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get 2FA settings: $e');
    }
  }

  /// Get 2FA settings for a specific user
  Future<TwoFactorAuthModel?> getUserTwoFactorAuth(String userId) async {
    try {
      final doc =
          await _firestore.collection(_twoFactorCollection).doc(userId).get();

      if (doc.exists) {
        return TwoFactorAuthModel.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get user 2FA settings: $e');
    }
  }

  /// Initialize 2FA setup for current user
  Future<TwoFactorAuthModel> initializeTwoFactorSetup({
    required TwoFactorMethod method,
    String? phoneNumber,
    String? email,
  }) async {
    try {
      if (_currentUserId.isEmpty) {
        throw StateError(
            'Sign in before setting up two-factor authentication.');
      }
      if (method != TwoFactorMethod.totp) {
        throw UnsupportedError(
          'Only authenticator-app TOTP setup is available. SMS, email, push, biometrics, and security keys need an enrolled provider.',
        );
      }
      await _callSecureFunction('setupTwoFactor', {});
      final saved = await getTwoFactorAuth();
      if (saved == null) throw StateError('2FA setup could not be loaded.');
      return saved;
    } catch (e) {
      throw Exception('Failed to initialize 2FA setup: $e');
    }
  }

  /// Complete 2FA setup
  Future<List<String>?> verifyTwoFactorSetup({required String code}) async {
    final result = await _callSecureFunction(
      'verifyTwoFactorSetup',
      {'code': code.trim()},
    );
    if (result['verified'] != true) return null;
    final codes = result['backupCodes'];
    return codes is List
        ? codes.map((value) => value.toString()).toList()
        : <String>[];
  }

  Future<void> completeTwoFactorSetup({required bool isVerified}) async {
    throw StateError('2FA state can only be changed by server verification.');
  }

  /// Disable 2FA for current user
  Future<void> disableTwoFactorAuth({required String code}) async {
    final result =
        await _callSecureFunction('disableTwoFactor', {'code': code.trim()});
    if (result['disabled'] != true) {
      throw StateError('Invalid authenticator code.');
    }
  }

  /// Check if 2FA is enabled for current user
  Future<bool> isTwoFactorEnabled() async {
    try {
      final twoFactor = await getTwoFactorAuth();
      return twoFactor != null &&
          (twoFactor.status == TwoFactorStatus.enabled ||
              (twoFactor.status == TwoFactorStatus.locked &&
                  twoFactor.enabledAt != null));
    } catch (e) {
      return false;
    }
  }

  /// Check if 2FA is required for a specific action
  Future<bool> isTwoFactorRequired(TwoFactorVerificationType type) async {
    try {
      final config = await getConfiguration();
      final twoFactor = await getTwoFactorAuth();

      if (twoFactor == null ||
          (twoFactor.status != TwoFactorStatus.enabled &&
              !(twoFactor.status == TwoFactorStatus.locked &&
                  twoFactor.enabledAt != null))) {
        return false;
      }

      switch (type) {
        case TwoFactorVerificationType.login:
          return config.requireForLogin;
        case TwoFactorVerificationType.sensitiveAction:
          return config.requireForSensitiveActions;
        case TwoFactorVerificationType.recovery:
          return true; // Always require 2FA for recovery
        case TwoFactorVerificationType.setup:
        case TwoFactorVerificationType.disable:
          return false;
      }
    } catch (e) {
      return false;
    }
  }

  // ===========================================================================
  // VERIFICATION CODES
  // ===========================================================================

  /// Verify a 2FA code
  Future<bool> verifyTwoFactorCode({
    required String code,
    required TwoFactorMethod method,
    TwoFactorVerificationType type = TwoFactorVerificationType.login,
    String? verificationId,
  }) async {
    // For TOTP and backup codes, use existing server-side verification
    if (method == TwoFactorMethod.totp ||
        method == TwoFactorMethod.backupCodes) {
      final result = await _callSecureFunction(
        'verifyTwoFactor',
        {'code': code.trim()},
      );
      return result['verified'] == true;
    }

    // For SMS, email, push - verify against stored codes in Firestore
    if (method == TwoFactorMethod.sms) {
      return _verifyStoredCode('sms_verification_codes', code);
    }
    if (method == TwoFactorMethod.email) {
      return _verifyStoredCode('email_verification_codes', code);
    }
    if (method == TwoFactorMethod.push) {
      return _verifyStoredCode('push_verification_codes', code);
    }

    throw UnsupportedError(
        'Unsupported 2FA method for verification.');
  }

  Future<bool> _verifyStoredCode(String collection, String code) async {
    try {
      if (_currentUserId.isEmpty) return false;
      final db = _firestore;
      final uid = _currentUserId;
      final ref = db.collection(collection).doc(uid);
      final snap = await ref.get();

      if (!snap.exists) return false;

      final data = snap.data()!;
      if (DateTime.now().isAfter((data['expiresAt'] as Timestamp).toDate())) {
        return false;
      }

      if ((data['attempts'] as int? ?? 0) >= 5) {
        return false;
      }

      final expectedHash = data['codeHash'] as String;
      final givenHash = sha256.convert(utf8.encode('$uid:$code')).toString();

      if (expectedHash == givenHash) {
        await ref.delete();
        return true;
      } else {
        await ref.update({ 'attempts': FieldValue.increment(1) });
        return false;
      }
    } catch (_) {
      return false;
    }
  }

  /// Get backup codes for current user
  Future<List<TwoFactorBackupCodeModel>> getBackupCodes() async {
    // Plaintext is only returned during setup/regeneration. Never fetch hashes.
    return [];
  }

  /// Regenerate backup codes
  Future<List<String>> regenerateBackupCodes({required String code}) async {
    final result = await _callSecureFunction(
      'regenerateTwoFactorBackupCodes',
      {'code': code.trim()},
    );
    if (result['verified'] != true) {
      throw StateError('Invalid authenticator code.');
    }
    final codes = result['backupCodes'];
    return codes is List
        ? codes.map((value) => value.toString()).toList()
        : <String>[];
  }

  // ===========================================================================
  // DEVICE TRUST
  // ===========================================================================

  /// Trust a device (skip 2FA for this device)
  Future<void> trustDevice({String? deviceId, String? deviceName}) async {
    final uid = _currentUserId;
    if (uid.isEmpty) throw StateError('Sign in first.');
    final meta = await collectSessionDeviceMetadata(resolveIp: false);
    final resolvedDeviceId =
        (deviceId != null && deviceId.trim().isNotEmpty) ? deviceId.trim() : meta.deviceId;
    final resolvedDeviceName =
        (deviceName != null && deviceName.trim().isNotEmpty) ? deviceName.trim() : meta.deviceName;
    final now = DateTime.now();
    final docId = '${uid}_$resolvedDeviceId';
    final model = TwoFactorDeviceTrustModel(
      id: docId,
      userId: uid,
      deviceId: resolvedDeviceId,
      deviceName: resolvedDeviceName,
      deviceType: meta.deviceType,
      createdAt: now,
      expiresAt: now.add(const Duration(days: 30)),
      isTrusted: true,
    );
    await _firestore
        .collection(_trustedDevicesCollection)
        .doc(docId)
        .set(model.toFirestore());
  }

  /// Check if device is trusted
  Future<bool> isDeviceTrusted(String? deviceId) async {
    final uid = _currentUserId;
    if (uid.isEmpty) return false;
    try {
      final resolvedDeviceId = (deviceId != null && deviceId.trim().isNotEmpty)
          ? deviceId.trim()
          : await getOrCreateSessionDeviceId();
      final doc = await _firestore
          .collection(_trustedDevicesCollection)
          .doc('${uid}_$resolvedDeviceId')
          .get();
      if (!doc.exists) return false;
      final model = TwoFactorDeviceTrustModel.fromFirestore(doc);
      if (!model.isTrusted) return false;
      if (model.expiresAt != null && DateTime.now().isAfter(model.expiresAt!)) {
        return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Revoke device trust
  Future<void> revokeDeviceTrust(String deviceId) async {
    final uid = _currentUserId;
    if (uid.isEmpty) throw StateError('Sign in first.');
    final cleanId = deviceId.trim();
    if (cleanId.isEmpty) return;
    await _firestore
        .collection(_trustedDevicesCollection)
        .doc('${uid}_$cleanId')
        .delete();
    // Also clean up any legacy doc keyed directly by deviceId for this user.
    final query = await _firestore
        .collection(_trustedDevicesCollection)
        .where('userId', isEqualTo: uid)
        .where('deviceId', isEqualTo: cleanId)
        .get();
    for (final doc in query.docs) {
      await doc.reference.delete();
    }
  }

  /// Get trusted devices
  Future<List<TwoFactorDeviceTrustModel>> getTrustedDevices() async {
    try {
      final snapshot = await _firestore
          .collection(_trustedDevicesCollection)
          .where('userId', isEqualTo: _currentUserId)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => TwoFactorDeviceTrustModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Failed to get trusted devices: $e');
    }
  }

  // ===========================================================================
  // UTILITY METHODS
  // ===========================================================================

  /// Get firestore instance for advanced operations
  FirebaseFirestore get firestore => _firestore;

  /// Get current user ID
  String get currentUserId => _currentUserId;
}
