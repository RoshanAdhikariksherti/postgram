import 'dart:async';
import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:postgram/features/sessions_management/models/session_model.dart';
import 'package:postgram/features/sessions_management/services/sessions_service.dart';

part 'sessions_state.dart';

/// Cubit for managing sessions state
class SessionsCubit extends Cubit<SessionsState> {
  final SessionsService _service;
  StreamSubscription<List<SessionModel>>? _sessionsSubscription;

  SessionsCubit({
    SessionsService? service,
  })  : _service = service ?? SessionsService(),
        super(SessionsInitial()) {
    _initialize();
  }

  @override
  Future<void> close() {
    _sessionsSubscription?.cancel();
    _service.dispose();
    return super.close();
  }

  /// Initialize the cubit
  Future<void> _initialize() async {
    try {
      // Load initial sessions
      final sessions = await _service.getAllSessions();
      final currentSession = await _service.getCurrentSession();

      emit(SessionsLoaded(
        sessions: sessions,
        currentSession: currentSession,
      ));

      // Subscribe to real-time updates
      _sessionsSubscription?.cancel();
      _sessionsSubscription = _service.subscribeToSessions().listen((sessions) {
        emit(SessionsLoaded(
          sessions: sessions,
          currentSession: currentSession, // Will be updated separately
        ));
      });
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to initialize sessions: $e',
        type: SessionsErrorType.initializeFailed,
      ));
    }
  }

  /// Load all sessions
  Future<void> loadAllSessions() async {
    try {
      emit(SessionsLoading());

      final sessions = await _service.getAllSessions();
      final currentSession = await _service.getCurrentSession();
      final statistics = await _service.getSessionStatistics();

      emit(SessionsLoaded(
        sessions: sessions,
        currentSession: currentSession,
        statistics: statistics,
      ));
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to load sessions: $e',
        type: SessionsErrorType.loadFailed,
      ));
    }
  }

  /// Load active sessions
  Future<void> loadActiveSessions() async {
    try {
      emit(SessionsLoading());

      final sessions = await _service.getActiveSessions();
      final currentSession = await _service.getCurrentSession();
      final statistics = await _service.getSessionStatistics();

      emit(SessionsLoaded(
        sessions: sessions,
        currentSession: currentSession,
        statistics: statistics,
        filter: const SessionFilter(showActiveOnly: true),
      ));
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to load active sessions: $e',
        type: SessionsErrorType.loadFailed,
      ));
    }
  }

  /// Load trusted sessions
  Future<void> loadTrustedSessions() async {
    try {
      emit(SessionsLoading());

      final sessions = await _service.getTrustedSessions();
      final currentSession = await _service.getCurrentSession();

      emit(SessionsLoaded(
        sessions: sessions,
        currentSession: currentSession,
        filter: const SessionFilter(showTrustedOnly: true),
      ));
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to load trusted sessions: $e',
        type: SessionsErrorType.loadFailed,
      ));
    }
  }

  /// Load sessions by filter
  Future<void> loadSessionsByFilter(SessionFilter filter) async {
    try {
      emit(SessionsLoading());

      final sessions = await _service.getSessionsByFilter(filter);
      final currentSession = await _service.getCurrentSession();
      final statistics = await _service.getSessionStatistics();

      emit(SessionsLoaded(
        sessions: sessions,
        currentSession: currentSession,
        statistics: statistics,
        filter: filter,
      ));
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to load filtered sessions: $e',
        type: SessionsErrorType.loadFailed,
      ));
    }
  }

  /// Refresh sessions
  Future<void> refresh() async {
    await loadAllSessions();
  }

  /// Get current session
  Future<SessionModel?> getCurrentSession() async {
    try {
      return await _service.getCurrentSession();
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to get current session: $e',
        type: SessionsErrorType.currentSessionFailed,
      ));
      return null;
    }
  }

  /// Create a new session
  Future<SessionModel?> createSession({
    required String userId,
    required String userEmail,
    String deviceId = 'unknown',
    String deviceName = 'Unknown Device',
    String deviceType = 'mobile',
    String platform = 'flutter',
    bool isTrusted = false,
  }) async {
    try {
      emit(SessionsLoading());

      final session = await _service.createSession(
        userId: userId,
        userEmail: userEmail,
        deviceId: deviceId,
        deviceName: deviceName,
        deviceType: deviceType,
        platform: platform,
        isTrusted: isTrusted,
      );

      // Mark as current
      await _service.markSessionAsCurrent(session.id);

      // Reload sessions
      await loadAllSessions();

      return session;
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to create session: $e',
        type: SessionsErrorType.createFailed,
      ));
      return null;
    }
  }

  /// Mark a session as current
  Future<void> markAsCurrent(String sessionId) async {
    try {
      emit(SessionsLoading());

      await _service.markSessionAsCurrent(sessionId);

      final currentSession = await _service.getCurrentSession();
      final sessions = await _service.getAllSessions();

      emit(SessionsLoaded(
        sessions: sessions,
        currentSession: currentSession,
      ));
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to mark session as current: $e',
        type: SessionsErrorType.updateFailed,
      ));
    }
  }

  /// Trust a device
  Future<void> trustDevice(String sessionId, {bool trusted = true}) async {
    try {
      emit(SessionsLoading());

      await _service.trustDevice(sessionId, trusted: trusted);

      final sessions = await _service.getAllSessions();
      final currentSession = await _service.getCurrentSession();

      emit(SessionsLoaded(
        sessions: sessions,
        currentSession: currentSession,
      ));
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to trust device: $e',
        type: SessionsErrorType.updateFailed,
      ));
    }
  }

  Future<void> updateSession(SessionModel session) async {
    try {
      await _service.updateSession(session);
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to update session record: $e',
        type: SessionsErrorType.updateFailed,
      ));
      rethrow;
    }
  }

  /// Revoke a session
  Future<void> revokeSession(String sessionId) async {
    try {
      emit(SessionsLoading());

      await _service.revokeSession(sessionId);

      // If we revoked the current session, sign out
      final currentSession = await _service.getCurrentSession();
      if (currentSession?.id == sessionId) {
        emit(SessionsSignOutRequired());
        return;
      }

      final sessions = await _service.getAllSessions();

      emit(SessionsLoaded(
        sessions: sessions,
        currentSession: currentSession,
      ));
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to revoke session: $e',
        type: SessionsErrorType.revokeFailed,
      ));
    }
  }

  /// Revoke all other sessions
  Future<void> revokeAllOtherSessions(String excludeSessionId) async {
    try {
      emit(SessionsLoading());

      await _service.revokeAllOtherSessions(excludeSessionId);

      final sessions = await _service.getAllSessions();
      final currentSession = await _service.getCurrentSession();

      emit(SessionsLoaded(
        sessions: sessions,
        currentSession: currentSession,
      ));
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to revoke other sessions: $e',
        type: SessionsErrorType.revokeFailed,
      ));
    }
  }

  /// Revoke all sessions
  Future<void> revokeAllSessions() async {
    try {
      emit(SessionsLoading());

      await _service.revokeAllSessions();

      emit(SessionsSignOutRequired());
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to revoke all sessions: $e',
        type: SessionsErrorType.revokeFailed,
      ));
    }
  }

  /// Delete a session permanently
  Future<void> deleteSession(String sessionId) async {
    try {
      emit(SessionsLoading());

      await _service.deleteSession(sessionId);

      // If we deleted the current session, sign out
      final currentSession = await _service.getCurrentSession();
      if (currentSession?.id == sessionId) {
        emit(SessionsSignOutRequired());
        return;
      }

      final sessions = await _service.getAllSessions();

      emit(SessionsLoaded(
        sessions: sessions,
        currentSession: currentSession,
      ));
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to delete session: $e',
        type: SessionsErrorType.deleteFailed,
      ));
    }
  }

  /// Sign out from a device
  Future<void> signOutFromDevice(String deviceId) async {
    try {
      emit(SessionsLoading());

      await _service.signOutFromDevice(deviceId);

      final sessions = await _service.getAllSessions();
      final currentSession = await _service.getCurrentSession();

      emit(SessionsLoaded(
        sessions: sessions,
        currentSession: currentSession,
      ));
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to sign out from device: $e',
        type: SessionsErrorType.signOutFailed,
      ));
    }
  }

  /// Sign out from all other devices
  Future<void> signOutFromAllOtherDevices() async {
    try {
      emit(SessionsLoading());

      await _service.signOutFromAllOtherDevices();

      final sessions = await _service.getAllSessions();
      final currentSession = await _service.getCurrentSession();

      emit(SessionsLoaded(
        sessions: sessions,
        currentSession: currentSession,
      ));
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to sign out from other devices: $e',
        type: SessionsErrorType.signOutFailed,
      ));
    }
  }

  /// Sign out from all devices
  Future<void> signOutFromAllDevices() async {
    try {
      emit(SessionsLoading());

      await _service.signOutFromAllDevices();

      emit(SessionsSignOutRequired());
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to sign out from all devices: $e',
        type: SessionsErrorType.signOutFailed,
      ));
    }
  }

  /// Fetch all sessions without mutating cubit state.
  Future<List<SessionModel>> getAllSessions() => _service.getAllSessions();

  /// Get session statistics
  Future<SessionStatistics> getStatistics() async {
    try {
      return await _service.getSessionStatistics();
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to get statistics: $e',
        type: SessionsErrorType.statisticsFailed,
      ));
      return const SessionStatistics();
    }
  }

  /// Get active devices
  Future<List<SessionDevice>> getActiveDevices() async {
    try {
      return await _service.getActiveDevices();
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to get active devices: $e',
        type: SessionsErrorType.devicesFailed,
      ));
      return [];
    }
  }

  /// Check if 2FA is required
  Future<bool> isTwoFactorRequired() async {
    try {
      return await _service.isTwoFactorRequired();
    } catch (e) {
      emit(SessionsError(
        message: 'Failed to check 2FA requirement: $e',
        type: SessionsErrorType.twoFactorCheckFailed,
      ));
      return true; // Default to requiring 2FA for security
    }
  }
}
