import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/features/call_history/models/call_history_model.dart';

/// Call History Repository - Handles all data operations for call history
class CallHistoryRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CallHistoryRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  // Collection name
  static const String _callHistoryCollection = 'call_history';

  // Get current user ID
  String get _currentUserId => _auth.currentUser?.uid ?? '';

  // ===========================================================================
  // CALL HISTORY OPERATIONS
  // ===========================================================================

  /// Log a call to history
  Future<void> logCall(CallHistoryModel call) async {
    try {
      if (_currentUserId.isEmpty ||
          (_currentUserId != call.callerId &&
              _currentUserId != call.receiverId &&
              !call.participants.contains(_currentUserId))) {
        throw StateError('Only a call participant may save its history.');
      }
      await _firestore
          .collection(_callHistoryCollection)
          .doc(call.id)
          .set(call.toFirestore());
      await _saveCallForUser(_currentUserId, call);
    } catch (e) {
      throw Exception('Failed to log call: $e');
    }
  }

  /// Save call for a specific user
  Future<void> _saveCallForUser(String userId, CallHistoryModel call) async {
    try {
      if (userId != _currentUserId) {
        throw StateError('A client cannot write another user call history.');
      }
      // Create a copy with the direction reversed
      final userCall = call.copyWith(
        direction: call.callerId == _currentUserId
            ? CallDirection.outgoing
            : CallDirection.incoming,
      );

      await _firestore
          .collection('users')
          .doc(userId)
          .collection('call_history')
          .doc(call.id)
          .set(userCall.toFirestore());
    } catch (e) {
      rethrow;
    }
  }

  /// Get call history for current user
  Future<List<CallHistoryModel>> getCallHistory({
    int limit = 50,
    DocumentSnapshot? lastDocument,
    CallHistoryFilter filter = CallHistoryFilter.all,
  }) async {
    try {
      Query query = _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection('call_history')
          .orderBy('startedAt', descending: true)
          .limit(limit);

      // Apply filter
      switch (filter) {
        case CallHistoryFilter.incoming:
          query =
              query.where('direction', isEqualTo: CallDirection.incoming.name);
          break;
        case CallHistoryFilter.outgoing:
          query =
              query.where('direction', isEqualTo: CallDirection.outgoing.name);
          break;
        case CallHistoryFilter.missed:
          query = query.where('status', isEqualTo: CallStatus.missed.name);
          break;
        case CallHistoryFilter.voice:
          query = query.where('callType', whereIn: [
            CallType.voice.name,
            CallType.groupVoice.name,
          ]);
          break;
        case CallHistoryFilter.video:
          query = query.where('callType', whereIn: [
            CallType.video.name,
            CallType.groupVideo.name,
          ]);
          break;
        case CallHistoryFilter.group:
          query = query.where('isGroupCall', isEqualTo: true);
          break;
        default:
          break;
      }

      if (lastDocument != null) {
        query = query.startAfterDocument(lastDocument);
      }

      final snapshot = await query.get();
      return snapshot.docs
          .map((doc) => CallHistoryModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Failed to get call history: $e');
    }
  }

  /// Get call by ID
  Future<CallHistoryModel?> getCall(String callId) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection('call_history')
          .doc(callId)
          .get();

      if (doc.exists) {
        return CallHistoryModel.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Delete a call from history
  Future<void> deleteCall(String callId) async {
    try {
      await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection('call_history')
          .doc(callId)
          .delete();
    } catch (e) {
      throw Exception('Failed to delete call: $e');
    }
  }

  /// Delete all call history
  Future<void> deleteAllCallHistory() async {
    try {
      final query = await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection('call_history')
          .get();

      final batch = _firestore.batch();
      for (final doc in query.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    } catch (e) {
      throw Exception('Failed to delete all call history: $e');
    }
  }

  // ===========================================================================
  // CALL STATISTICS
  // ===========================================================================

  /// Get call statistics for current user
  Future<CallStatistics> getCallStatistics() async {
    try {
      final query = await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection('call_history')
          .get();

      final calls =
          query.docs.map((doc) => CallHistoryModel.fromFirestore(doc)).toList();

      return CallStatistics.fromCallHistory(calls);
    } catch (e) {
      return CallStatistics.empty();
    }
  }

  // ===========================================================================
  // RECENT CALLS
  // ===========================================================================

  /// Get recent calls (last 20)
  Future<List<CallHistoryModel>> getRecentCalls() async {
    try {
      final query = await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection('call_history')
          .orderBy('startedAt', descending: true)
          .limit(20)
          .get();

      return query.docs
          .map((doc) => CallHistoryModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      return [];
    }
  }

  // ===========================================================================
  // MISSED CALLS
  // ===========================================================================

  /// Get missed calls
  Future<List<CallHistoryModel>> getMissedCalls() async {
    try {
      final query = await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection('call_history')
          .where('status', isEqualTo: CallStatus.missed.name)
          .orderBy('startedAt', descending: true)
          .limit(50)
          .get();

      return query.docs
          .map((doc) => CallHistoryModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Get missed calls count
  Future<int> getMissedCallsCount() async {
    try {
      final query = await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection('call_history')
          .where('status', isEqualTo: CallStatus.missed.name)
          .where('startedAt',
              isGreaterThan: Timestamp.fromDate(
                DateTime.now().subtract(const Duration(days: 30)),
              ))
          .get();

      return query.docs.length;
    } catch (e) {
      return 0;
    }
  }

  // ===========================================================================
  // CALL SEARCH
  // ===========================================================================

  /// Search calls by user or conversation
  Future<List<CallHistoryModel>> searchCalls(String query) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection('call_history')
          .orderBy('startedAt', descending: true)
          .limit(50)
          .get();

      final calls = snapshot.docs
          .map((doc) => CallHistoryModel.fromFirestore(doc))
          .toList();

      return calls.where((call) {
        return call.conversationId.contains(query) ||
            call.callerId.contains(query) ||
            call.receiverId.contains(query) ||
            (call.participants.any((p) => p.contains(query)));
      }).toList();
    } catch (e) {
      return [];
    }
  }

  // ===========================================================================
  // CLEANUP
  // ===========================================================================

  /// Delete calls older than specified duration
  Future<int> cleanupOldCalls(Duration olderThan) async {
    try {
      final cutoff = DateTime.now().subtract(olderThan);
      final query = await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection('call_history')
          .where('startedAt', isLessThan: Timestamp.fromDate(cutoff))
          .get();

      int count = 0;
      final batch = _firestore.batch();

      for (final doc in query.docs) {
        batch.delete(doc.reference);
        count++;
      }

      if (count > 0) {
        await batch.commit();
      }

      return count;
    } catch (e) {
      return 0;
    }
  }
}
