import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:postgram/features/reels/models/reel_model.dart';
import 'package:postgram/features/reels/services/reel_service.dart';

/// Reels Cubit - State management for reels feature
class ReelsCubit extends Cubit<ReelsState> {
  final ReelService _reelService;

  // Pagination state
  DocumentSnapshot? _lastDocument;
  bool _hasMore = true;

  ReelsCubit([ReelService? reelService])
    : _reelService = reelService ?? ReelService(),
      super(const ReelsInitial());

  // ===========================================================================
  // REELS FETCHING
  // ===========================================================================

  /// Fetch reels for the "For You" feed
  Future<void> fetchForYouReels() async {
    try {
      emit(const ReelsLoading());
      final reels = await _reelService.getForYouReels().first;
      emit(ReelsLoaded(reels: reels, feedType: ReelFeedType.forYou));
    } catch (e) {
      emit(ReelsError(message: 'Failed to load reels: $e'));
    }
  }

  /// Fetch reels from users that current user follows
  Future<void> fetchFollowingReels() async {
    try {
      emit(const ReelsLoading());
      final reels = await _reelService.getFollowingReels().first;
      emit(ReelsLoaded(reels: reels, feedType: ReelFeedType.following));
    } catch (e) {
      emit(ReelsError(message: 'Failed to load following reels: $e'));
    }
  }

  /// Fetch saved reels
  Future<void> fetchSavedReels() async {
    try {
      emit(const ReelsLoading());
      final reels = await _reelService.getSavedReels().first;
      emit(ReelsLoaded(reels: reels, feedType: ReelFeedType.saved));
    } catch (e) {
      emit(ReelsError(message: 'Failed to load saved reels: $e'));
    }
  }

  /// Fetch reels by hashtag
  Future<void> fetchReelsByHashtag(String hashtag) async {
    try {
      emit(const ReelsLoading());
      final reels = await _reelService.getReelsByHashtag(hashtag).first;
      emit(ReelsLoaded(reels: reels, feedType: ReelFeedType.hashtag));
    } catch (e) {
      emit(ReelsError(message: 'Failed to load reels for #$hashtag: $e'));
    }
  }

  /// Fetch user reels
  Future<void> fetchUserReels(String userId) async {
    try {
      emit(const ReelsLoading());
      final reels = await _reelService.getUserReels(userId).first;
      emit(ReelsLoaded(reels: reels, feedType: ReelFeedType.user));
    } catch (e) {
      emit(ReelsError(message: 'Failed to load user reels: $e'));
    }
  }

  /// Load more reels (pagination)
  Future<void> loadMoreReels() async {
    final currentState = state;
    if (currentState is! ReelsLoaded || !_hasMore) return;

    try {
      emit(ReelsLoadingMore(currentState.reels, currentState.feedType));

      List<ReelModel> newReels = [];
      switch (currentState.feedType) {
        case ReelFeedType.forYou:
          newReels = await _reelService.getNextForYouReels(
            lastDocument: _lastDocument,
            limit: 20,
          );
          break;
        case ReelFeedType.following:
          newReels = await _reelService.getNextFollowingReels(
            lastDocument: _lastDocument,
            limit: 20,
          );
          break;
        case ReelFeedType.trending:
          newReels = await _reelService.getNextTrendingReels(
            lastDocument: _lastDocument,
            limit: 20,
          );
          break;
        case ReelFeedType.saved:
        case ReelFeedType.hashtag:
        case ReelFeedType.user:
          break;
      }

      if (newReels.isEmpty) {
        _hasMore = false;
      }

      emit(
        ReelsLoaded(
          reels: [...currentState.reels, ...newReels],
          feedType: currentState.feedType,
        ),
      );
    } catch (e) {
      emit(
        ReelsLoaded(
          reels: currentState.reels,
          feedType: currentState.feedType,
          error: 'Failed to load more reels: $e',
        ),
      );
    }
  }

  // ===========================================================================
  // REEL INTERACTIONS
  // ===========================================================================

  /// Like a reel
  Future<void> likeReel(String reelId) async {
    try {
      final isLiked = await _reelService.likeReel(reelId);

      final currentState = state;
      if (currentState is ReelsLoaded) {
        final updatedReels = currentState.reels.map((reel) {
          if (reel.id == reelId) {
            return reel.copyWith(
              likes: isLiked ? reel.likes + 1 : reel.likes - 1,
            );
          }
          return reel;
        }).toList();

        emit(ReelsLoaded(reels: updatedReels, feedType: currentState.feedType));
      }
    } catch (e) {
      // Error is already shown in the UI
    }
  }

  /// Save a reel
  Future<void> saveReel(String reelId) async {
    try {
      final isSaved = await _reelService.saveReel(reelId);

      final currentState = state;
      if (currentState is ReelsLoaded) {
        final updatedReels = currentState.reels.map((reel) {
          if (reel.id == reelId) {
            return reel.copyWith(
              saves: isSaved ? reel.saves + 1 : reel.saves - 1,
            );
          }
          return reel;
        }).toList();

        emit(ReelsLoaded(reels: updatedReels, feedType: currentState.feedType));
      }
    } catch (e) {
      // Error is already shown in the UI
    }
  }

  /// Increment view count for a reel
  Future<void> incrementViewCount(String reelId) async {
    try {
      await _reelService.incrementViewCount(reelId);

      final currentState = state;
      if (currentState is ReelsLoaded) {
        final updatedReels = currentState.reels.map((reel) {
          if (reel.id == reelId) {
            return reel.copyWith(views: reel.views + 1);
          }
          return reel;
        }).toList();

        emit(ReelsLoaded(reels: updatedReels, feedType: currentState.feedType));
      }
    } catch (e) {
      // Silently fail - don't interrupt user experience
    }
  }

  // ===========================================================================
  // COMMENTS
  // ===========================================================================

  /// Add a comment to a reel
  Future<void> addComment({
    required String reelId,
    required String text,
    String? parentCommentId,
  }) async {
    try {
      await _reelService.addComment(
        reelId: reelId,
        text: text,
        parentCommentId: parentCommentId,
      );

      // Refresh the comments for this reel
      // The UI should handle this by re-fetching comments
    } catch (e) {
      throw Exception('Failed to add comment: $e');
    }
  }

  /// Get comments for a reel
  Future<List<ReelCommentModel>> getComments(String reelId) async {
    return await _reelService.getComments(reelId);
  }

  /// Like a comment
  Future<void> likeComment(String commentId) async {
    try {
      await _reelService.likeComment(commentId);
    } catch (e) {
      throw Exception('Failed to like comment: $e');
    }
  }

  // ===========================================================================
  // SWIPE ACTIONS
  // ===========================================================================

  /// Handle swipe to next reel
  void nextReel() {
    // The PageView handles this automatically
    // Just ensure the current reel's video is paused
  }

  /// Handle swipe to previous reel
  void previousReel() {
    // The PageView handles this automatically
    // Just ensure the current reel's video is paused
  }
}

/// Reels State
abstract class ReelsState {
  const ReelsState();
}

class ReelsInitial extends ReelsState {
  const ReelsInitial();
}

class ReelsLoading extends ReelsState {
  const ReelsLoading();
}

class ReelsLoadingMore extends ReelsState {
  final List<ReelModel> currentReels;
  final ReelFeedType feedType;

  const ReelsLoadingMore(this.currentReels, this.feedType);
}

class ReelsLoaded extends ReelsState {
  final List<ReelModel> reels;
  final ReelFeedType feedType;
  final String? error;

  const ReelsLoaded({required this.reels, required this.feedType, this.error});
}

class ReelsError extends ReelsState {
  final String message;

  const ReelsError({required this.message});
}

/// Feed Type Enum
enum ReelFeedType { forYou, following, trending, saved, hashtag, user }
