import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';
import 'package:postgram/features/call_history/models/call_history_model.dart';

/// Call History Status
enum CallHistoryStatus {
  initial,
  loading,
  loaded,
  deleting,
  error,
  searching,
}

/// Call History State
class CallHistoryState extends Equatable {
  final CallHistoryStatus status;
  final List<CallHistoryModel> calls;
  final List<CallHistoryModel> recentCalls;
  final CallHistoryModel? currentCall;
  final CallStatistics statistics;
  final List<CallHistoryModel> missedCalls;
  final List<CallHistoryModel> searchResults;
  final CallHistoryFilter filter;
  final String searchQuery;
  final String? errorMessage;
  final bool hasReachedEnd;
  final DocumentSnapshot? lastDocument;

  CallHistoryState({
    required this.status,
    List<CallHistoryModel>? calls,
    List<CallHistoryModel>? recentCalls,
    this.currentCall,
    CallStatistics? statistics,
    List<CallHistoryModel>? missedCalls,
    List<CallHistoryModel>? searchResults,
    CallHistoryFilter? filter,
    String? searchQuery,
    this.errorMessage,
    bool? hasReachedEnd,
    this.lastDocument,
  })  : calls = calls ?? [],
        recentCalls = recentCalls ?? [],
        statistics = statistics ?? CallStatistics.empty(),
        missedCalls = missedCalls ?? [],
        searchResults = searchResults ?? [],
        filter = filter ?? CallHistoryFilter.all,
        searchQuery = searchQuery ?? '',
        hasReachedEnd = hasReachedEnd ?? false;

  factory CallHistoryState.initial() {
    return CallHistoryState(
      status: CallHistoryStatus.initial,
    );
  }

  CallHistoryState copyWith({
    CallHistoryStatus? status,
    List<CallHistoryModel>? calls,
    List<CallHistoryModel>? recentCalls,
    CallHistoryModel? currentCall,
    CallStatistics? statistics,
    List<CallHistoryModel>? missedCalls,
    List<CallHistoryModel>? searchResults,
    CallHistoryFilter? filter,
    String? searchQuery,
    String? errorMessage,
    bool? hasReachedEnd,
    DocumentSnapshot? lastDocument,
  }) {
    return CallHistoryState(
      status: status ?? this.status,
      calls: calls ?? this.calls,
      recentCalls: recentCalls ?? this.recentCalls,
      currentCall: currentCall ?? this.currentCall,
      statistics: statistics ?? this.statistics,
      missedCalls: missedCalls ?? this.missedCalls,
      searchResults: searchResults ?? this.searchResults,
      filter: filter ?? this.filter,
      searchQuery: searchQuery ?? this.searchQuery,
      errorMessage: errorMessage ?? this.errorMessage,
      hasReachedEnd: hasReachedEnd ?? this.hasReachedEnd,
      lastDocument: lastDocument ?? this.lastDocument,
    );
  }

  @override
  List<Object?> get props => [
        status,
        calls,
        recentCalls,
        currentCall,
        statistics,
        missedCalls,
        searchResults,
        filter,
        searchQuery,
        errorMessage,
        hasReachedEnd,
        lastDocument,
      ];

  // ===========================================================================
  // HELPERS
  // ===========================================================================

  /// Check if initial
  bool get isInitial => status == CallHistoryStatus.initial;

  /// Check if loading
  bool get isLoading => status == CallHistoryStatus.loading;

  /// Check if loaded
  bool get isLoaded => status == CallHistoryStatus.loaded;

  /// Check if deleting
  bool get isDeleting => status == CallHistoryStatus.deleting;

  /// Check if error
  bool get hasError => status == CallHistoryStatus.error;

  /// Check if searching
  bool get isSearching => status == CallHistoryStatus.searching;

  /// Check if has calls
  bool get hasCalls => calls.isNotEmpty;

  /// Check if has recent calls
  bool get hasRecentCalls => recentCalls.isNotEmpty;

  /// Check if has missed calls
  bool get hasMissedCalls => missedCalls.isNotEmpty;

  /// Check if has search results
  bool get hasSearchResults => searchResults.isNotEmpty;

  /// Get filtered calls
  List<CallHistoryModel> get filteredCalls {
    if (searchQuery.isNotEmpty) return searchResults;
    return calls;
  }

  /// Get total call count
  int get totalCalls => statistics.totalCalls;

  /// Get total missed calls count
  int get totalMissedCalls => statistics.missedCalls;
}
