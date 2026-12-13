import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/features/sessions_management/models/session_model.dart';
import 'package:postgram/features/sessions_management/repositories/sessions_repository.dart';

/// Service for managing user sessions
class SessionsService {
  final SessionsRepository _repository;
  final FirebaseAuth _auth;

  Timer? _activityTimer;
  Timer? _trustTimer;

  SessionsService({
    SessionsRepository? repository,
    FirebaseAuth? auth,
  })  : _repository = repository ?? SessionsRepository(),
        _auth = auth ?? FirebaseAuth.instance {
    _setupActivityTracking();
  }

  /// Setup activity tracking for current session
  void _setupActivityTracking() {
    // Update session activity every 5 minutes
    _activityTimer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => _updateCurrentSessionActivity(),
    );
  }

  /// Cleanup timers
  void dispose() {
    _activityTimer?.cancel();
    _trustTimer?.cancel();
  }

  /// Create a new session
  Future<SessionModel> createSession({
    required String userId,
    required String userEmail,
    String? userDisplayName,
    String? userAvatarUrl,
    String deviceId = 'unknown',
    String deviceName = 'Unknown Device',
    String deviceType = 'mobile',
    String platform = 'flutter',
    String ipAddress = '',
    String userAgent = '',
    bool isTrusted = false,
    Map<String, dynamic>? metadata,
  }) async {
    final session = SessionModel.fromFirebaseUser(
      _auth.currentUser!,
      userDisplayName: userDisplayName,
      userAvatarUrl: userAvatarUrl,
      deviceId: deviceId,
      deviceName: deviceName,
      deviceType: deviceType,
      platform: platform,
      ipAddress: ipAddress,
      userAgent: userAgent,
      isTrusted: isTrusted,
    ).copyWith(
      metadata: metadata,
    );

    return _repository.createSession(session);
  }

  /// Get all sessions
  Future<List<SessionModel>> getAllSessions() async {
    return _repository.getAllSessions();
  }

  /// Get current session
  Future<SessionModel?> getCurrentSession() async {
    return _repository.getCurrentSession();
  }

  /// Get session by ID
  Future<SessionModel?> getSessionById(String sessionId) async {
    return _repository.getSessionById(sessionId);
  }

  Future<void> updateSession(SessionModel session) =>
      _repository.updateSession(session);

  /// Update session activity for current session
  Future<void> _updateCurrentSessionActivity() async {
    try {
      final currentSession = await _repository.getCurrentSession();
      if (currentSession != null) {
        await _repository.updateSessionActivity(currentSession.id);
      }
    } catch (e) {
      // Silently handle activity update errors
    }
  }

  /// Mark a session as current
  Future<void> markSessionAsCurrent(String sessionId) async {
    await _repository.markAsCurrent(sessionId);
  }

  /// Trust the current device
  Future<void> trustCurrentDevice({Duration? trustDuration}) async {
    final currentSession = await _repository.getCurrentSession();
    if (currentSession != null) {
      await _repository.trustDevice(currentSession.id, trusted: true);

      // Setup trust timer if duration is specified
      if (trustDuration != null) {
        _trustTimer?.cancel();
        _trustTimer = Timer(trustDuration, () {
          _repository.trustDevice(currentSession.id, trusted: false);
        });
      }
    }
  }

  /// Update the metadata trust flag for the selected record.
  Future<void> trustDevice(String sessionId, {bool trusted = true}) async {
    await _repository.trustDevice(sessionId, trusted: trusted);
  }

  /// Revoke a session
  Future<void> revokeSession(String sessionId) async {
    await _repository.revokeSession(sessionId);
  }

  /// Revoke all other sessions
  Future<void> revokeAllOtherSessions(String excludeSessionId) async {
    await _repository.revokeAllOtherSessions(excludeSessionId);
  }

  /// Revoke all sessions
  Future<void> revokeAllSessions() async {
    await _repository.revokeAllSessions();
  }

  /// Delete a session permanently
  Future<void> deleteSession(String sessionId) async {
    await _repository.deleteSession(sessionId);
  }

  /// Get sessions by filter
  Future<List<SessionModel>> getSessionsByFilter(SessionFilter filter) async {
    return _repository.getSessionsByFilter(filter);
  }

  /// Get active sessions (not expired)
  Future<List<SessionModel>> getActiveSessions() async {
    const filter = SessionFilter(showActiveOnly: true);
    return _repository.getSessionsByFilter(filter);
  }

  /// Get expired sessions
  Future<List<SessionModel>> getExpiredSessions() async {
    const filter = SessionFilter(showActiveOnly: false, showExpired: true);
    return _repository.getSessionsByFilter(filter);
  }

  Future<int> deleteExpiredSessions() => _repository.deleteExpiredSessions();

  /// Get trusted sessions
  Future<List<SessionModel>> getTrustedSessions() async {
    const filter = SessionFilter(showTrustedOnly: true);
    return _repository.getSessionsByFilter(filter);
  }

  /// Get sessions by device type
  Future<List<SessionModel>> getSessionsByDeviceType(DeviceType type) async {
    final filter = SessionFilter(
      deviceTypes: [type],
      showActiveOnly: true,
    );
    return _repository.getSessionsByFilter(filter);
  }

  /// Get session statistics
  Future<SessionStatistics> getSessionStatistics() async {
    return _repository.getSessionStatistics();
  }

  /// Check if 2FA is required for login (no trusted sessions)
  Future<bool> isTwoFactorRequired() async {
    final trustedSessions = await getTrustedSessions();
    final currentSession = await getCurrentSession();

    // If there's a current session and it's trusted, 2FA is not required
    if (currentSession != null && currentSession.isTrusted) {
      return false;
    }

    // If there are other trusted sessions, 2FA might not be required
    // This depends on your application logic
    return trustedSessions.isEmpty;
  }

  /// Check if this is the only active session
  Future<bool> isOnlyActiveSession(String sessionId) async {
    final allSessions = await getActiveSessions();
    return allSessions.length <= 1 ||
        (allSessions.length == 1 && allSessions.first.id == sessionId);
  }

  /// Get devices where user is logged in
  Future<List<SessionDevice>> getActiveDevices() async {
    final activeSessions = await getActiveSessions();

    // Group by device ID
    final deviceMap = <String, SessionDevice>{};

    for (final session in activeSessions) {
      if (!deviceMap.containsKey(session.deviceId)) {
        deviceMap[session.deviceId] = SessionDevice.fromSession(session);
      } else {
        final existing = deviceMap[session.deviceId]!;
        deviceMap[session.deviceId] = SessionDevice(
          deviceId: existing.deviceId,
          deviceName: existing.deviceName,
          deviceType: existing.deviceType,
          platform: existing.platform,
          sessionCount: existing.sessionCount + 1,
          lastActiveAt: existing.lastActiveAt,
          isCurrent: existing.isCurrent,
          isTrusted: existing.isTrusted,
        );
      }
    }

    return deviceMap.values.toList();
  }

  /// Sign out from a specific device
  Future<void> signOutFromDevice(String deviceId) async {
    final sessions = await getAllSessions();

    for (final session in sessions) {
      if (session.deviceId == deviceId) {
        await _repository.revokeSession(session.id);
      }
    }
  }

  /// Sign out from all devices except current
  Future<void> signOutFromAllOtherDevices() async {
    final currentSession = await getCurrentSession();
    if (currentSession != null) {
      await _repository.revokeAllOtherSessions(currentSession.id);
    }
  }

  /// Sign out from all devices
  Future<void> signOutFromAllDevices() async {
    await _repository.revokeAllSessions();
  }

  /// Subscribe to session changes
  Stream<List<SessionModel>> subscribeToSessions() {
    return _repository.subscribeToSessions();
  }

  /// Subscribe to current session changes
  Stream<SessionModel?> subscribeToCurrentSession() {
    return _repository.subscribeToCurrentSession();
  }

  /// Subscribe to active sessions
  Stream<List<SessionModel>> subscribeToActiveSessions() {
    // Note: For real-time filtering, you might need to implement custom logic
    return _repository.subscribeToSessions().map((sessions) {
      final now = DateTime.now();
      return sessions
          .where((s) => s.expiresAt == null || s.expiresAt!.isAfter(now))
          .toList();
    });
  }
}

/// Device information for active sessions
class SessionDevice {
  final String deviceId;
  final String deviceName;
  final String deviceType;
  final String platform;
  final int sessionCount;
  final DateTime lastActiveAt;
  final bool isCurrent;
  final bool isTrusted;

  const SessionDevice({
    required this.deviceId,
    required this.deviceName,
    required this.deviceType,
    required this.platform,
    required this.sessionCount,
    required this.lastActiveAt,
    required this.isCurrent,
    required this.isTrusted,
  });

  factory SessionDevice.fromSession(SessionModel session) {
    return SessionDevice(
      deviceId: session.deviceId,
      deviceName: session.deviceName,
      deviceType: session.deviceType,
      platform: session.platform,
      sessionCount: 1,
      lastActiveAt: session.lastActiveAt,
      isCurrent: session.isCurrent,
      isTrusted: session.isTrusted,
    );
  }
}
