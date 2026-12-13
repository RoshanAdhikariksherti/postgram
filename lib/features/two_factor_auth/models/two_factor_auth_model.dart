import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Two-Factor Authentication Methods
enum TwoFactorMethod {
  /// Time-based One-Time Password (Google Authenticator, Authy, etc.)
  totp,

  /// SMS-based verification
  sms,

  /// Email-based verification
  email,

  /// Push notification (Firebase Cloud Messaging)
  push,

  /// Backup codes
  backupCodes,

  /// Biometric (Face ID, Touch ID, Fingerprint)
  biometric,

  /// Hardware security key (WebAuthn)
  securityKey,
}

/// Extension on TwoFactorMethod for display properties
extension TwoFactorMethodExtension on TwoFactorMethod {
  IconData get methodIcon {
    switch (this) {
      case TwoFactorMethod.totp:
        return Icons.smartphone;
      case TwoFactorMethod.sms:
        return Icons.sms;
      case TwoFactorMethod.email:
        return Icons.email;
      case TwoFactorMethod.push:
        return Icons.notifications;
      case TwoFactorMethod.backupCodes:
        return Icons.key;
      case TwoFactorMethod.biometric:
        return Icons.fingerprint;
      case TwoFactorMethod.securityKey:
        return Icons.security;
    }
  }

  String get methodDisplayName {
    switch (this) {
      case TwoFactorMethod.totp:
        return 'Authenticator App';
      case TwoFactorMethod.sms:
        return 'SMS';
      case TwoFactorMethod.email:
        return 'Email';
      case TwoFactorMethod.push:
        return 'Push Notification';
      case TwoFactorMethod.backupCodes:
        return 'Backup Codes';
      case TwoFactorMethod.biometric:
        return 'Biometric';
      case TwoFactorMethod.securityKey:
        return 'Security Key';
    }
  }

  String get methodDescription {
    switch (this) {
      case TwoFactorMethod.totp:
        return 'Use an authenticator app like Google Authenticator or Authy';
      case TwoFactorMethod.sms:
        return 'Receive verification codes via SMS text message';
      case TwoFactorMethod.email:
        return 'Receive verification codes via email';
      case TwoFactorMethod.push:
        return 'Receive push notifications for approval';
      case TwoFactorMethod.backupCodes:
        return 'Use one-time backup codes for access';
      case TwoFactorMethod.biometric:
        return 'Use Face ID, Touch ID, or fingerprint';
      case TwoFactorMethod.securityKey:
        return 'Use a hardware security key (WebAuthn)';
    }
  }
}

/// Two-Factor Authentication Status
enum TwoFactorStatus {
  /// 2FA is not set up
  disabled,

  /// 2FA is being set up
  settingUp,

  /// 2FA is enabled
  enabled,

  /// 2FA verification is pending
  pending,

  /// 2FA verification failed
  failed,

  /// 2FA is locked (too many failed attempts)
  locked,
}

/// Two-Factor Authentication Setup Step
enum TwoFactorSetupStep {
  /// Step 1: Choose 2FA method
  chooseMethod,

  /// Step 2: Scan QR code / Enter setup key
  scanQrCode,

  /// Step 3: Verify the setup
  verifySetup,

  /// Step 4: Save backup codes
  saveBackupCodes,

  /// Step 5: Complete setup
  complete,

  /// Step 6: Error
  error,
}

/// Two-Factor Verification Type
enum TwoFactorVerificationType {
  /// Login verification
  login,

  /// Sensitive action verification (e.g., password change)
  sensitiveAction,

  /// Account recovery verification
  recovery,

  /// Setup verification
  setup,

  /// Disable verification
  disable,
}

/// Backup Code Status
enum BackupCodeStatus {
  good,
  warning,
  critical,
}

/// Extension on BackupCodeStatus for display properties
extension BackupCodeStatusExtension on BackupCodeStatus {
  Color get color {
    switch (this) {
      case BackupCodeStatus.good:
        return Colors.green;
      case BackupCodeStatus.warning:
        return Colors.orange;
      case BackupCodeStatus.critical:
        return Colors.red;
    }
  }

  String get message {
    switch (this) {
      case BackupCodeStatus.good:
        return 'All backup codes available';
      case BackupCodeStatus.warning:
        return 'Few backup codes remaining';
      case BackupCodeStatus.critical:
        return 'No backup codes remaining - generate new ones';
    }
  }
}

/// Two-Factor Authentication Model
class TwoFactorAuthModel {
  final String userId;
  final TwoFactorMethod method;
  final TwoFactorStatus status;
  final String secretKey;
  final Object? backupCodes;
  final int? remainingBackupCodes;
  final DateTime? enabledAt;
  final DateTime? lastVerifiedAt;
  final int failedAttempts;
  final DateTime? lockedUntil;
  final String? phoneNumber;
  final String? email;
  final String? deviceInfo;
  final String? setupKey;
  final String? qrCodeUrl;

  TwoFactorAuthModel({
    required this.userId,
    required this.method,
    required this.status,
    this.secretKey = '',
    this.backupCodes,
    this.remainingBackupCodes,
    this.enabledAt,
    this.lastVerifiedAt,
    this.failedAttempts = 0,
    this.lockedUntil,
    this.phoneNumber,
    this.email,
    this.deviceInfo,
    this.setupKey,
    this.qrCodeUrl,
  });

  // Create from Firestore
  factory TwoFactorAuthModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TwoFactorAuthModel(
      userId: doc.id,
      method: TwoFactorMethod.values.firstWhere(
        (e) => e.name == data['method'],
        orElse: () => TwoFactorMethod.totp,
      ),
      status: TwoFactorStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => TwoFactorStatus.disabled,
      ),
      secretKey: data['secretKey'] ?? '',
      backupCodes: data['backupCodes'],
      remainingBackupCodes: (data['remainingBackupCodes'] as num?)?.toInt(),
      enabledAt: (data['enabledAt'] as Timestamp?)?.toDate(),
      lastVerifiedAt: (data['lastVerifiedAt'] as Timestamp?)?.toDate(),
      failedAttempts: data['failedAttempts'] ?? 0,
      lockedUntil: (data['lockedUntil'] as Timestamp?)?.toDate(),
      phoneNumber: data['phoneNumber'],
      email: data['email'],
      deviceInfo: data['deviceInfo'],
      setupKey: data['setupKey'],
      qrCodeUrl: data['qrCodeUrl'],
    );
  }

  // Convert to Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'method': method.name,
      'status': status.name,
      'secretKey': secretKey,
      'backupCodes': backupCodes,
      'remainingBackupCodes': remainingBackupCodes,
      'enabledAt': enabledAt != null ? Timestamp.fromDate(enabledAt!) : null,
      'lastVerifiedAt':
          lastVerifiedAt != null ? Timestamp.fromDate(lastVerifiedAt!) : null,
      'failedAttempts': failedAttempts,
      'lockedUntil':
          lockedUntil != null ? Timestamp.fromDate(lockedUntil!) : null,
      'phoneNumber': phoneNumber,
      'email': email,
      'deviceInfo': deviceInfo,
      'setupKey': setupKey,
      'qrCodeUrl': qrCodeUrl,
    };
  }

  // Copy with new values
  TwoFactorAuthModel copyWith({
    String? userId,
    TwoFactorMethod? method,
    TwoFactorStatus? status,
    String? secretKey,
    Object? backupCodes,
    int? remainingBackupCodes,
    DateTime? enabledAt,
    DateTime? lastVerifiedAt,
    int? failedAttempts,
    DateTime? lockedUntil,
    String? phoneNumber,
    String? email,
    String? deviceInfo,
    String? setupKey,
    String? qrCodeUrl,
  }) {
    return TwoFactorAuthModel(
      userId: userId ?? this.userId,
      method: method ?? this.method,
      status: status ?? this.status,
      secretKey: secretKey ?? this.secretKey,
      backupCodes: backupCodes ?? this.backupCodes,
      remainingBackupCodes: remainingBackupCodes ?? this.remainingBackupCodes,
      enabledAt: enabledAt ?? this.enabledAt,
      lastVerifiedAt: lastVerifiedAt ?? this.lastVerifiedAt,
      failedAttempts: failedAttempts ?? this.failedAttempts,
      lockedUntil: lockedUntil ?? this.lockedUntil,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      email: email ?? this.email,
      deviceInfo: deviceInfo ?? this.deviceInfo,
      setupKey: setupKey ?? this.setupKey,
      qrCodeUrl: qrCodeUrl ?? this.qrCodeUrl,
    );
  }

  // Check if 2FA is enabled
  bool get isEnabled => status == TwoFactorStatus.enabled;
  bool get enabled => isEnabled;

  // Check if 2FA is locked
  bool get isLocked =>
      (status == TwoFactorStatus.locked &&
          (lockedUntil == null || DateTime.now().isBefore(lockedUntil!))) ||
      (lockedUntil != null && DateTime.now().isBefore(lockedUntil!));

  // Check if 2FA is set up
  bool get isSetUp =>
      secretKey.isNotEmpty && status != TwoFactorStatus.disabled;

  // Get method display name
  String get methodDisplayName {
    switch (method) {
      case TwoFactorMethod.totp:
        return 'Authenticator App';
      case TwoFactorMethod.sms:
        return 'SMS';
      case TwoFactorMethod.email:
        return 'Email';
      case TwoFactorMethod.push:
        return 'Push Notification';
      case TwoFactorMethod.backupCodes:
        return 'Backup Codes';
      case TwoFactorMethod.biometric:
        return 'Biometric';
      case TwoFactorMethod.securityKey:
        return 'Security Key';
    }
  }

  // Get method icon
  IconData get methodIcon {
    switch (method) {
      case TwoFactorMethod.totp:
        return Icons.smartphone;
      case TwoFactorMethod.sms:
        return Icons.sms;
      case TwoFactorMethod.email:
        return Icons.email;
      case TwoFactorMethod.push:
        return Icons.notifications;
      case TwoFactorMethod.backupCodes:
        return Icons.key;
      case TwoFactorMethod.biometric:
        return Icons.fingerprint;
      case TwoFactorMethod.securityKey:
        return Icons.security;
    }
  }

  // Get method description
  String get methodDescription {
    switch (method) {
      case TwoFactorMethod.totp:
        return 'Use an authenticator app like Google Authenticator or Authy';
      case TwoFactorMethod.sms:
        return 'Receive a verification code via SMS';
      case TwoFactorMethod.email:
        return 'Receive a verification code via email';
      case TwoFactorMethod.push:
        return 'Receive a push notification on your trusted device';
      case TwoFactorMethod.backupCodes:
        return 'Use one-time backup codes';
      case TwoFactorMethod.biometric:
        return 'Use biometric authentication (Face ID, Touch ID, Fingerprint)';
      case TwoFactorMethod.securityKey:
        return 'Use a hardware security key';
    }
  }

  // Parse backup codes
  List<String> get backupCodesList {
    final value = backupCodes;
    if (value is! String) return [];
    return value.split(',').where((code) => code.isNotEmpty).toList();
  }

  int get backupCodeCount {
    final value = backupCodes;
    if (value is num) return value.toInt();
    return backupCodesList.length;
  }

  int get remainingBackupCodeCount => remainingBackupCodes ?? backupCodeCount;

  // Check if backup codes are available
  bool get hasBackupCodes => remainingBackupCodeCount > 0;

  @override
  String toString() {
    return 'TwoFactorAuthModel(userId: $userId, method: $method, status: $status)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TwoFactorAuthModel && other.userId == userId;
  }

  @override
  int get hashCode => userId.hashCode;
}

/// Two-Factor Verification Model
class TwoFactorVerificationModel {
  final String verificationId;
  final String userId;
  final TwoFactorMethod method;
  final TwoFactorVerificationType type;
  final String code;
  final String? token;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final int attempts;
  final bool isVerified;

  TwoFactorVerificationModel({
    required this.verificationId,
    required this.userId,
    required this.method,
    required this.type,
    required this.code,
    this.token,
    required this.createdAt,
    this.expiresAt,
    this.attempts = 0,
    this.isVerified = false,
  });

  // Create from Firestore
  factory TwoFactorVerificationModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TwoFactorVerificationModel(
      verificationId: doc.id,
      userId: data['userId'] ?? '',
      method: TwoFactorMethod.values.firstWhere(
        (e) => e.name == data['method'],
        orElse: () => TwoFactorMethod.totp,
      ),
      type: TwoFactorVerificationType.values.firstWhere(
        (e) => e.name == data['type'],
        orElse: () => TwoFactorVerificationType.login,
      ),
      code: data['code'] ?? '',
      token: data['token'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      expiresAt: (data['expiresAt'] as Timestamp?)?.toDate(),
      attempts: data['attempts'] ?? 0,
      isVerified: data['isVerified'] ?? false,
    );
  }

  // Convert to Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'method': method.name,
      'type': type.name,
      'code': code,
      'token': token,
      'createdAt': Timestamp.fromDate(createdAt),
      'expiresAt': expiresAt != null ? Timestamp.fromDate(expiresAt!) : null,
      'attempts': attempts,
      'isVerified': isVerified,
    };
  }

  // Copy with new values
  TwoFactorVerificationModel copyWith({
    String? verificationId,
    String? userId,
    TwoFactorMethod? method,
    TwoFactorVerificationType? type,
    String? code,
    String? token,
    DateTime? createdAt,
    DateTime? expiresAt,
    int? attempts,
    bool? isVerified,
  }) {
    return TwoFactorVerificationModel(
      verificationId: verificationId ?? this.verificationId,
      userId: userId ?? this.userId,
      method: method ?? this.method,
      type: type ?? this.type,
      code: code ?? this.code,
      token: token ?? this.token,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      attempts: attempts ?? this.attempts,
      isVerified: isVerified ?? this.isVerified,
    );
  }

  // Check if expired
  bool get isExpired => expiresAt != null && DateTime.now().isAfter(expiresAt!);

  // Check if verification is valid
  bool get isValid => !isExpired && !isVerified;

  @override
  String toString() {
    return 'TwoFactorVerificationModel(verificationId: $verificationId, userId: $userId, method: $method)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TwoFactorVerificationModel &&
        other.verificationId == verificationId;
  }

  @override
  int get hashCode => verificationId.hashCode;
}

/// Two-Factor Backup Code Model
class TwoFactorBackupCodeModel {
  final String id;
  final String userId;
  final String code;
  final DateTime createdAt;
  final DateTime? usedAt;
  final bool isUsed;

  TwoFactorBackupCodeModel({
    required this.id,
    required this.userId,
    required this.code,
    required this.createdAt,
    this.usedAt,
    this.isUsed = false,
  });

  // Create from Firestore
  factory TwoFactorBackupCodeModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TwoFactorBackupCodeModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      code: data['code'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      usedAt: (data['usedAt'] as Timestamp?)?.toDate(),
      isUsed: data['isUsed'] ?? false,
    );
  }

  // Convert to Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'code': code,
      'createdAt': Timestamp.fromDate(createdAt),
      'usedAt': usedAt != null ? Timestamp.fromDate(usedAt!) : null,
      'isUsed': isUsed,
    };
  }

  // Copy with new values
  TwoFactorBackupCodeModel copyWith({
    String? id,
    String? userId,
    String? code,
    DateTime? createdAt,
    DateTime? usedAt,
    bool? isUsed,
  }) {
    return TwoFactorBackupCodeModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      code: code ?? this.code,
      createdAt: createdAt ?? this.createdAt,
      usedAt: usedAt ?? this.usedAt,
      isUsed: isUsed ?? this.isUsed,
    );
  }

  // Mark as used
  TwoFactorBackupCodeModel markAsUsed() {
    return copyWith(
      usedAt: DateTime.now(),
      isUsed: true,
    );
  }

  @override
  String toString() {
    return 'TwoFactorBackupCodeModel(id: $id, userId: $userId, isUsed: $isUsed)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TwoFactorBackupCodeModel && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

/// Two-Factor Configuration Model
class TwoFactorConfiguration {
  final String id;
  final bool requireForLogin;
  final bool requireForSensitiveActions;
  final bool allowRememberDevice;
  final int maxFailedAttempts;
  final Duration lockoutDuration;
  final Duration codeExpiration;
  final Duration backupCodesExpiration;
  final int backupCodesCount;
  final List<TwoFactorMethod> enabledMethods;
  final List<TwoFactorMethod> defaultMethods;

  TwoFactorConfiguration({
    required this.id,
    this.requireForLogin = false,
    this.requireForSensitiveActions = true,
    this.allowRememberDevice = true,
    this.maxFailedAttempts = 5,
    this.lockoutDuration = const Duration(minutes: 30),
    this.codeExpiration = const Duration(minutes: 5),
    this.backupCodesExpiration = const Duration(days: 365),
    this.backupCodesCount = 10,
    this.enabledMethods = const [],
    this.defaultMethods = const [],
  });

  // Default configuration
  factory TwoFactorConfiguration.defaultConfig() {
    return TwoFactorConfiguration(
      id: 'default',
      requireForLogin: false,
      requireForSensitiveActions: true,
      allowRememberDevice: true,
      maxFailedAttempts: 5,
      lockoutDuration: const Duration(minutes: 30),
      codeExpiration: const Duration(minutes: 5),
      backupCodesExpiration: const Duration(days: 365),
      backupCodesCount: 10,
      enabledMethods: [
        TwoFactorMethod.totp,
        TwoFactorMethod.backupCodes,
      ],
      defaultMethods: [
        TwoFactorMethod.totp,
        TwoFactorMethod.backupCodes,
      ],
    );
  }

  // Get default methods
  List<TwoFactorMethod> getDefaultMethods() {
    return defaultMethods.isNotEmpty ? defaultMethods : enabledMethods;
  }

  // Check if method is enabled
  bool isMethodEnabled(TwoFactorMethod method) {
    return enabledMethods.contains(method);
  }

  // Copy with new values
  TwoFactorConfiguration copyWith({
    String? id,
    bool? requireForLogin,
    bool? requireForSensitiveActions,
    bool? allowRememberDevice,
    int? maxFailedAttempts,
    Duration? lockoutDuration,
    Duration? codeExpiration,
    Duration? backupCodesExpiration,
    int? backupCodesCount,
    List<TwoFactorMethod>? enabledMethods,
    List<TwoFactorMethod>? defaultMethods,
  }) {
    return TwoFactorConfiguration(
      id: id ?? this.id,
      requireForLogin: requireForLogin ?? this.requireForLogin,
      requireForSensitiveActions:
          requireForSensitiveActions ?? this.requireForSensitiveActions,
      allowRememberDevice: allowRememberDevice ?? this.allowRememberDevice,
      maxFailedAttempts: maxFailedAttempts ?? this.maxFailedAttempts,
      lockoutDuration: lockoutDuration ?? this.lockoutDuration,
      codeExpiration: codeExpiration ?? this.codeExpiration,
      backupCodesExpiration:
          backupCodesExpiration ?? this.backupCodesExpiration,
      backupCodesCount: backupCodesCount ?? this.backupCodesCount,
      enabledMethods: enabledMethods ?? this.enabledMethods,
      defaultMethods: defaultMethods ?? this.defaultMethods,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TwoFactorConfiguration && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

/// Two-Factor Device Trust Model
class TwoFactorDeviceTrustModel {
  final String id;
  final String userId;
  final String deviceId;
  final String? deviceName;
  final String? deviceType;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final bool isTrusted;

  TwoFactorDeviceTrustModel({
    required this.id,
    required this.userId,
    required this.deviceId,
    this.deviceName,
    this.deviceType,
    required this.createdAt,
    this.expiresAt,
    this.isTrusted = true,
  });

  // Create from Firestore
  factory TwoFactorDeviceTrustModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TwoFactorDeviceTrustModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      deviceId: data['deviceId'] ?? '',
      deviceName: data['deviceName'],
      deviceType: data['deviceType'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      expiresAt: (data['expiresAt'] as Timestamp?)?.toDate(),
      isTrusted: data['isTrusted'] ?? false,
    );
  }

  // Convert to Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'deviceId': deviceId,
      'deviceName': deviceName,
      'deviceType': deviceType,
      'createdAt': Timestamp.fromDate(createdAt),
      'expiresAt': expiresAt != null ? Timestamp.fromDate(expiresAt!) : null,
      'isTrusted': isTrusted,
    };
  }

  // Check if expired
  bool get isExpired => expiresAt != null && DateTime.now().isAfter(expiresAt!);

  // Check if valid
  bool get isValid => !isExpired && isTrusted;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TwoFactorDeviceTrustModel && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
