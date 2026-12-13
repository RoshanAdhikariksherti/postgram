import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:postgram/features/two_factor_auth/models/two_factor_auth_model.dart';
import 'package:postgram/features/two_factor_auth/services/two_factor_auth_service.dart';

/// Two-Factor Authentication Cubit
/// State management for 2FA functionality
class TwoFactorAuthCubit extends Cubit<TwoFactorAuthState> {
  final TwoFactorAuthService _service;

  TwoFactorAuthCubit([TwoFactorAuthService? service])
      : _service = service ?? TwoFactorAuthService(),
        super(const TwoFactorAuthInitial());

  // ===========================================================================
  // INITIALIZATION
  // ===========================================================================

  /// Initialize the cubit
  Future<void> initialize() async {
    try {
      final isEnabled = await _service.isTwoFactorEnabled();
      final status = await _service.getStatus();

      if (isEnabled) {
        emit(TwoFactorAuthEnabled(status: status));
      } else {
        emit(const TwoFactorAuthDisabled());
      }
    } catch (e) {
      emit(TwoFactorAuthError(message: 'Failed to initialize: $e'));
    }
  }

  /// Refresh the current state
  Future<void> refresh() async {
    await initialize();
  }

  // ===========================================================================
  // 2FA SETUP
  // ===========================================================================

  /// Start 2FA setup
  Future<void> startSetup(TwoFactorMethod method) async {
    try {
      emit(const TwoFactorAuthLoading());

      final twoFactor = await _service.startSetupWorkflow(method);

      emit(TwoFactorAuthSetupInProgress(
        method: method,
        twoFactor: twoFactor,
        step: TwoFactorSetupStep.scanQrCode,
      ));
    } catch (e) {
      emit(TwoFactorAuthError(message: 'Failed to start setup: $e'));
    }
  }

  /// Verify setup code
  Future<void> verifySetupCode({
    required String code,
    required TwoFactorMethod method,
  }) async {
    try {
      final currentState = state;
      if (currentState is! TwoFactorAuthSetupInProgress) {
        throw Exception('Setup not in progress');
      }

      emit(const TwoFactorAuthLoading());

      final backupCodes = await _service.verifySetupCode(
        code: code,
        method: method,
      );

      if (backupCodes != null) {
        final twoFactor = await _service.getTwoFactorAuth();

        if (twoFactor != null) {
          emit(TwoFactorAuthSetupComplete(
            twoFactor: twoFactor,
            backupCodes: backupCodes,
            step: TwoFactorSetupStep.saveBackupCodes,
          ));
        } else {
          emit(const TwoFactorAuthError(
              message: 'Setup completed but 2FA not enabled'));
        }
      } else {
        emit(TwoFactorAuthSetupInProgress(
          method: currentState.method,
          twoFactor: currentState.twoFactor,
          step: currentState.step,
          error: 'Invalid verification code',
        ));
      }
    } catch (e) {
      final currentState = state;
      if (currentState is TwoFactorAuthSetupInProgress) {
        emit(currentState.copyWith(error: 'Failed to verify: $e'));
      } else {
        emit(TwoFactorAuthError(message: 'Failed to verify: $e'));
      }
    }
  }

  /// Resend verification code (for SMS/Email setup)
  Future<void> resendVerificationCode(TwoFactorMethod method) async {
    try {
      await _service.resendVerificationCode(method);

      final currentState = state;
      if (currentState is TwoFactorAuthSetupInProgress) {
        emit(currentState.copyWith(
          error: null,
          resendCooldown: 30,
        ));
      }
    } catch (e) {
      emit(TwoFactorAuthError(message: 'Failed to resend code: $e'));
    }
  }

  /// Skip backup codes
  Future<void> skipBackupCodes() async {
    try {
      final currentState = state;
      if (currentState is TwoFactorAuthSetupComplete) {
        emit(TwoFactorAuthEnabled(
          twoFactor: currentState.twoFactor,
          status: 'Enabled - ${currentState.twoFactor.methodDisplayName}',
        ));
      } else {
        final twoFactor = await _service.getTwoFactorAuth();
        if (twoFactor != null) {
          emit(TwoFactorAuthEnabled(
            twoFactor: twoFactor,
            status: 'Enabled - ${twoFactor.methodDisplayName}',
          ));
        }
      }
    } catch (e) {
      emit(TwoFactorAuthError(message: 'Failed to complete setup: $e'));
    }
  }

  /// Complete setup with backup codes
  Future<void> completeSetupWithBackupCodes() async {
    try {
      final currentState = state;
      if (currentState is TwoFactorAuthSetupComplete) {
        emit(TwoFactorAuthEnabled(
          twoFactor: currentState.twoFactor,
          status: 'Enabled - ${currentState.twoFactor.methodDisplayName}',
        ));
      }
    } catch (e) {
      emit(TwoFactorAuthError(message: 'Failed to complete setup: $e'));
    }
  }

  // ===========================================================================
  // 2FA VERIFICATION
  // ===========================================================================

  /// Start verification
  Future<void> startVerification(TwoFactorMethod method) async {
    try {
      emit(const TwoFactorAuthLoading());

      final isEnabled = await _service.isTwoFactorEnabled();
      if (!isEnabled) {
        emit(const TwoFactorAuthError(message: '2FA is not enabled'));
        return;
      }

      final twoFactor = await _service.getTwoFactorAuth();
      if (twoFactor == null) {
        emit(const TwoFactorAuthError(message: '2FA not set up'));
        return;
      }

      emit(TwoFactorAuthVerificationInProgress(
        method: method,
        twoFactor: twoFactor,
        attemptsRemaining:
            (await _service.getConfiguration()).maxFailedAttempts,
      ));
    } catch (e) {
      emit(TwoFactorAuthError(message: 'Failed to start verification: $e'));
    }
  }

  /// Verify code
  Future<void> verifyCode({
    required String code,
    required TwoFactorMethod method,
    String? verificationId,
  }) async {
    try {
      final currentState = state;
      if (currentState is! TwoFactorAuthVerificationInProgress) {
        throw Exception('Verification not in progress');
      }

      emit(const TwoFactorAuthLoading());

      final isValid = await _service.verifyTwoFactorCode(
        code: code,
        method: method,
        verificationId: verificationId,
      );

      if (isValid) {
        // Verification successful
        emit(TwoFactorAuthVerificationSuccess(
          method: method,
          message: 'Verification successful',
        ));

        // Refresh state
        await refresh();
      } else {
        final config = await _service.getConfiguration();
        final attemptsRemaining = currentState.attemptsRemaining - 1;

        if (attemptsRemaining <= 0) {
          emit(TwoFactorAuthLocked(
            lockoutDuration: config.lockoutDuration,
            message: '2FA locked due to too many failed attempts',
          ));
        } else {
          emit(TwoFactorAuthVerificationInProgress(
            method: currentState.method,
            twoFactor: currentState.twoFactor,
            attemptsRemaining: attemptsRemaining,
            error: 'Invalid verification code',
          ));
        }
      }
    } catch (e) {
      final currentState = state;
      if (currentState is TwoFactorAuthVerificationInProgress) {
        emit(currentState.copyWith(error: 'Failed to verify: $e'));
      } else {
        emit(TwoFactorAuthError(message: 'Failed to verify: $e'));
      }
    }
  }

  /// Cancel verification
  Future<void> cancelVerification() async {
    try {
      emit(const TwoFactorAuthInitial());
      await refresh();
    } catch (e) {
      emit(TwoFactorAuthError(message: 'Failed to cancel: $e'));
    }
  }

  // ===========================================================================
  // 2FA MANAGEMENT
  // ===========================================================================

  /// Disable 2FA
  Future<void> disableTwoFactorAuth({required String code}) async {
    try {
      emit(const TwoFactorAuthLoading());

      await _service.disableTwoFactorAuth(code: code);

      emit(const TwoFactorAuthDisabled());
    } catch (e) {
      emit(TwoFactorAuthError(message: 'Failed to disable 2FA: $e'));
      rethrow;
    }
  }

  /// Change 2FA method
  Future<void> changeMethod(TwoFactorMethod newMethod,
      {required String code}) async {
    try {
      // Disable current method
      await disableTwoFactorAuth(code: code);

      // Start setup for new method
      await startSetup(newMethod);
    } catch (e) {
      emit(TwoFactorAuthError(message: 'Failed to change method: $e'));
    }
  }

  // ===========================================================================
  // BACKUP CODES
  // ===========================================================================

  /// Get backup codes
  Future<void> getBackupCodes() async {
    try {
      emit(const TwoFactorAuthLoading());

      final remainingCount = await _service.getRemainingBackupCodesCount();

      emit(TwoFactorAuthBackupCodesLoaded(
        // Plaintext backup codes are shown once when generated. Stored hashes
        // must never be presented as if they were usable codes.
        backupCodes: [],
        remainingCount: remainingCount,
        message:
            'For security, saved backup codes cannot be viewed again. Regenerate them to get a new set.',
      ));
    } catch (e) {
      emit(TwoFactorAuthError(message: 'Failed to get backup codes: $e'));
    }
  }

  /// Regenerate backup codes
  Future<List<String>> regenerateBackupCodes({required String code}) async {
    try {
      emit(const TwoFactorAuthLoading());

      final newCodes = await _service.regenerateBackupCodes(code: code);

      emit(TwoFactorAuthBackupCodesLoaded(
        backupCodes: newCodes,
        remainingCount: newCodes.length,
        message: 'Backup codes regenerated successfully',
      ));

      return newCodes;
    } catch (e) {
      emit(
          TwoFactorAuthError(message: 'Failed to regenerate backup codes: $e'));
      rethrow;
    }
  }

  /// Copy backup codes to clipboard
  Future<void> copyBackupCodesToClipboard() async {
    try {
      final currentState = state;
      if (currentState is TwoFactorAuthBackupCodesLoaded) {
        // In a real app, use Clipboard API
        // For now, just emit a success message
        emit(currentState.copyWith(
          message: 'Backup codes copied to clipboard',
        ));
      }
    } catch (e) {
      emit(TwoFactorAuthError(message: 'Failed to copy: $e'));
    }
  }

  // ===========================================================================
  // DEVICE TRUST
  // ===========================================================================

  /// Trust current device
  Future<void> trustDevice({String? deviceName}) async {
    try {
      emit(const TwoFactorAuthLoading());

      await _service.trustDevice(deviceName: deviceName);

      emit(TwoFactorAuthDeviceTrusted(
        deviceName: deviceName ?? 'This device',
        message: 'Device trusted successfully',
      ));
    } catch (e) {
      emit(TwoFactorAuthError(message: 'Failed to trust device: $e'));
      rethrow;
    }
  }

  /// Get trusted devices
  Future<void> getTrustedDevices() async {
    try {
      emit(const TwoFactorAuthLoading());

      final devices = await _service.getTrustedDevices();

      emit(TwoFactorAuthTrustedDevicesLoaded(
        devices: devices,
      ));
    } catch (e) {
      emit(TwoFactorAuthError(message: 'Failed to get trusted devices: $e'));
    }
  }

  /// Revoke device trust
  Future<void> revokeDeviceTrust(String deviceId) async {
    try {
      emit(const TwoFactorAuthLoading());

      await _service.revokeDeviceTrust(deviceId);

      // Refresh the list
      await getTrustedDevices();
    } catch (e) {
      emit(TwoFactorAuthError(message: 'Failed to revoke device: $e'));
    }
  }

  /// Remove all trusted devices
  Future<void> removeAllTrustedDevices() async {
    try {
      emit(const TwoFactorAuthLoading());

      await _service.removeAllTrustedDevices();

      emit(const TwoFactorAuthDeviceRemoved(
        message: 'All trusted devices removed',
      ));
    } catch (e) {
      emit(TwoFactorAuthError(message: 'Failed to remove all devices: $e'));
    }
  }

  // ===========================================================================
  // UTILITY METHODS
  // ===========================================================================

  /// Check if 2FA is enabled
  Future<bool> checkIsEnabled() async {
    return await _service.isTwoFactorEnabled();
  }

  /// Check if 2FA is required for login
  Future<bool> checkIsRequiredForLogin() async {
    return await _service.isRequiredForLogin();
  }

  /// Check if 2FA is required for sensitive actions
  Future<bool> checkIsRequiredForSensitiveActions() async {
    return await _service.isRequiredForSensitiveActions();
  }

  /// Get available methods
  Future<List<TwoFactorMethod>> getAvailableMethods() async {
    return await _service.getAvailableMethods();
  }

  /// Get statistics
  Future<Map<String, dynamic>> getStatistics() async {
    return await _service.getStatistics();
  }

  /// Create demo data
  Future<void> createDemoData() async {
    await _service.createDemoData();
  }

  // ===========================================================================
  // GETTERS
  // ===========================================================================

  /// Get current 2FA settings
  Future<TwoFactorAuthModel?> getTwoFactorAuth() async {
    return await _service.getTwoFactorAuth();
  }

  /// Get remaining backup codes count
  Future<int> getRemainingBackupCodesCount() async {
    return await _service.getRemainingBackupCodesCount();
  }

  /// Get the service
  TwoFactorAuthService get service => _service;
}

// ===========================================================================
// STATES
// ===========================================================================

/// Base state for 2FA
abstract class TwoFactorAuthState {
  const TwoFactorAuthState();

  TwoFactorAuthState copyWith({
    TwoFactorAuthModel? twoFactor,
    TwoFactorMethod? method,
    TwoFactorSetupStep? step,
    String? error,
    String? message,
    int? attemptsRemaining,
    int? resendCooldown,
    List<String>? backupCodes,
    int? remainingCount,
    List<TwoFactorDeviceTrustModel>? devices,
    Duration? lockoutDuration,
  });
}

/// Initial state
class TwoFactorAuthInitial extends TwoFactorAuthState {
  const TwoFactorAuthInitial();

  @override
  TwoFactorAuthState copyWith({
    TwoFactorAuthModel? twoFactor,
    TwoFactorMethod? method,
    TwoFactorSetupStep? step,
    String? error,
    String? message,
    int? attemptsRemaining,
    int? resendCooldown,
    List<String>? backupCodes,
    int? remainingCount,
    List<TwoFactorDeviceTrustModel>? devices,
    Duration? lockoutDuration,
  }) {
    return const TwoFactorAuthInitial();
  }
}

/// Loading state
class TwoFactorAuthLoading extends TwoFactorAuthState {
  const TwoFactorAuthLoading();

  @override
  TwoFactorAuthState copyWith({
    TwoFactorAuthModel? twoFactor,
    TwoFactorMethod? method,
    TwoFactorSetupStep? step,
    String? error,
    String? message,
    int? attemptsRemaining,
    int? resendCooldown,
    List<String>? backupCodes,
    int? remainingCount,
    List<TwoFactorDeviceTrustModel>? devices,
    Duration? lockoutDuration,
  }) {
    return const TwoFactorAuthLoading();
  }
}

/// Enabled state
class TwoFactorAuthEnabled extends TwoFactorAuthState {
  final TwoFactorAuthModel? twoFactor;
  final String status;

  const TwoFactorAuthEnabled({
    this.twoFactor,
    required this.status,
  });

  @override
  TwoFactorAuthState copyWith({
    TwoFactorAuthModel? twoFactor,
    TwoFactorMethod? method,
    TwoFactorSetupStep? step,
    String? error,
    String? message,
    int? attemptsRemaining,
    int? resendCooldown,
    List<String>? backupCodes,
    int? remainingCount,
    List<TwoFactorDeviceTrustModel>? devices,
    Duration? lockoutDuration,
  }) {
    return TwoFactorAuthEnabled(
      twoFactor: twoFactor ?? this.twoFactor,
      status: message ?? status,
    );
  }
}

/// Disabled state
class TwoFactorAuthDisabled extends TwoFactorAuthState {
  const TwoFactorAuthDisabled();

  @override
  TwoFactorAuthState copyWith({
    TwoFactorAuthModel? twoFactor,
    TwoFactorMethod? method,
    TwoFactorSetupStep? step,
    String? error,
    String? message,
    int? attemptsRemaining,
    int? resendCooldown,
    List<String>? backupCodes,
    int? remainingCount,
    List<TwoFactorDeviceTrustModel>? devices,
    Duration? lockoutDuration,
  }) {
    return const TwoFactorAuthDisabled();
  }
}

/// Setup in progress state
class TwoFactorAuthSetupInProgress extends TwoFactorAuthState {
  final TwoFactorMethod method;
  final TwoFactorAuthModel twoFactor;
  final TwoFactorSetupStep step;
  final String? error;
  final int? resendCooldown;

  const TwoFactorAuthSetupInProgress({
    required this.method,
    required this.twoFactor,
    required this.step,
    this.error,
    this.resendCooldown,
  });

  @override
  TwoFactorAuthState copyWith({
    TwoFactorAuthModel? twoFactor,
    TwoFactorMethod? method,
    TwoFactorSetupStep? step,
    String? error,
    String? message,
    int? attemptsRemaining,
    int? resendCooldown,
    List<String>? backupCodes,
    int? remainingCount,
    List<TwoFactorDeviceTrustModel>? devices,
    Duration? lockoutDuration,
  }) {
    return TwoFactorAuthSetupInProgress(
      method: method ?? this.method,
      twoFactor: twoFactor ?? this.twoFactor,
      step: step ?? this.step,
      error: error,
      resendCooldown: resendCooldown ?? this.resendCooldown,
    );
  }
}

/// Setup complete state
class TwoFactorAuthSetupComplete extends TwoFactorAuthState {
  final TwoFactorAuthModel twoFactor;
  final List<String> backupCodes;
  final TwoFactorSetupStep step;

  const TwoFactorAuthSetupComplete({
    required this.twoFactor,
    required this.backupCodes,
    required this.step,
  });

  @override
  TwoFactorAuthState copyWith({
    TwoFactorAuthModel? twoFactor,
    TwoFactorMethod? method,
    TwoFactorSetupStep? step,
    String? error,
    String? message,
    int? attemptsRemaining,
    int? resendCooldown,
    List<String>? backupCodes,
    int? remainingCount,
    List<TwoFactorDeviceTrustModel>? devices,
    Duration? lockoutDuration,
  }) {
    return TwoFactorAuthSetupComplete(
      twoFactor: twoFactor ?? this.twoFactor,
      backupCodes: backupCodes ?? this.backupCodes,
      step: step ?? this.step,
    );
  }
}

/// Verification in progress state
class TwoFactorAuthVerificationInProgress extends TwoFactorAuthState {
  final TwoFactorMethod method;
  final TwoFactorAuthModel twoFactor;
  final int attemptsRemaining;
  final String? error;

  const TwoFactorAuthVerificationInProgress({
    required this.method,
    required this.twoFactor,
    required this.attemptsRemaining,
    this.error,
  });

  @override
  TwoFactorAuthState copyWith({
    TwoFactorAuthModel? twoFactor,
    TwoFactorMethod? method,
    TwoFactorSetupStep? step,
    String? error,
    String? message,
    int? attemptsRemaining,
    int? resendCooldown,
    List<String>? backupCodes,
    int? remainingCount,
    List<TwoFactorDeviceTrustModel>? devices,
    Duration? lockoutDuration,
  }) {
    return TwoFactorAuthVerificationInProgress(
      method: method ?? this.method,
      twoFactor: twoFactor ?? this.twoFactor,
      attemptsRemaining: attemptsRemaining ?? this.attemptsRemaining,
      error: error,
    );
  }
}

/// Verification success state
class TwoFactorAuthVerificationSuccess extends TwoFactorAuthState {
  final TwoFactorMethod method;
  final String message;

  const TwoFactorAuthVerificationSuccess({
    required this.method,
    required this.message,
  });

  @override
  TwoFactorAuthState copyWith({
    TwoFactorAuthModel? twoFactor,
    TwoFactorMethod? method,
    TwoFactorSetupStep? step,
    String? error,
    String? message,
    int? attemptsRemaining,
    int? resendCooldown,
    List<String>? backupCodes,
    int? remainingCount,
    List<TwoFactorDeviceTrustModel>? devices,
    Duration? lockoutDuration,
  }) {
    return TwoFactorAuthVerificationSuccess(
      method: method ?? this.method,
      message: message ?? this.message,
    );
  }
}

/// Locked state
class TwoFactorAuthLocked extends TwoFactorAuthState {
  final Duration lockoutDuration;
  final String message;

  const TwoFactorAuthLocked({
    required this.lockoutDuration,
    required this.message,
  });

  @override
  TwoFactorAuthState copyWith({
    TwoFactorAuthModel? twoFactor,
    TwoFactorMethod? method,
    TwoFactorSetupStep? step,
    String? error,
    String? message,
    int? attemptsRemaining,
    int? resendCooldown,
    List<String>? backupCodes,
    int? remainingCount,
    List<TwoFactorDeviceTrustModel>? devices,
    Duration? lockoutDuration,
  }) {
    return TwoFactorAuthLocked(
      lockoutDuration: lockoutDuration ?? this.lockoutDuration,
      message: message ?? this.message,
    );
  }
}

/// Backup codes loaded state
class TwoFactorAuthBackupCodesLoaded extends TwoFactorAuthState {
  final List<String> backupCodes;
  final int remainingCount;
  final String? message;

  const TwoFactorAuthBackupCodesLoaded({
    required this.backupCodes,
    required this.remainingCount,
    this.message,
  });

  @override
  TwoFactorAuthState copyWith({
    TwoFactorAuthModel? twoFactor,
    TwoFactorMethod? method,
    TwoFactorSetupStep? step,
    String? error,
    String? message,
    int? attemptsRemaining,
    int? resendCooldown,
    List<String>? backupCodes,
    int? remainingCount,
    List<TwoFactorDeviceTrustModel>? devices,
    Duration? lockoutDuration,
  }) {
    return TwoFactorAuthBackupCodesLoaded(
      backupCodes: backupCodes ?? this.backupCodes,
      remainingCount: remainingCount ?? this.remainingCount,
      message: message,
    );
  }
}

/// Trusted devices loaded state
class TwoFactorAuthTrustedDevicesLoaded extends TwoFactorAuthState {
  final List<TwoFactorDeviceTrustModel> devices;

  const TwoFactorAuthTrustedDevicesLoaded({
    required this.devices,
  });

  @override
  TwoFactorAuthState copyWith({
    TwoFactorAuthModel? twoFactor,
    TwoFactorMethod? method,
    TwoFactorSetupStep? step,
    String? error,
    String? message,
    int? attemptsRemaining,
    int? resendCooldown,
    List<String>? backupCodes,
    int? remainingCount,
    List<TwoFactorDeviceTrustModel>? devices,
    Duration? lockoutDuration,
  }) {
    return TwoFactorAuthTrustedDevicesLoaded(
      devices: devices ?? this.devices,
    );
  }
}

/// Device trusted state
class TwoFactorAuthDeviceTrusted extends TwoFactorAuthState {
  final String deviceName;
  final String message;

  const TwoFactorAuthDeviceTrusted({
    required this.deviceName,
    required this.message,
  });

  @override
  TwoFactorAuthState copyWith({
    TwoFactorAuthModel? twoFactor,
    TwoFactorMethod? method,
    TwoFactorSetupStep? step,
    String? error,
    String? message,
    int? attemptsRemaining,
    int? resendCooldown,
    List<String>? backupCodes,
    int? remainingCount,
    List<TwoFactorDeviceTrustModel>? devices,
    Duration? lockoutDuration,
  }) {
    return TwoFactorAuthDeviceTrusted(
      deviceName: deviceName,
      message: message ?? this.message,
    );
  }
}

/// Device removed state
class TwoFactorAuthDeviceRemoved extends TwoFactorAuthState {
  final String message;

  const TwoFactorAuthDeviceRemoved({
    required this.message,
  });

  @override
  TwoFactorAuthState copyWith({
    TwoFactorAuthModel? twoFactor,
    TwoFactorMethod? method,
    TwoFactorSetupStep? step,
    String? error,
    String? message,
    int? attemptsRemaining,
    int? resendCooldown,
    List<String>? backupCodes,
    int? remainingCount,
    List<TwoFactorDeviceTrustModel>? devices,
    Duration? lockoutDuration,
  }) {
    return TwoFactorAuthDeviceRemoved(
      message: message ?? this.message,
    );
  }
}

/// Error state
class TwoFactorAuthError extends TwoFactorAuthState {
  final String message;

  const TwoFactorAuthError({required this.message});

  @override
  TwoFactorAuthState copyWith({
    TwoFactorAuthModel? twoFactor,
    TwoFactorMethod? method,
    TwoFactorSetupStep? step,
    String? error,
    String? message,
    int? attemptsRemaining,
    int? resendCooldown,
    List<String>? backupCodes,
    int? remainingCount,
    List<TwoFactorDeviceTrustModel>? devices,
    Duration? lockoutDuration,
  }) {
    return TwoFactorAuthError(message: message ?? this.message);
  }
}
