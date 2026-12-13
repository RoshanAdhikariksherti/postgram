import 'dart:developer' as developer;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:postgram/features/two_factor_auth/models/two_factor_auth_model.dart';
import 'package:postgram/features/two_factor_auth/repositories/two_factor_auth_repository.dart';

/// Two-Factor Authentication Service
/// Business logic for 2FA functionality
class TwoFactorAuthService {
  final TwoFactorAuthRepository _repository;
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  TwoFactorAuthService([TwoFactorAuthRepository? repository])
      : _repository = repository ?? TwoFactorAuthRepository();

  void _log(String message) {
    developer.log(message, name: 'TwoFactorAuthService');
  }

  // ===========================================================================
  // CONFIGURATION
  // ===========================================================================

  /// Get 2FA configuration
  Future<TwoFactorConfiguration> getConfiguration() async {
    return await _repository.getConfiguration();
  }

  /// Update 2FA configuration
  Future<void> updateConfiguration(TwoFactorConfiguration config) async {
    await _repository.updateConfiguration(config);
  }

  /// Check if 2FA is required for login
  Future<bool> isRequiredForLogin() async {
    final config = await getConfiguration();
    return config.requireForLogin;
  }

  /// Check if 2FA is required for sensitive actions
  Future<bool> isRequiredForSensitiveActions() async {
    final config = await getConfiguration();
    return config.requireForSensitiveActions;
  }

  // ===========================================================================
  // 2FA SETUP
  // ===========================================================================

  /// Get current 2FA settings
  Future<TwoFactorAuthModel?> getTwoFactorAuth() async {
    return await _repository.getTwoFactorAuth();
  }

  /// Get 2FA settings for a specific user
  Future<TwoFactorAuthModel?> getUserTwoFactorAuth(String userId) async {
    return await _repository.getUserTwoFactorAuth(userId);
  }

  /// Check if 2FA is enabled
  Future<bool> isTwoFactorEnabled() async {
    return await _repository.isTwoFactorEnabled();
  }

  /// Check if 2FA is required for a specific action
  Future<bool> isTwoFactorRequired(TwoFactorVerificationType type) async {
    return await _repository.isTwoFactorRequired(type);
  }

  /// Initialize 2FA setup
  Future<TwoFactorAuthModel> initializeTwoFactorSetup({
    required TwoFactorMethod method,
    String? phoneNumber,
    String? email,
  }) async {
    return await _repository.initializeTwoFactorSetup(
      method: method,
      phoneNumber: phoneNumber,
      email: email,
    );
  }

  /// Complete 2FA setup
  Future<void> completeTwoFactorSetup({required bool isVerified}) async {
    await _repository.completeTwoFactorSetup(isVerified: isVerified);
  }

  /// Disable 2FA
  Future<void> disableTwoFactorAuth({required String code}) async {
    await _repository.disableTwoFactorAuth(code: code);
  }

  /// Get available 2FA methods
  Future<List<TwoFactorMethod>> getAvailableMethods() async {
    final config = await getConfiguration();
    return config.enabledMethods
        .where((method) => method == TwoFactorMethod.totp)
        .toList();
  }

  /// Get default 2FA methods
  Future<List<TwoFactorMethod>> getDefaultMethods() async {
    final config = await getConfiguration();
    return config.getDefaultMethods();
  }

  // ===========================================================================
  // VERIFICATION
  // ===========================================================================

  /// Verify 2FA code
  Future<bool> verifyTwoFactorCode({
    required String code,
    required TwoFactorMethod method,
    TwoFactorVerificationType type = TwoFactorVerificationType.login,
    String? verificationId,
  }) async {
    return await _repository.verifyTwoFactorCode(
      code: code,
      method: method,
      type: type,
      verificationId: verificationId,
    );
  }

  /// Generate verification code (for demo/testing)
  Future<String> generateVerificationCode({
    required TwoFactorMethod method,
    TwoFactorVerificationType type = TwoFactorVerificationType.login,
    String? phoneNumber,
    String? email,
  }) async {
    return await _repository.generateVerificationCode(
      method: method,
      type: type,
      phoneNumber: phoneNumber,
      email: email,
    );
  }

  /// Send verification code via SMS
  Future<bool> sendSmsVerificationCode(String phoneNumber) async {
    try {
      final result = await _functions.httpsCallable('sendSmsVerificationCode').call({
        'phoneNumber': phoneNumber,
      });
      return result.data['sent'] == true;
    } catch (e) {
      _log('Failed to send SMS verification code: $e');
      return false;
    }
  }

  /// Send verification code via Email
  Future<bool> sendEmailVerificationCode(String email) async {
    try {
      final result = await _functions.httpsCallable('sendEmailVerificationCode').call({
        'email': email,
      });
      return result.data['sent'] == true;
    } catch (e) {
      _log('Failed to send Email verification code: $e');
      return false;
    }
  }

  /// Send push notification for verification
  Future<bool> sendPushVerification(String deviceToken) async {
    try {
      final result = await _functions.httpsCallable('sendPushVerification').call({
        'deviceToken': deviceToken,
      });
      return result.data['sent'] == true;
    } catch (e) {
      _log('Failed to send Push verification: $e');
      return false;
    }
  }

  /// Verify TOTP code
  Future<bool> verifyTotpCode(String code) async {
    return await verifyTwoFactorCode(
      code: code,
      method: TwoFactorMethod.totp,
    );
  }

  /// Verify SMS code
  Future<bool> verifySmsCode(String code, String verificationId) async {
    return await verifyTwoFactorCode(
      code: code,
      method: TwoFactorMethod.sms,
      verificationId: verificationId,
    );
  }

  /// Verify Email code
  Future<bool> verifyEmailCode(String code, String verificationId) async {
    return await verifyTwoFactorCode(
      code: code,
      method: TwoFactorMethod.email,
      verificationId: verificationId,
    );
  }

  /// Verify backup code
  Future<bool> verifyBackupCode(String code) async {
    return await verifyTwoFactorCode(
      code: code,
      method: TwoFactorMethod.backupCodes,
    );
  }

  // ===========================================================================
  // BACKUP CODES
  // ===========================================================================

  /// Get backup codes
  Future<List<TwoFactorBackupCodeModel>> getBackupCodes() async {
    return await _repository.getBackupCodes();
  }

  /// Get unused backup codes
  Future<List<TwoFactorBackupCodeModel>> getUnusedBackupCodes() async {
    return [];
  }

  /// Check if backup codes are available
  Future<bool> hasBackupCodes() async {
    final twoFactor = await getTwoFactorAuth();
    return twoFactor?.hasBackupCodes ?? false;
  }

  /// Regenerate backup codes
  Future<List<String>> regenerateBackupCodes({required String code}) async {
    return await _repository.regenerateBackupCodes(code: code);
  }

  /// Get remaining backup codes count
  Future<int> getRemainingBackupCodesCount() async {
    final twoFactor = await getTwoFactorAuth();
    return twoFactor?.remainingBackupCodeCount ?? 0;
  }

  // ===========================================================================
  // DEVICE TRUST
  // ===========================================================================

  /// Trust a device
  Future<void> trustDevice({String? deviceId, String? deviceName}) async {
    await _repository.trustDevice(
      deviceId: deviceId,
      deviceName: deviceName,
    );
  }

  /// Check if device is trusted
  Future<bool> isDeviceTrusted(String? deviceId) async {
    return await _repository.isDeviceTrusted(deviceId);
  }

  /// Revoke device trust
  Future<void> revokeDeviceTrust(String deviceId) async {
    await _repository.revokeDeviceTrust(deviceId);
  }

  /// Get trusted devices
  Future<List<TwoFactorDeviceTrustModel>> getTrustedDevices() async {
    return await _repository.getTrustedDevices();
  }

  /// Remove all trusted devices
  Future<void> removeAllTrustedDevices() async {
    final devices = await getTrustedDevices();
    for (final device in devices) {
      await revokeDeviceTrust(device.deviceId);
    }
  }

  // ===========================================================================
  // VERIFICATION WORKFLOW
  // ===========================================================================

  /// Start 2FA verification flow
  Future<TwoFactorAuthModel> startVerificationFlow({
    required TwoFactorMethod method,
    TwoFactorVerificationType type = TwoFactorVerificationType.login,
    String? phoneNumber,
    String? email,
  }) async {
    if (method != TwoFactorMethod.totp &&
        method != TwoFactorMethod.backupCodes) {
      throw UnsupportedError(
          'Use an authenticator code or a one-time backup code.');
    }
    // Check if 2FA is enabled
    final isEnabled = await isTwoFactorEnabled();
    if (!isEnabled) {
      throw Exception('2FA is not enabled for this account');
    }

    // Check if verification is required
    final isRequired = await isTwoFactorRequired(type);
    if (!isRequired) {
      throw Exception('2FA is not required for this action');
    }

    // Get current 2FA settings
    final twoFactor = await getTwoFactorAuth();
    if (twoFactor == null) {
      throw Exception('2FA is not set up');
    }

    // Check if device is trusted
    final isTrusted = await isDeviceTrusted(null);
    if (isTrusted) {
      throw Exception('Device is trusted, 2FA not required');
    }

    // Check if locked
    if (twoFactor.isLocked) {
      throw Exception('2FA is locked due to too many failed attempts');
    }

    return twoFactor;
  }

  /// Complete 2FA verification flow
  Future<bool> completeVerificationFlow({
    required String code,
    required TwoFactorMethod method,
    String? verificationId,
  }) async {
    return verifyTwoFactorCode(
      code: code,
      method: method,
      verificationId: verificationId,
    );
  }

  // ===========================================================================
  // ACCOUNT RECOVERY
  // ===========================================================================

  /// Start account recovery via Firebase Auth password reset email.
  Future<void> startAccountRecovery(String email) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Email address is required for account recovery.');
    }
    await FirebaseAuth.instance.sendPasswordResetEmail(email: trimmed);
  }

  /// Complete account recovery using a 2FA backup code (when signed in) or
  /// a Firebase password-reset oobCode.
  Future<bool> completeAccountRecovery(
    String email,
    String recoveryCode,
    String newPassword,
  ) async {
    final code = recoveryCode.trim();
    if (code.isEmpty || newPassword.isEmpty) return false;

    final auth = FirebaseAuth.instance;
    if (auth.currentUser != null) {
      final validBackup = await verifyBackupCode(code);
      if (!validBackup) return false;
      await auth.currentUser!.updatePassword(newPassword);
      return true;
    }

    await auth.confirmPasswordReset(code: code, newPassword: newPassword);
    return true;
  }

  // ===========================================================================
  // SETUP WORKFLOW
  // ===========================================================================

  /// Start 2FA setup workflow
  Future<TwoFactorAuthModel> startSetupWorkflow(TwoFactorMethod method) async {
    // Check if 2FA is already enabled
    final isEnabled = await isTwoFactorEnabled();
    if (isEnabled) {
      throw Exception('2FA is already enabled for this account');
    }

    // Check if method is enabled
    final config = await getConfiguration();
    if (!config.isMethodEnabled(method)) {
      throw Exception('Selected method is not enabled');
    }

    // Initialize setup
    return await initializeTwoFactorSetup(method: method);
  }

  /// Verify setup code
  Future<List<String>?> verifySetupCode({
    required String code,
    required TwoFactorMethod method,
  }) async {
    if (method != TwoFactorMethod.totp) {
      throw UnsupportedError(
          'Only authenticator-app setup is currently supported.');
    }
    return _repository.verifyTwoFactorSetup(code: code);
  }

  /// Resend verification code (for SMS/Email setup)
  Future<void> resendVerificationCode(TwoFactorMethod method) async {
    final twoFactor = await getTwoFactorAuth();
    if (twoFactor == null) {
      throw Exception('2FA setup not initialized');
    }

    if (method == TwoFactorMethod.sms && twoFactor.phoneNumber != null) {
      await sendSmsVerificationCode(twoFactor.phoneNumber!);
    } else if (method == TwoFactorMethod.email && twoFactor.email != null) {
      await sendEmailVerificationCode(twoFactor.email!);
    }
  }

  // ===========================================================================
  // STATISTICS AND ANALYTICS
  // ===========================================================================

  /// Get 2FA statistics
  Future<Map<String, dynamic>> getStatistics() async {
    try {
      final twoFactor = await getTwoFactorAuth();
      final trustedDevices = await getTrustedDevices();

      return {
        'isEnabled': twoFactor?.isEnabled ?? false,
        'method': twoFactor?.method.name,
        'enabledAt': twoFactor?.enabledAt?.toIso8601String(),
        'lastVerifiedAt': twoFactor?.lastVerifiedAt?.toIso8601String(),
        'failedAttempts': twoFactor?.failedAttempts ?? 0,
        'isLocked': twoFactor?.isLocked ?? false,
        'backupCodesCount': twoFactor?.backupCodeCount ?? 0,
        'unusedBackupCodesCount': twoFactor?.remainingBackupCodeCount ?? 0,
        'trustedDevicesCount': trustedDevices.length,
      };
    } catch (e) {
      return {};
    }
  }

  // ===========================================================================
  // DEMO DATA
  // ===========================================================================

  /// Create demo 2FA data for testing
  Future<void> createDemoData() async {
    await _repository.createDemoData();
  }

  /// Get demo verification code (for testing only)
  Future<String?> getDemoVerificationCode(TwoFactorMethod method) async {
    return await _repository.getDemoVerificationCode(method);
  }

  /// Get the current 2FA status as a string
  Future<String> getStatus() async {
    final twoFactor = await getTwoFactorAuth();
    if (twoFactor == null) {
      return 'Not Set Up';
    }

    if (twoFactor.isLocked) {
      return 'Locked';
    }

    if (await isTwoFactorEnabled()) {
      return 'Enabled - ${twoFactor.methodDisplayName}';
    }

    return 'Setting Up';
  }
}
