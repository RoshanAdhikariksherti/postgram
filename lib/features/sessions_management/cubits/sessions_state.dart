part of 'sessions_cubit.dart';

/// Base state for sessions
abstract class SessionsState extends Equatable {
  const SessionsState();

  @override
  List<Object?> get props => [];
}

/// Initial state
class SessionsInitial extends SessionsState {}

/// Loading state
class SessionsLoading extends SessionsState {}

/// Loaded state with sessions data
class SessionsLoaded extends SessionsState {
  final List<SessionModel> sessions;
  final SessionModel? currentSession;
  final SessionStatistics? statistics;
  final SessionFilter? filter;

  const SessionsLoaded({
    this.sessions = const [],
    this.currentSession,
    this.statistics,
    this.filter,
  });

  /// Get active sessions
  List<SessionModel> get activeSessions {
    final now = DateTime.now();
    return sessions
        .where((s) => s.expiresAt == null || s.expiresAt!.isAfter(now))
        .toList();
  }

  /// Get expired sessions
  List<SessionModel> get expiredSessions {
    final now = DateTime.now();
    return sessions
        .where((s) => s.expiresAt != null && s.expiresAt!.isBefore(now))
        .toList();
  }

  /// Get trusted sessions
  List<SessionModel> get trustedSessions {
    return sessions.where((s) => s.isTrusted).toList();
  }

  /// Get sessions by device type
  List<SessionModel> sessionsByDeviceType(DeviceType type) {
    return sessions.where((s) => s.deviceType == type.name).toList();
  }

  /// Get sessions sorted by
  List<SessionModel> sortedSessions(SessionSortBy sortBy,
      {bool descending = true}) {
    return sessions.sortedBy(sortBy, descending: descending);
  }

  @override
  List<Object?> get props => [sessions, currentSession, statistics, filter];
}

/// Error state
class SessionsError extends SessionsState {
  final String message;
  final SessionsErrorType type;
  final dynamic error;

  const SessionsError({
    required this.message,
    required this.type,
    this.error,
  });

  @override
  List<Object?> get props => [message, type, error];
}

/// Sign out required state (current session was revoked)
class SessionsSignOutRequired extends SessionsState {}

/// Session action states
class SessionsActionInProgress extends SessionsState {
  final String action;
  final dynamic data;

  const SessionsActionInProgress(this.action, [this.data]);

  @override
  List<Object?> get props => [action, data];
}

/// Session created state
class SessionCreated extends SessionsState {
  final SessionModel session;

  const SessionCreated(this.session);

  @override
  List<Object?> get props => [session];
}

/// Session revoked state
class SessionRevoked extends SessionsState {
  final String sessionId;

  const SessionRevoked(this.sessionId);

  @override
  List<Object?> get props => [sessionId];
}

/// All sessions revoked state
class AllSessionsRevoked extends SessionsState {}

/// Error types for sessions cubit
enum SessionsErrorType {
  initializeFailed,
  loadFailed,
  createFailed,
  updateFailed,
  deleteFailed,
  revokeFailed,
  signOutFailed,
  currentSessionFailed,
  statisticsFailed,
  devicesFailed,
  twoFactorCheckFailed,
  unknown,
}
