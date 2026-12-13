import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/features/sessions_management/models/session_model.dart';
import 'package:postgram/features/sessions_management/services/session_device_identity.dart';

/// Repository for managing user sessions
class SessionsRepository {
  static const String _collectionPath = 'sessions';

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  SessionsRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  /// Get the current user ID
  String get _currentUserId => _auth.currentUser?.uid ?? '';

  /// Get sessions collection for current user
  CollectionReference<SessionModel> _sessionsCollection() {
    return _firestore
        .collection(_collectionPath)
        .doc(_currentUserId)
        .collection('user_sessions')
        .withConverter<SessionModel>(
          fromFirestore: (snapshot, _) => SessionModel.fromFirestore(snapshot),
          toFirestore: (session, _) => session.toFirestore(),
        );
  }

  /// Create a new session
  Future<SessionModel> createSession(SessionModel session) async {
    try {
      final docRef = await _sessionsCollection().add(session);
      final newSession = session.copyWith(id: docRef.id);
      await docRef.update({'id': docRef.id});
      return newSession;
    } catch (e) {
      throw SessionsRepositoryException(
        'Failed to create session: $e',
        type: SessionsErrorType.createFailed,
      );
    }
  }

  /// Get all sessions for current user
  Future<List<SessionModel>> getAllSessions() async {
    try {
      if (_currentUserId.isEmpty) return [];

      final query = await _sessionsCollection()
          .orderBy('lastActiveAt', descending: true)
          .get();

      return query.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      throw SessionsRepositoryException(
        'Failed to get sessions: $e',
        type: SessionsErrorType.fetchFailed,
      );
    }
  }

  /// Get current session
  Future<SessionModel?> getCurrentSession() async {
    try {
      if (_currentUserId.isEmpty) return null;
      final deviceId = await getOrCreateSessionDeviceId();
      final document = await _sessionsCollection().doc(deviceId).get();
      final session = document.data();
      if (session == null ||
          !session.isCurrent ||
          !session.isActiveAt(DateTime.now())) {
        return null;
      }
      return session;
    } catch (e) {
      throw SessionsRepositoryException(
        'Failed to get current session: $e',
        type: SessionsErrorType.fetchFailed,
      );
    }
  }

  /// Create or refresh the sign-in record for this app installation.
  Future<SessionModel> startCurrentDeviceSession(SessionModel session) async {
    try {
      if (_currentUserId.isEmpty) {
        throw const SessionsRepositoryException(
          'No user logged in',
          type: SessionsErrorType.notAuthenticated,
        );
      }
      final deviceId = await getOrCreateSessionDeviceId();
      final current = session.copyWith(
        id: deviceId,
        deviceId: deviceId,
        isCurrent: true,
      );
      await _sessionsCollection().doc(deviceId).set(current);
      return current;
    } catch (e) {
      throw SessionsRepositoryException(
        'Failed to save current device session: $e',
        type: SessionsErrorType.createFailed,
      );
    }
  }

  /// Remove credentials from legacy records created by older app versions.
  Future<int> removeLegacyCredentialFields() async {
    if (_currentUserId.isEmpty) return 0;
    final rawSessions = _firestore
        .collection(_collectionPath)
        .doc(_currentUserId)
        .collection('user_sessions');
    final snapshot = await rawSessions.get();
    var cleanedCount = 0;
    for (final document in snapshot.docs) {
      final data = document.data();
      if (data['userId'] != _currentUserId) continue;
      final fieldsToRemove = <String, dynamic>{};
      for (final field in ['accessToken', 'refreshToken']) {
        if (data.containsKey(field)) {
          fieldsToRemove[field] = FieldValue.delete();
        }
      }
      if (fieldsToRemove.isNotEmpty) {
        await document.reference.update(fieldsToRemove);
        cleanedCount++;
      }
    }
    return cleanedCount;
  }

  /// Get session by ID
  Future<SessionModel?> getSessionById(String sessionId) async {
    try {
      if (_currentUserId.isEmpty) return null;

      final doc = await _sessionsCollection().doc(sessionId).get();
      if (doc.exists) {
        return doc.data();
      }
      return null;
    } catch (e) {
      throw SessionsRepositoryException(
        'Failed to get session: $e',
        type: SessionsErrorType.fetchFailed,
      );
    }
  }

  /// Update a session
  Future<SessionModel> updateSession(SessionModel session) async {
    try {
      if (_currentUserId.isEmpty) {
        throw const SessionsRepositoryException(
          'No user logged in',
          type: SessionsErrorType.notAuthenticated,
        );
      }

      await _sessionsCollection().doc(session.id).update(session.toFirestore());
      return session;
    } catch (e) {
      throw SessionsRepositoryException(
        'Failed to update session: $e',
        type: SessionsErrorType.updateFailed,
      );
    }
  }

  /// Update session activity timestamp
  Future<void> updateSessionActivity(String sessionId) async {
    try {
      if (_currentUserId.isEmpty) return;

      await _sessionsCollection()
          .doc(sessionId)
          .update({'lastActiveAt': FieldValue.serverTimestamp()});
    } catch (e) {
      throw SessionsRepositoryException(
        'Failed to update session activity: $e',
        type: SessionsErrorType.updateFailed,
      );
    }
  }

  /// Mark a session as current
  Future<void> markAsCurrent(String sessionId) async {
    try {
      if (_currentUserId.isEmpty) return;

      // Current is per app installation; do not clear records from other devices.
      await _sessionsCollection().doc(sessionId).update({
        'isCurrent': true,
        'lastActiveAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw SessionsRepositoryException(
        'Failed to mark session as current: $e',
        type: SessionsErrorType.updateFailed,
      );
    }
  }

  /// Trust a device/session
  Future<void> trustDevice(String sessionId, {bool trusted = true}) async {
    try {
      if (_currentUserId.isEmpty) return;

      await _sessionsCollection().doc(sessionId).update({'isTrusted': trusted});
    } catch (e) {
      throw SessionsRepositoryException(
        'Failed to trust device: $e',
        type: SessionsErrorType.updateFailed,
      );
    }
  }

  /// Revoke a session
  Future<void> revokeSession(String sessionId) async {
    try {
      if (_currentUserId.isEmpty) return;

      await _sessionsCollection().doc(sessionId).update({
        'isCurrent': false,
        'revokedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw SessionsRepositoryException(
        'Failed to revoke session: $e',
        type: SessionsErrorType.deleteFailed,
      );
    }
  }

  /// Revoke all other sessions
  Future<void> revokeAllOtherSessions(String excludeSessionId) async {
    try {
      if (_currentUserId.isEmpty) return;

      final allSessions = await getAllSessions();

      for (final session in allSessions) {
        if (session.id != excludeSessionId) {
          await _sessionsCollection().doc(session.id).update({
            'isCurrent': false,
            'revokedAt': FieldValue.serverTimestamp(),
          });
        }
      }
    } catch (e) {
      throw SessionsRepositoryException(
        'Failed to revoke other sessions: $e',
        type: SessionsErrorType.deleteFailed,
      );
    }
  }

  /// Revoke all sessions
  Future<void> revokeAllSessions() async {
    try {
      if (_currentUserId.isEmpty) return;

      final allSessions = await getAllSessions();

      for (final session in allSessions) {
        await _sessionsCollection().doc(session.id).update({
          'isCurrent': false,
          'revokedAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      throw SessionsRepositoryException(
        'Failed to revoke all sessions: $e',
        type: SessionsErrorType.deleteFailed,
      );
    }
  }

  /// Delete a session permanently
  Future<void> deleteSession(String sessionId) async {
    try {
      if (_currentUserId.isEmpty) return;

      await _sessionsCollection().doc(sessionId).delete();
    } catch (e) {
      throw SessionsRepositoryException(
        'Failed to delete session: $e',
        type: SessionsErrorType.deleteFailed,
      );
    }
  }

  /// Get sessions by filter
  Future<List<SessionModel>> getSessionsByFilter(SessionFilter filter) async {
    try {
      if (_currentUserId.isEmpty) return [];

      final sessions = await getAllSessions();
      final now = DateTime.now();
      return sessions.where((session) {
        if (filter.showActiveOnly && !session.isActiveAt(now)) return false;
        if (filter.showExpired &&
            (!session.isExpiredAt(now) || session.isRevoked)) {
          return false;
        }
        if (filter.showTrustedOnly && !session.isTrusted) return false;
        if (filter.showCurrentOnly && !session.isCurrent) return false;
        if (filter.deviceTypes != null &&
            filter.deviceTypes!.isNotEmpty &&
            !filter.deviceTypes!
                .any((type) => type.name == session.deviceType)) {
          return false;
        }
        if (filter.fromDate != null &&
            session.createdAt.isBefore(filter.fromDate!)) {
          return false;
        }
        if (filter.toDate != null &&
            session.createdAt.isAfter(filter.toDate!)) {
          return false;
        }
        return true;
      }).toList();
    } catch (e) {
      throw SessionsRepositoryException(
        'Failed to get filtered sessions: $e',
        type: SessionsErrorType.fetchFailed,
      );
    }
  }

  /// Permanently remove records whose stored expiry has passed.
  Future<int> deleteExpiredSessions() async {
    try {
      final sessions = await getAllSessions();
      final now = DateTime.now();
      final expired =
          sessions.where((session) => session.isExpiredAt(now)).toList();
      for (final session in expired) {
        await _sessionsCollection().doc(session.id).delete();
      }
      return expired.length;
    } catch (e) {
      throw SessionsRepositoryException(
        'Failed to clear expired session records: $e',
        type: SessionsErrorType.deleteFailed,
      );
    }
  }

  /// Get session statistics
  Future<SessionStatistics> getSessionStatistics() async {
    try {
      final sessions = await getAllSessions();
      return SessionStatistics.fromSessions(sessions);
    } catch (e) {
      throw SessionsRepositoryException(
        'Failed to get session statistics: $e',
        type: SessionsErrorType.fetchFailed,
      );
    }
  }

  /// Clear all sessions for a user (admin only)
  Future<void> clearAllSessionsForUser(String userId) async {
    try {
      final sessions = await _firestore
          .collection(_collectionPath)
          .doc(userId)
          .collection('user_sessions')
          .get();

      for (final doc in sessions.docs) {
        await doc.reference.delete();
      }
    } catch (e) {
      throw SessionsRepositoryException(
        'Failed to clear all sessions: $e',
        type: SessionsErrorType.deleteFailed,
      );
    }
  }

  /// Subscribe to session changes
  Stream<List<SessionModel>> subscribeToSessions() {
    if (_currentUserId.isEmpty) {
      return Stream.value([]);
    }

    return _sessionsCollection()
        .orderBy('lastActiveAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => doc.data()).toList());
  }

  /// Subscribe to current session changes
  Stream<SessionModel?> subscribeToCurrentSession() {
    if (_currentUserId.isEmpty) {
      return Stream.value(null);
    }

    return Stream.fromFuture(getOrCreateSessionDeviceId()).asyncExpand(
      (deviceId) => _sessionsCollection()
          .doc(deviceId)
          .snapshots()
          .map((snapshot) => snapshot.data()),
    );
  }

  /// Ensures this device has an up-to-date active session document with real
  /// platform, device name, and best-effort public IP metadata.
  Future<SessionModel?> ensureCurrentDeviceSession() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    final meta = await collectSessionDeviceMetadata();
    final existing = await _sessionsCollection().doc(meta.deviceId).get();
    final existingSession = existing.data();
    if (existingSession != null && existingSession.isRevoked) {
      return existingSession;
    }
    if (existingSession != null && existingSession.isActiveAt(DateTime.now())) {
      final updates = <String, dynamic>{
        'lastActiveAt': FieldValue.serverTimestamp(),
        'isCurrent': true,
        if (meta.ipAddress.isNotEmpty && existingSession.ipAddress.isEmpty)
          'ipAddress': meta.ipAddress,
      };
      await _sessionsCollection().doc(meta.deviceId).update(updates);
      return existingSession.copyWith(
        isCurrent: true,
        ipAddress: existingSession.ipAddress.isEmpty
            ? meta.ipAddress
            : existingSession.ipAddress,
      );
    }
    final session = SessionModel.fromFirebaseUser(
      user,
      userDisplayName: user.displayName,
      userAvatarUrl: user.photoURL,
      deviceId: meta.deviceId,
      deviceName: meta.deviceName,
      deviceType: meta.deviceType,
      platform: meta.platform,
      ipAddress: meta.ipAddress,
    );
    return startCurrentDeviceSession(session);
  }

  /// Streams whether the current device session has been remotely revoked.
  Stream<bool> streamCurrentSessionRevoked() {
    return subscribeToCurrentSession()
        .map((session) => session?.isRevoked == true);
  }
}

/// Error types for sessions repository
enum SessionsErrorType {
  createFailed,
  fetchFailed,
  updateFailed,
  deleteFailed,
  notAuthenticated,
  sessionNotFound,
  permissionDenied,
  unknown,
}

/// Exception for sessions repository
class SessionsRepositoryException implements Exception {
  final String message;
  final SessionsErrorType type;
  final dynamic originalError;

  const SessionsRepositoryException(
    this.message, {
    this.type = SessionsErrorType.unknown,
    this.originalError,
  });

  @override
  String toString() => 'SessionsRepositoryException: $message (type: $type)';
}
