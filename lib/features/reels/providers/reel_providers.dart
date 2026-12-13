import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/reels/models/reel_model.dart';
import 'package:postgram/features/reels/repositories/reel_repository.dart';
import 'package:postgram/features/reels/services/reel_service.dart';

/// Data-layer providers for the Reels feature.
///
/// All reel feeds and per-reel interactions flow through
/// [ReelRepository]/[ReelService] (Firestore metadata + Cloudinary media).

final reelRepositoryProvider = Provider<ReelRepository>((ref) {
  return ReelRepository();
});

final reelServiceProvider = Provider<ReelService>((ref) {
  return ReelService(ref.watch(reelRepositoryProvider));
});

/// Which tab of the vertical reels feed is active.
enum ReelFeedType { forYou, following }

final reelFeedTypeProvider = StateProvider<ReelFeedType>(
  (ref) => ReelFeedType.forYou,
);

/// Paginated vertical reels feed (For You / Following).
class ReelFeedNotifier extends AsyncNotifier<List<ReelModel>> {
  static const int _pageSize = 10;

  List<ReelModel> _items = [];
  bool _hasMore = true;
  bool _loadingMore = false;
  String? _lastFetchedCursorId;
  Future<void>? _loadMoreTask;

  @override
  Future<List<ReelModel>> build() async {
    ref.watch(reelFeedTypeProvider);
    _items = [];
    _hasMore = true;
    _lastFetchedCursorId = null;
    return _fetchFirst();
  }

  Future<List<ReelModel>> _fetchFirst() async {
    final type = ref.read(reelFeedTypeProvider);
    final repo = ref.read(reelRepositoryProvider);

    final reels = type == ReelFeedType.following
        ? await repo.getFollowingReels(limit: _pageSize)
        : await repo.getTrendingReels(limit: _pageSize);

    _lastFetchedCursorId = reels.isEmpty ? null : reels.last.id;
    // De-duplicate defensively.
    final seen = <String>{};
    _items = reels.where((r) => seen.add(r.id)).toList()..shuffle(Random());
    _hasMore = reels.length >= _pageSize;
    return _items;
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetchFirst());
  }

  Future<void> loadMore() {
    if (_loadingMore) return _loadMoreTask ?? Future<void>.value();
    if (!_hasMore || state.isLoading) return Future<void>.value();
    final current = state.valueOrNull ?? _items;
    if (current.isEmpty) return Future<void>.value();
    _loadingMore = true;
    final task = _loadMorePage(current);
    _loadMoreTask = task;
    return task.whenComplete(() {
      _loadingMore = false;
      _loadMoreTask = null;
    });
  }

  Future<void> _loadMorePage(List<ReelModel> current) async {
    try {
      final type = ref.read(reelFeedTypeProvider);
      final repository = ref.read(reelRepositoryProvider);
      final reels = type == ReelFeedType.following
          ? await repository.getFollowingReels(
              limit: _pageSize,
              lastReelId: _lastFetchedCursorId,
            )
          : await repository.getTrendingReels(
              limit: _pageSize,
              lastReelId: _lastFetchedCursorId,
            );
      if (reels.isNotEmpty) _lastFetchedCursorId = reels.last.id;
      final seen = current.map((reel) => reel.id).toSet();
      final fresh = reels.where((reel) => seen.add(reel.id)).toList();
      _hasMore = reels.length >= _pageSize && fresh.isNotEmpty;
      _items = [...current, ...fresh..shuffle(Random())];
      state = AsyncValue.data(_items);
    } catch (_) {
      state = AsyncValue.data(current);
    }
  }

  /// Optimistic like toggle against the repository.
  Future<void> toggleLike(ReelModel reel) async {
    final liked = await ref.read(reelRepositoryProvider).likeReel(reel.id);
    _patch(
      reel.id,
      (r) => r.copyWith(
        isLiked: liked,
        likes: (r.likes + (liked ? 1 : -1)).clamp(0, 0x7fffffff).toInt(),
      ),
    );
  }

  /// Optimistic save toggle against the repository.
  Future<void> toggleSave(ReelModel reel) async {
    final saved = await ref.read(reelRepositoryProvider).saveReel(reel.id);
    _patch(
      reel.id,
      (r) => r.copyWith(
        isSaved: saved,
        saves: (r.saves + (saved ? 1 : -1)).clamp(0, 0x7fffffff).toInt(),
      ),
    );
  }

  void _patch(String id, ReelModel Function(ReelModel) change) {
    _items = [for (final r in _items) r.id == id ? change(r) : r];
    state = AsyncValue.data(_items);
  }

  /// Re-fetches one reel so counts/flags changed elsewhere (comments sheet,
  /// sound page, viewer) are reflected in the feed without reloading it all.
  Future<void> syncReel(String reelId) async {
    if (!_items.any((r) => r.id == reelId)) return;
    try {
      final fresh = await ref.read(reelRepositoryProvider).getReel(reelId);
      if (fresh == null) return;
      _patch(reelId, (r) => r.copyWith(
        likes: fresh.likes,
        comments: fresh.comments,
        shares: fresh.shares,
        saves: fresh.saves,
        views: fresh.views,
        isLiked: fresh.isLiked,
        isSaved: fresh.isSaved,
      ));
    } catch (_) {
      // Keep the optimistic state we already have.
    }
  }

  /// Hides a reel from the feed ("Not interested").
  void removeReel(String reelId) {
    if (!_items.any((r) => r.id == reelId)) return;
    _items = _items.where((r) => r.id != reelId).toList();
    state = AsyncValue.data(_items);
  }
}

final reelFeedProvider =
    AsyncNotifierProvider<ReelFeedNotifier, List<ReelModel>>(
      ReelFeedNotifier.new,
    );

/// One reel (e.g. deep-linked `/reels/:reelId`).
final reelByIdProvider = FutureProvider.family<ReelModel?, String>(
  (ref, reelId) => ref.watch(reelRepositoryProvider).getReel(reelId),
);

/// Related/more reels shown under a focused reel.
final relatedReelsProvider = FutureProvider.family<List<ReelModel>, String>((
  ref,
  reelId,
) {
  return ref.watch(reelRepositoryProvider).getRelatedReels(reelId);
});

/// Comments for a reel (real subcollection).
final reelCommentsProvider =
    FutureProvider.family<List<ReelCommentModel>, String>((ref, reelId) {
      return ref.watch(reelRepositoryProvider).getComments(reelId);
    });

/// Every comment + reply for a reel (reply counts resolved client-side).
final reelAllCommentsProvider =
    FutureProvider.family<List<ReelCommentModel>, String>((ref, reelId) {
      return ref.watch(reelRepositoryProvider).getAllComments(reelId);
    });

/// Public reels playing a sound (library track or `original_<reelId>`).
final reelsBySoundProvider = FutureProvider.family<List<ReelModel>, String>((
  ref,
  soundId,
) {
  return ref.watch(reelRepositoryProvider).getReelsBySound(soundId);
});

/// Whether the signed-in user follows [targetUid] (invalidate after toggling).
final reelIsFollowingProvider = FutureProvider.family<bool, String>((
  ref,
  targetUid,
) {
  final uid = ref.watch(authRepositoryProvider).currentUser?.uid ?? '';
  if (uid.isEmpty || targetUid.isEmpty || uid == targetUid) {
    return Future.value(false);
  }
  return ref.watch(followRepositoryProvider).isFollowing(uid, targetUid);
});

/// User profile reels grid.
final userReelsProvider = FutureProvider.family<List<ReelModel>, String>((
  ref,
  uid,
) {
  return ref.watch(reelRepositoryProvider).getUserReels(uid, limit: 500);
});

/// Saved reels for the signed-in user.
final savedReelsProvider = FutureProvider<List<ReelModel>>((ref) {
  return ref.watch(reelRepositoryProvider).getSavedReels();
});
