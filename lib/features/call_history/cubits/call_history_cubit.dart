import 'package:bloc/bloc.dart';
import 'package:postgram/features/call_history/models/call_history_model.dart';
import 'package:postgram/features/call_history/services/call_history_service.dart';

import 'call_history_state.dart';

/// Cubit for managing call history state
class CallHistoryCubit extends Cubit<CallHistoryState> {
  final CallHistoryService _service;

  CallHistoryCubit({
    CallHistoryService? service,
  })  : _service = service ?? CallHistoryService(),
        super(CallHistoryState.initial());

  // ===========================================================================
  // LOADING ACTIONS
  // ===========================================================================

  /// Load call history
  Future<void> loadCallHistory({
    int limit = 50,
    CallHistoryFilter filter = CallHistoryFilter.all,
    bool refresh = false,
  }) async {
    try {
      if (!refresh && state.hasReachedEnd && !state.isInitial) return;

      emit(state.copyWith(status: CallHistoryStatus.loading));

      final calls = await _service.getCallHistory(
        limit: limit,
        lastDocument: refresh ? null : state.lastDocument,
        filter: filter,
      );

      emit(state.copyWith(
        status: CallHistoryStatus.loaded,
        calls: refresh ? calls : [...state.calls, ...calls],
        filter: filter,
        hasReachedEnd: calls.isEmpty || calls.length < limit,
        lastDocument: calls.isNotEmpty ? null : state.lastDocument,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: CallHistoryStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Load more calls
  Future<void> loadMore() async {
    await loadCallHistory(
      limit: 50,
      filter: state.filter,
      refresh: false,
    );
  }

  /// Refresh call history
  Future<void> refresh() async {
    await loadCallHistory(
      limit: 50,
      filter: state.filter,
      refresh: true,
    );
  }

  /// Load recent calls
  Future<void> loadRecentCalls() async {
    try {
      emit(state.copyWith(status: CallHistoryStatus.loading));
      final calls = await _service.getRecentCalls();
      emit(state.copyWith(
        status: CallHistoryStatus.loaded,
        recentCalls: calls,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: CallHistoryStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Load call by ID
  Future<void> loadCall(String callId) async {
    try {
      emit(state.copyWith(status: CallHistoryStatus.loading));
      final call = await _service.getCall(callId);
      if (call != null) {
        emit(state.copyWith(
          status: CallHistoryStatus.loaded,
          currentCall: call,
        ));
      } else {
        emit(state.copyWith(
          status: CallHistoryStatus.error,
          errorMessage: 'Call not found',
        ));
      }
    } catch (e) {
      emit(state.copyWith(
        status: CallHistoryStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  // ===========================================================================
  // CALL LOGGING ACTIONS
  // ===========================================================================

  /// Start a call
  Future<CallHistoryModel?> startCall({
    required String conversationId,
    required String callerId,
    required String receiverId,
    required CallType callType,
    List<String> participants = const [],
    bool isGroupCall = false,
    String? callSessionId,
  }) async {
    try {
      final call = await _service.startCall(
        conversationId: conversationId,
        callerId: callerId,
        receiverId: receiverId,
        callType: callType,
        participants: participants,
        isGroupCall: isGroupCall,
        callSessionId: callSessionId,
      );
      return call;
    } catch (e) {
      emit(state.copyWith(
        status: CallHistoryStatus.error,
        errorMessage: e.toString(),
      ));
      return null;
    }
  }

  /// End a call
  Future<CallHistoryModel?> endCall({
    required String callId,
    required Duration duration,
    bool hasRecording = false,
    String? recordingUrl,
  }) async {
    try {
      final call = await _service.endCall(
        callId: callId,
        duration: duration,
        hasRecording: hasRecording,
        recordingUrl: recordingUrl,
      );

      // Refresh the call history
      await refresh();

      return call;
    } catch (e) {
      emit(state.copyWith(
        status: CallHistoryStatus.error,
        errorMessage: e.toString(),
      ));
      return null;
    }
  }

  /// Log a missed call
  Future<CallHistoryModel?> logMissedCall({
    required String conversationId,
    required String callerId,
    required String receiverId,
    required CallType callType,
    bool isGroupCall = false,
  }) async {
    try {
      final call = await _service.logMissedCall(
        conversationId: conversationId,
        callerId: callerId,
        receiverId: receiverId,
        callType: callType,
        isGroupCall: isGroupCall,
      );

      // Refresh the call history
      await refresh();

      return call;
    } catch (e) {
      emit(state.copyWith(
        status: CallHistoryStatus.error,
        errorMessage: e.toString(),
      ));
      return null;
    }
  }

  // ===========================================================================
  // DELETE ACTIONS
  // ===========================================================================

  /// Delete a call
  Future<void> deleteCall(String callId) async {
    try {
      emit(state.copyWith(status: CallHistoryStatus.deleting));
      await _service.deleteCall(callId);

      // Remove from state
      emit(state.copyWith(
        status: CallHistoryStatus.loaded,
        calls: state.calls.where((call) => call.id != callId).toList(),
      ));
    } catch (e) {
      emit(state.copyWith(
        status: CallHistoryStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Delete all call history
  Future<void> deleteAll() async {
    try {
      emit(state.copyWith(status: CallHistoryStatus.deleting));
      await _service.deleteAllCallHistory();

      emit(state.copyWith(
        status: CallHistoryStatus.loaded,
        calls: [],
        recentCalls: [],
        hasReachedEnd: true,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: CallHistoryStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  // ===========================================================================
  // STATISTICS ACTIONS
  // ===========================================================================

  /// Load call statistics
  Future<void> loadStatistics() async {
    try {
      emit(state.copyWith(status: CallHistoryStatus.loading));
      final stats = await _service.getCallStatistics();
      emit(state.copyWith(
        status: CallHistoryStatus.loaded,
        statistics: stats,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: CallHistoryStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  // ===========================================================================
  // MISSED CALLS ACTIONS
  // ===========================================================================

  /// Load missed calls
  Future<void> loadMissedCalls() async {
    try {
      emit(state.copyWith(status: CallHistoryStatus.loading));
      final missedCalls = await _service.getMissedCalls();
      emit(state.copyWith(
        status: CallHistoryStatus.loaded,
        missedCalls: missedCalls,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: CallHistoryStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Get missed calls count
  Future<int> getMissedCallsCount() async {
    try {
      return await _service.getMissedCallsCount();
    } catch (e) {
      return 0;
    }
  }

  // ===========================================================================
  // FILTER ACTIONS
  // ===========================================================================

  /// Set filter
  void setFilter(CallHistoryFilter filter) {
    emit(state.copyWith(filter: filter));
  }

  // ===========================================================================
  // SEARCH ACTIONS
  // ===========================================================================

  /// Search calls
  Future<void> searchCalls(String query) async {
    try {
      emit(state.copyWith(status: CallHistoryStatus.searching));
      final results = await _service.searchCalls(query);
      emit(state.copyWith(
        status: CallHistoryStatus.loaded,
        searchResults: results,
        searchQuery: query,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: CallHistoryStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Clear search
  void clearSearch() {
    emit(state.copyWith(
      searchResults: [],
      searchQuery: '',
    ));
  }

  // ===========================================================================
  // GETTERS
  // ===========================================================================

  /// Get current status
  CallHistoryStatus get status => state.status;

  /// Get all calls
  List<CallHistoryModel> get calls => state.calls;

  /// Get recent calls
  List<CallHistoryModel> get recentCalls => state.recentCalls;

  /// Get current call
  CallHistoryModel? get currentCall => state.currentCall;

  /// Get statistics
  CallStatistics get statistics => state.statistics;

  /// Get missed calls
  List<CallHistoryModel> get missedCalls => state.missedCalls;

  /// Get search results
  List<CallHistoryModel> get searchResults => state.searchResults;

  /// Get filter
  CallHistoryFilter get filter => state.filter;

  /// Get search query
  String get searchQuery => state.searchQuery;

  /// Get error message
  String? get errorMessage => state.errorMessage;

  /// Check if loading
  bool get isLoading => state.status == CallHistoryStatus.loading;

  /// Check if loaded
  bool get isLoaded => state.status == CallHistoryStatus.loaded;

  /// Check if error
  bool get hasError => state.status == CallHistoryStatus.error;

  /// Check if deleting
  bool get isDeleting => state.status == CallHistoryStatus.deleting;

  /// Check if has reached end
  bool get hasReachedEnd => state.hasReachedEnd;

  /// Check if has calls
  bool get hasCalls => state.calls.isNotEmpty;

  /// Check if has recent calls
  bool get hasRecentCalls => state.recentCalls.isNotEmpty;

  /// Check if has missed calls
  bool get hasMissedCalls => state.missedCalls.isNotEmpty;

  /// Check if searching
  bool get isSearching => state.status == CallHistoryStatus.searching;

  /// Check if has search results
  bool get hasSearchResults => state.searchResults.isNotEmpty;
}
