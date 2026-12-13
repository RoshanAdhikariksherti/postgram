import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:postgram/features/call_history/models/call_history_model.dart';
import 'package:postgram/features/call_history/repositories/call_history_repository.dart';

/// Call History Service - Handles all business logic for call history
class CallHistoryService {
  final CallHistoryRepository _repository;

  CallHistoryService({
    CallHistoryRepository? repository,
  }) : _repository = repository ?? CallHistoryRepository();

  // ===========================================================================
  // CALL LOGGING
  // ===========================================================================

  /// Start a call
  Future<CallHistoryModel> startCall({
    required String conversationId,
    required String callerId,
    required String receiverId,
    required CallType callType,
    List<String> participants = const [],
    bool isGroupCall = false,
    String? callSessionId,
  }) async {
    try {
      final call = CallHistoryModel(
        id: _generateCallId(),
        conversationId: conversationId,
        callerId: callerId,
        receiverId: receiverId,
        participants: participants,
        callType: callType,
        direction: callerId == 'current'
            ? CallDirection.outgoing
            : CallDirection.incoming,
        status: CallStatus.started,
        startedAt: DateTime.now(),
        isGroupCall: isGroupCall,
        callSessionId: callSessionId,
      );

      // Log the call
      await _repository.logCall(call);

      return call;
    } catch (e) {
      throw Exception('Failed to start call: $e');
    }
  }

  /// Answer a call
  Future<void> answerCall(String callId) async {
    try {
      final call = await _repository.getCall(callId);
      if (call != null) {
        final updatedCall = call.copyWith(
          status: CallStatus.answered,
        );
        await _repository.logCall(updatedCall);
      }
    } catch (e) {
      // Silently fail
    }
  }

  /// End a call
  Future<CallHistoryModel> endCall({
    required String callId,
    required Duration duration,
    bool hasRecording = false,
    String? recordingUrl,
  }) async {
    try {
      final call = await _repository.getCall(callId);
      if (call != null) {
        final updatedCall = call.copyWith(
          status: CallStatus.ended,
          endedAt: DateTime.now(),
          duration: duration,
          hasRecording: hasRecording,
          recordingUrl: recordingUrl,
        );
        await _repository.logCall(updatedCall);
        return updatedCall;
      }
      throw Exception('Call not found');
    } catch (e) {
      throw Exception('Failed to end call: $e');
    }
  }

  /// Log a missed call
  Future<CallHistoryModel> logMissedCall({
    required String conversationId,
    required String callerId,
    required String receiverId,
    required CallType callType,
    bool isGroupCall = false,
  }) async {
    try {
      final call = CallHistoryModel(
        id: _generateCallId(),
        conversationId: conversationId,
        callerId: callerId,
        receiverId: receiverId,
        callType: callType,
        direction: receiverId == 'current'
            ? CallDirection.incoming
            : CallDirection.outgoing,
        status: CallStatus.missed,
        startedAt: DateTime.now(),
        duration: Duration.zero,
        isGroupCall: isGroupCall,
      );

      await _repository.logCall(call);
      return call;
    } catch (e) {
      throw Exception('Failed to log missed call: $e');
    }
  }

  /// Generate unique call ID
  String _generateCallId() {
    return '${DateTime.now().millisecondsSinceEpoch}_${_randomString(8)}';
  }

  /// Generate random string
  String _randomString(int length) {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final random = DateTime.now().microsecondsSinceEpoch;
    return String.fromCharCodes(
      List.generate(
          length, (index) => chars.codeUnitAt((random + index) % chars.length)),
    );
  }

  // ===========================================================================
  // CALL HISTORY OPERATIONS
  // ===========================================================================

  /// Get call history
  Future<List<CallHistoryModel>> getCallHistory({
    int limit = 50,
    DocumentSnapshot? lastDocument,
    CallHistoryFilter filter = CallHistoryFilter.all,
  }) async {
    try {
      return await _repository.getCallHistory(
        limit: limit,
        lastDocument: lastDocument,
        filter: filter,
      );
    } catch (e) {
      return [];
    }
  }

  /// Get call by ID
  Future<CallHistoryModel?> getCall(String callId) async {
    try {
      return await _repository.getCall(callId);
    } catch (e) {
      return null;
    }
  }

  /// Delete a call
  Future<void> deleteCall(String callId) async {
    try {
      await _repository.deleteCall(callId);
    } catch (e) {
      throw Exception('Failed to delete call: $e');
    }
  }

  /// Delete all call history
  Future<void> deleteAllCallHistory() async {
    try {
      await _repository.deleteAllCallHistory();
    } catch (e) {
      throw Exception('Failed to delete all call history: $e');
    }
  }

  // ===========================================================================
  // STATISTICS
  // ===========================================================================

  /// Get call statistics
  Future<CallStatistics> getCallStatistics() async {
    try {
      return await _repository.getCallStatistics();
    } catch (e) {
      return CallStatistics.empty();
    }
  }

  // ===========================================================================
  // RECENT CALLS
  // ===========================================================================

  /// Get recent calls
  Future<List<CallHistoryModel>> getRecentCalls() async {
    try {
      return await _repository.getRecentCalls();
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
      return await _repository.getMissedCalls();
    } catch (e) {
      return [];
    }
  }

  /// Get missed calls count
  Future<int> getMissedCallsCount() async {
    try {
      return await _repository.getMissedCallsCount();
    } catch (e) {
      return 0;
    }
  }

  // ===========================================================================
  // SEARCH
  // ===========================================================================

  /// Search calls
  Future<List<CallHistoryModel>> searchCalls(String query) async {
    try {
      return await _repository.searchCalls(query);
    } catch (e) {
      return [];
    }
  }

  // ===========================================================================
  // CLEANUP
  // ===========================================================================

  /// Cleanup old calls
  Future<int> cleanupOldCalls(Duration olderThan) async {
    try {
      return await _repository.cleanupOldCalls(olderThan);
    } catch (e) {
      return 0;
    }
  }

  // ===========================================================================
  // FILTERING
  // ===========================================================================

  /// Filter calls by type
  List<CallHistoryModel> filterByType(
    List<CallHistoryModel> calls,
    CallType type,
  ) {
    return calls.where((call) => call.callType == type).toList();
  }

  /// Filter calls by direction
  List<CallHistoryModel> filterByDirection(
    List<CallHistoryModel> calls,
    CallDirection direction,
  ) {
    return calls.where((call) => call.direction == direction).toList();
  }

  /// Filter calls by status
  List<CallHistoryModel> filterByStatus(
    List<CallHistoryModel> calls,
    CallStatus status,
  ) {
    return calls.where((call) => call.status == status).toList();
  }

  /// Filter calls by date range
  List<CallHistoryModel> filterByDateRange(
    List<CallHistoryModel> calls,
    DateTime start,
    DateTime end,
  ) {
    return calls.where((call) {
      return call.startedAt.isAfter(start) && call.startedAt.isBefore(end);
    }).toList();
  }

  // ===========================================================================
  // GROUPING
  // ===========================================================================

  /// Group calls by date
  Map<String, List<CallHistoryModel>> groupByDate(
      List<CallHistoryModel> calls) {
    final grouped = <String, List<CallHistoryModel>>{};

    for (final call in calls) {
      final date =
          '${call.startedAt.year}-${call.startedAt.month.toString().padLeft(2, '0')}-${call.startedAt.day.toString().padLeft(2, '0')}}';
      if (!grouped.containsKey(date)) {
        grouped[date] = [];
      }
      grouped[date]!.add(call);
    }

    return grouped;
  }

  /// Group calls by conversation
  Map<String, List<CallHistoryModel>> groupByConversation(
      List<CallHistoryModel> calls) {
    final grouped = <String, List<CallHistoryModel>>{};

    for (final call in calls) {
      final conversationId = call.conversationId;
      if (!grouped.containsKey(conversationId)) {
        grouped[conversationId] = [];
      }
      grouped[conversationId]!.add(call);
    }

    return grouped;
  }

  // ===========================================================================
  // UTILITIES
  // ===========================================================================

  /// Get all filter options
  List<CallHistoryFilter> getAllFilters() {
    return CallHistoryFilter.values;
  }

  /// Get filter display name
  String getFilterDisplayName(CallHistoryFilter filter) {
    switch (filter) {
      case CallHistoryFilter.all:
        return 'All Calls';
      case CallHistoryFilter.incoming:
        return 'Incoming';
      case CallHistoryFilter.outgoing:
        return 'Outgoing';
      case CallHistoryFilter.missed:
        return 'Missed';
      case CallHistoryFilter.voice:
        return 'Voice Calls';
      case CallHistoryFilter.video:
        return 'Video Calls';
      case CallHistoryFilter.group:
        return 'Group Calls';
    }
  }
}
