import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Session model representing an active user session
class SessionModel {
  final String id;
  final String userId;
  final String userEmail;
  final String userDisplayName;
  final String? userAvatarUrl;
  final String deviceId;
  final String deviceName;
  final String deviceType;
  final String platform;
  final String ipAddress;
  final String userAgent;
  final DateTime createdAt;
  final DateTime lastActiveAt;
  final DateTime? expiresAt;
  final DateTime? revokedAt;
  final bool isCurrent;
  final bool isTrusted;
  final Map<String, dynamic>? metadata;

  const SessionModel({
    required this.id,
    required this.userId,
    required this.userEmail,
    required this.userDisplayName,
    this.userAvatarUrl,
    required this.deviceId,
    required this.deviceName,
    required this.deviceType,
    required this.platform,
    required this.ipAddress,
    required this.userAgent,
    required this.createdAt,
    required this.lastActiveAt,
    this.expiresAt,
    this.revokedAt,
    this.isCurrent = false,
    this.isTrusted = false,
    this.metadata,
  });

  /// Create from Firestore document
  factory SessionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    return SessionModel(
      id: doc.id,
      userId: data['userId'] as String? ?? '',
      userEmail: data['userEmail'] as String? ?? '',
      userDisplayName: data['userDisplayName'] as String? ?? '',
      userAvatarUrl: data['userAvatarUrl'] as String?,
      deviceId: data['deviceId'] as String? ?? '',
      deviceName: data['deviceName'] as String? ?? 'Unknown',
      deviceType: data['deviceType'] as String? ?? 'mobile',
      platform: data['platform'] as String? ?? 'unknown',
      ipAddress: data['ipAddress'] as String? ?? '',
      userAgent: data['userAgent'] as String? ?? '',
      createdAt: data['createdAt'] != null
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      lastActiveAt: data['lastActiveAt'] != null
          ? (data['lastActiveAt'] as Timestamp).toDate()
          : DateTime.now(),
      expiresAt: data['expiresAt'] != null
          ? (data['expiresAt'] as Timestamp).toDate()
          : null,
      revokedAt: data['revokedAt'] != null
          ? (data['revokedAt'] as Timestamp).toDate()
          : null,
      isCurrent: data['isCurrent'] as bool? ?? false,
      isTrusted: data['isTrusted'] as bool? ?? false,
      metadata: data['metadata'] as Map<String, dynamic>?,
    );
  }

  /// Convert to Firestore document
  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'userEmail': userEmail,
      'userDisplayName': userDisplayName,
      'userAvatarUrl': userAvatarUrl,
      'deviceId': deviceId,
      'deviceName': deviceName,
      'deviceType': deviceType,
      'platform': platform,
      'ipAddress': ipAddress,
      'userAgent': userAgent,
      'createdAt': Timestamp.fromDate(createdAt),
      'lastActiveAt': Timestamp.fromDate(lastActiveAt),
      'expiresAt': expiresAt != null ? Timestamp.fromDate(expiresAt!) : null,
      'revokedAt': revokedAt != null ? Timestamp.fromDate(revokedAt!) : null,
      'isCurrent': isCurrent,
      'isTrusted': isTrusted,
      'metadata': metadata,
    };
  }

  /// Create current session from Firebase User
  factory SessionModel.fromFirebaseUser(
    User user, {
    String? userDisplayName,
    String? userAvatarUrl,
    String deviceId = 'unknown',
    String deviceName = 'Unknown Device',
    String deviceType = 'mobile',
    String platform = 'flutter',
    String ipAddress = '',
    String userAgent = '',
    bool isTrusted = false,
  }) {
    return SessionModel(
      id: '', // Will be set by Firestore
      userId: user.uid,
      userEmail: user.email ?? '',
      userDisplayName:
          userDisplayName ?? user.displayName ?? user.email ?? 'User',
      userAvatarUrl: userAvatarUrl ?? user.photoURL,
      deviceId: deviceId,
      deviceName: deviceName,
      deviceType: deviceType,
      platform: platform,
      ipAddress: ipAddress,
      userAgent: userAgent,
      createdAt: DateTime.now(),
      lastActiveAt: DateTime.now(),
      // Firebase Auth refresh-token lifetime is not exposed here. Avoid
      // inventing an expiry that could label a still-signed-in device expired.
      expiresAt: null,
      isCurrent: true,
      isTrusted: isTrusted,
    );
  }

  /// Copy with new values
  SessionModel copyWith({
    String? id,
    String? userId,
    String? userEmail,
    String? userDisplayName,
    String? userAvatarUrl,
    String? deviceId,
    String? deviceName,
    String? deviceType,
    String? platform,
    String? ipAddress,
    String? userAgent,
    DateTime? createdAt,
    DateTime? lastActiveAt,
    DateTime? expiresAt,
    DateTime? revokedAt,
    bool? isCurrent,
    bool? isTrusted,
    Map<String, dynamic>? metadata,
  }) {
    return SessionModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      userEmail: userEmail ?? this.userEmail,
      userDisplayName: userDisplayName ?? this.userDisplayName,
      userAvatarUrl: userAvatarUrl ?? this.userAvatarUrl,
      deviceId: deviceId ?? this.deviceId,
      deviceName: deviceName ?? this.deviceName,
      deviceType: deviceType ?? this.deviceType,
      platform: platform ?? this.platform,
      ipAddress: ipAddress ?? this.ipAddress,
      userAgent: userAgent ?? this.userAgent,
      createdAt: createdAt ?? this.createdAt,
      lastActiveAt: lastActiveAt ?? this.lastActiveAt,
      expiresAt: expiresAt ?? this.expiresAt,
      revokedAt: revokedAt ?? this.revokedAt,
      isCurrent: isCurrent ?? this.isCurrent,
      isTrusted: isTrusted ?? this.isTrusted,
      metadata: metadata ?? this.metadata,
    );
  }

  bool get isRevoked => revokedAt != null;

  bool isExpiredAt(DateTime now) =>
      expiresAt != null && !expiresAt!.isAfter(now);

  bool isActiveAt(DateTime now) => !isRevoked && !isExpiredAt(now);

  @override
  String toString() {
    return 'SessionModel(id: $id, userId: $userId, deviceName: $deviceName, isCurrent: $isCurrent)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SessionModel && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

/// Device type enum
enum DeviceType {
  mobile,
  tablet,
  desktop,
  web,
  unknown,
}

/// Platform enum
enum SessionPlatform {
  android,
  ios,
  web,
  windows,
  macos,
  linux,
  unknown,
}

/// Session status enum
enum SessionStatus {
  active,
  expired,
  revoked,
  invalid,
}

/// Session filter options
class SessionFilter {
  final bool showCurrentOnly;
  final bool showTrustedOnly;
  final bool showActiveOnly;
  final bool showExpired;
  final List<DeviceType>? deviceTypes;
  final DateTime? fromDate;
  final DateTime? toDate;

  const SessionFilter({
    this.showCurrentOnly = false,
    this.showTrustedOnly = false,
    this.showActiveOnly = true,
    this.showExpired = false,
    this.deviceTypes,
    this.fromDate,
    this.toDate,
  });

  SessionFilter copyWith({
    bool? showCurrentOnly,
    bool? showTrustedOnly,
    bool? showActiveOnly,
    bool? showExpired,
    List<DeviceType>? deviceTypes,
    DateTime? fromDate,
    DateTime? toDate,
  }) {
    return SessionFilter(
      showCurrentOnly: showCurrentOnly ?? this.showCurrentOnly,
      showTrustedOnly: showTrustedOnly ?? this.showTrustedOnly,
      showActiveOnly: showActiveOnly ?? this.showActiveOnly,
      showExpired: showExpired ?? this.showExpired,
      deviceTypes: deviceTypes ?? this.deviceTypes,
      fromDate: fromDate ?? this.fromDate,
      toDate: toDate ?? this.toDate,
    );
  }
}

/// Session sort options
enum SessionSortBy {
  createdAt,
  lastActiveAt,
  deviceName,
  platform,
}

/// Session statistics
class SessionStatistics {
  final int totalSessions;
  final int activeSessions;
  final int trustedSessions;
  final int expiredSessions;
  final List<DeviceTypeCount> deviceTypeCounts;
  final List<PlatformCount> platformCounts;
  final DateTime? newestSession;
  final DateTime? oldestActiveSession;

  const SessionStatistics({
    this.totalSessions = 0,
    this.activeSessions = 0,
    this.trustedSessions = 0,
    this.expiredSessions = 0,
    this.deviceTypeCounts = const [],
    this.platformCounts = const [],
    this.newestSession,
    this.oldestActiveSession,
  });

  factory SessionStatistics.fromSessions(List<SessionModel> sessions) {
    final now = DateTime.now();
    final activeSessions = sessions.where((s) => s.isActiveAt(now)).length;
    final trustedSessions =
        sessions.where((s) => s.isTrusted && s.isActiveAt(now)).length;
    final expiredSessions = sessions.where((s) => s.isExpiredAt(now)).length;

    // Count by device type
    final deviceTypeMap = <DeviceType, int>{};
    for (final session in sessions) {
      final type = _parseDeviceType(session.deviceType);
      deviceTypeMap[type] = (deviceTypeMap[type] ?? 0) + 1;
    }

    // Count by platform
    final platformMap = <SessionPlatform, int>{};
    for (final session in sessions) {
      final platform = _parsePlatform(session.platform);
      platformMap[platform] = (platformMap[platform] ?? 0) + 1;
    }

    // Find newest and oldest
    final sortedByDate = [...sessions]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final activeSorted = [...sessions.where((s) => s.isActiveAt(now))]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    return SessionStatistics(
      totalSessions: sessions.length,
      activeSessions: activeSessions,
      trustedSessions: trustedSessions,
      expiredSessions: expiredSessions,
      deviceTypeCounts: deviceTypeMap.entries
          .map((e) => DeviceTypeCount(type: e.key, count: e.value))
          .toList(),
      platformCounts: platformMap.entries
          .map((e) => PlatformCount(platform: e.key, count: e.value))
          .toList(),
      newestSession:
          sortedByDate.isNotEmpty ? sortedByDate.first.createdAt : null,
      oldestActiveSession:
          activeSorted.isNotEmpty ? activeSorted.first.createdAt : null,
    );
  }

  static DeviceType _parseDeviceType(String type) {
    return DeviceType.values.firstWhere(
      (e) => e.name == type,
      orElse: () => DeviceType.unknown,
    );
  }

  static SessionPlatform _parsePlatform(String platform) {
    return SessionPlatform.values.firstWhere(
      (e) => e.name == platform,
      orElse: () => SessionPlatform.unknown,
    );
  }
}

/// Device type count
class DeviceTypeCount {
  final DeviceType type;
  final int count;

  const DeviceTypeCount({required this.type, required this.count});
}

/// Platform count
class PlatformCount {
  final SessionPlatform platform;
  final int count;

  const PlatformCount({required this.platform, required this.count});
}

/// Extension for list sorting
extension SessionListSorting on List<SessionModel> {
  List<SessionModel> sortedBy(SessionSortBy sortBy, {bool descending = true}) {
    switch (sortBy) {
      case SessionSortBy.createdAt:
        return [...this]..sort((a, b) => descending
            ? b.createdAt.compareTo(a.createdAt)
            : a.createdAt.compareTo(b.createdAt));
      case SessionSortBy.lastActiveAt:
        return [...this]..sort((a, b) => descending
            ? b.lastActiveAt.compareTo(a.lastActiveAt)
            : a.lastActiveAt.compareTo(b.lastActiveAt));
      case SessionSortBy.deviceName:
        return [...this]..sort((a, b) => descending
            ? b.deviceName.compareTo(a.deviceName)
            : a.deviceName.compareTo(b.deviceName));
      case SessionSortBy.platform:
        return [...this]..sort((a, b) => descending
            ? b.platform.compareTo(a.platform)
            : a.platform.compareTo(b.platform));
    }
  }
}
