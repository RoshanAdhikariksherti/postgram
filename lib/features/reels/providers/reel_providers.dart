import 'dart:math';

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/analytics/event_tracker.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/reels/models/reel_model.dart';
import 'package:postgram/features/reels/repositories/reel_ranker.dart';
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
enum ReelFeedType { forYou, following, trending }

final reelFeedTypeProvider = StateProvider<ReelFeedType>(
  (ref) => ReelFeedType.forYou,
);

/// Engagement-ranked ordering for the For You feed (TikTok-style).
///
/// Delegates to the pure [ReelRanker] so every weight lives in
/// [ReelRankingConfig] and the engine stays UI/Firestore-independent (and later
/// swappable for a model call). The candidate pool is what the repository
/// already fetched — ranking never downloads the whole collection.
List<ReelModel> _rankForYou(
  List<ReelModel> reels,
  ReelRankContext ctx,
) {
  return ReelRanker.rank(reels, ctx, DateTime.now(), Random(),
      config: ReelRankingConfig.defaults);
}

/// Paginated vertical reels feed (For You / Following).
class ReelFeedNotifier extends AsyncNotifier<List<ReelModel>> {
  /// Following tab: how many reels to pull per network page (chronological).
  static const int _pageSize = 12;

  /// For You tab: how many recent reels to pull as the ranking candidate pool.
  /// A larger pool = better personalization; the ranked pool is served as a
  /// ready queue so swiping within it never waits on the network.
  static const int _poolSize = 30;

  List<ReelModel> _items = [];
  bool _hasMore = true;
  bool _loadingMore = false;
  String? _lastFetchedCursorId;
  Future<void>? _loadMoreTask;
  Set<String> _engagedCreators = const <String>{};
  Set<String> _followedCreators = const <String>{};
  Set<String> _interestHashtags = const <String>{};

  /// Ids already surfaced this session — used to gently penalise repeats so a
  /// refresh / next pool feels fresh instead of re-showing the same top reels.
  final Set<String> _servedIds = <String>{};

  /// Reels the viewer explicitly marked "Not interested" this session — excluded
  /// from the For You ranking until the next refresh.
  final Set<String> _notInterestedIds = <String>{};

  /// Persisted per-user behavioural signals (replays / skips / not-interested)
  /// loaded from `users/{uid}/reel_engagements` (rules-gated, Phase C/D).
  ReelEngagementSignals _signals = const ReelEngagementSignals();

  /// Builds the pure ranking context from cached affinity/behaviour data.
  ReelRankContext _rankContext() => ReelRankContext(
        followedCreators: _followedCreators,
        engagedCreators: _engagedCreators,
        interestHashtags: _interestHashtags,
        seenReelIds: _servedIds,
        notInterestedReelIds: {..._notInterestedIds, ..._signals.notInterestedReelIds},
        notInterestedCreators: _signals.notInterestedCreators,
        notInterestedHashtags: _signals.notInterestedHashtags,
        replaysByReel: _signals.replaysByReel,
        skippedReelIds: _signals.skippedReelIds,
      );

  @override
  Future<List<ReelModel>> build() async {
    ref.watch(reelFeedTypeProvider);
    _items = [];
    _hasMore = true;
    _lastFetchedCursorId = null;
    _servedIds.clear();
    _notInterestedIds.clear();
    return _fetchFirst();
  }

  Future<List<ReelModel>> _fetchFirst() async {
    final type = ref.read(reelFeedTypeProvider);
    final repo = ref.read(reelRepositoryProvider);
    // For You + Trending both need a broad recent candidate pool to rank over;
    // Following is a simple chronological page.
    final fetchSize = type == ReelFeedType.following ? _pageSize : _poolSize;

    // Affinity ids only gate For You ranking — fetch them in parallel with the
    // reels query instead of serially after it (saves round-trips).
    final engagedFuture = type == ReelFeedType.forYou
        ? repo.getEngagedCreatorIds()
        : Future.value(const <String>{});
    final followedFuture = type == ReelFeedType.forYou
        ? repo.getFollowedCreatorIds()
        : Future.value(const <String>{});
    final interestsFuture = type == ReelFeedType.forYou
        ? repo.getInterestHashtags()
        : Future.value(const <String>{});
    final signalsFuture = type == ReelFeedType.forYou
        ? repo.getReelEngagementSignals()
        : Future.value(const ReelEngagementSignals());
    final reelsFuture = type == ReelFeedType.following
        ? repo.getFollowingReels(limit: fetchSize)
        : repo.getTrendingReels(limit: fetchSize);
    final results = await Future.wait(
      [engagedFuture, reelsFuture, followedFuture, interestsFuture, signalsFuture],
    );

    final reels = (results[1] as List<ReelModel>);
    // Cursor tracks raw fetch order (createdAt desc), not the ranked order.
    _lastFetchedCursorId = reels.isEmpty ? null : reels.last.id;
    // De-duplicate defensively.
    final seen = <String>{};
    final unique = reels.where((r) => seen.add(r.id)).toList();
    switch (type) {
      case ReelFeedType.forYou:
        _engagedCreators = results[0] as Set<String>;
        _followedCreators = results[2] as Set<String>;
        _interestHashtags = results[3] as Set<String>;
        _signals = results[4] as ReelEngagementSignals;
        _items = _rankForYou(unique, _rankContext());
        break;
      case ReelFeedType.trending:
        _items = ReelRanker.rankTrending(unique, DateTime.now());
        break;
      case ReelFeedType.following:
        _items = unique;
        break;
    }
    _servedIds.addAll(_items.map((r) => r.id));
    _hasMore = reels.length >= fetchSize;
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
      final fetchSize = type == ReelFeedType.following ? _pageSize : _poolSize;
      final reels = type == ReelFeedType.following
          ? await repository.getFollowingReels(
              limit: fetchSize,
              lastReelId: _lastFetchedCursorId,
            )
          : await repository.getTrendingReels(
              limit: fetchSize,
              lastReelId: _lastFetchedCursorId,
            );
      if (reels.isNotEmpty) _lastFetchedCursorId = reels.last.id;
      final present = current.map((reel) => reel.id).toSet();
      final fresh = reels.where((reel) => present.add(reel.id)).toList();
      _hasMore = reels.length >= fetchSize && fresh.isNotEmpty;
      switch (type) {
        case ReelFeedType.forYou:
          // Rank the fresh candidate pool and append it to the tail. Appending
          // (instead of re-sorting the whole feed) keeps the current scroll
          // position stable while a new high-score queue is ready to swipe into.
          final ranked = _rankForYou(fresh, _rankContext());
          _items = [...current, ...ranked];
          _servedIds.addAll(ranked.map((reel) => reel.id));
          break;
        case ReelFeedType.trending:
          final ranked = ReelRanker.rankTrending(fresh, DateTime.now());
          _items = [...current, ...ranked];
          _servedIds.addAll(ranked.map((reel) => reel.id));
          break;
        case ReelFeedType.following:
          _items = [...current, ...fresh];
          _servedIds.addAll(fresh.map((reel) => reel.id));
          break;
      }
      state = AsyncValue.data(_items);
    } catch (_) {
      state = AsyncValue.data(current);
    }
  }

  /// Optimistic like toggle: UI updates instantly, server result confirmed
  /// afterwards, original state restored if the write fails.
  Future<void> toggleLike(ReelModel reel) async {
    final optimistic = !reel.isLiked;
    _patch(
      reel.id,
      (r) => r.copyWith(
        isLiked: optimistic,
        likes: (r.likes + (optimistic ? 1 : -1)).clamp(0, 0x7fffffff).toInt(),
      ),
    );
    try {
      final serverLiked = await ref.read(reelRepositoryProvider).likeReel(
            reel.id,
          );
      if (serverLiked != optimistic) {
        _patch(
          reel.id,
          (r) => r.copyWith(
            isLiked: serverLiked,
            likes: (r.likes + (serverLiked ? 1 : -1))
                .clamp(0, 0x7fffffff)
                .toInt(),
          ),
        );
      }
    } catch (_) {
      _patch(
        reel.id,
        (r) => r.copyWith(isLiked: reel.isLiked, likes: reel.likes),
      );
      rethrow;
    }
  }

  /// Optimistic save toggle: same pattern as [toggleLike].
  Future<void> toggleSave(ReelModel reel) async {
    final optimistic = !reel.isSaved;
    _patch(
      reel.id,
      (r) => r.copyWith(
        isSaved: optimistic,
        saves: (r.saves + (optimistic ? 1 : -1)).clamp(0, 0x7fffffff).toInt(),
      ),
    );
    try {
      final serverSaved = await ref.read(reelRepositoryProvider).saveReel(
            reel.id,
          );
      if (serverSaved != optimistic) {
        _patch(
          reel.id,
          (r) => r.copyWith(
            isSaved: serverSaved,
            saves: (r.saves + (serverSaved ? 1 : -1))
                .clamp(0, 0x7fffffff)
                .toInt(),
          ),
        );
      }
    } catch (_) {
      _patch(
        reel.id,
        (r) => r.copyWith(isSaved: reel.isSaved, saves: reel.saves),
      );
      rethrow;
    }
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

  /// Hides a reel from the feed ("Not interested"). The id is remembered for the
  /// session so the ranker excludes it across pagination, and persisted to the
  /// owner's `reel_engagements` so it survives refreshes and devices (spec §4).
  void removeReel(ReelModel reel) {
    _notInterestedIds.add(reel.id);
    final repo = ref.read(reelRepositoryProvider);
    unawaited(repo.markNotInterested(reel.id, reel.creatorId, reel.hashtags));
    ref.read(eventTrackerProvider).reelNotInterested(reel.id);
    if (!_items.any((r) => r.id == reel.id)) return;
    _items = _items.where((r) => r.id != reel.id).toList();
    state = AsyncValue.data(_items);
  }

  // --- Reel behavioural tracking (spec §4) ----------------------------------
  // Thin pass-throughs so the feed screen never touches the repository/tracker
  // directly. Each is best-effort and must never break playback.

  void trackImpression(ReelModel reel, {int? position, String? feedMode}) {
    ref
        .read(eventTrackerProvider)
        .reelImpression(reel.id, position: position, feedMode: feedMode);
  }

  void trackViewStart(ReelModel reel) =>
      ref.read(eventTrackerProvider).reelViewStart(reel.id);

  void trackReplay(String reelId, String creatorId) {
    ref.read(eventTrackerProvider).reelReplay(reelId);
    unawaited(ref.read(reelRepositoryProvider).recordReplay(reelId, creatorId));
  }

  void trackSkip(String reelId, String creatorId) {
    ref.read(eventTrackerProvider).reelSkip(reelId);
    unawaited(ref.read(reelRepositoryProvider).recordSkip(reelId, creatorId));
  }

  void trackProfileVisit(String creatorId) =>
      ref.read(eventTrackerProvider).reelProfileVisit(creatorId);

  /// Puts a freshly-published reel at the top of the current feed so it can be
  /// auto-played immediately after upload, without waiting for the server to
  /// index it into the trending/ranking query.
  void prependReel(ReelModel reel) {
    _items = [reel, ..._items.where((r) => r.id != reel.id)];
    state = AsyncValue.data(_items);
  }
}

final reelFeedProvider =
    AsyncNotifierProvider<ReelFeedNotifier, List<ReelModel>>(
      ReelFeedNotifier.new,
    );

/// Set to a reel id to ask the reels feed to scroll to and auto-play that
/// reel — used right after publishing so the creator sees their new reel
/// playing immediately. The feed clears it once consumed.
final reelFocusRequestProvider = StateProvider<String?>((ref) => null);

/// One reel (e.g. deep-linked `/reels/:reelId`).
final reelByIdProvider = FutureProvider.family<ReelModel?, String>(
  (ref, reelId) => ref.watch(reelRepositoryProvider).getReel(reelId),
);

/// Source reel referenced by a duet (null when unavailable).
final duetSourceReelProvider = FutureProvider.family<ReelModel?, String>(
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
///
/// Paginated: only the first page ([UserReelsNotifier.pageSize]) is fetched per
/// profile open instead of 500 at once. Call
/// `ref.read(userReelsProvider(uid).notifier).loadMore()` as the user scrolls
/// the media tab; `ref.invalidate(userReelsProvider(uid))` reloads page one.
final userReelsProvider = AsyncNotifierProvider.family
    .autoDispose<UserReelsNotifier, List<ReelModel>, String>(
      UserReelsNotifier.new,
    );

class UserReelsNotifier
    extends AutoDisposeFamilyAsyncNotifier<List<ReelModel>, String> {
  static const int pageSize = 30;

  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  bool _hasMore = true;
  bool _loadingMore = false;

  @override
  Future<List<ReelModel>> build(String arg) async {
    _cursor = null;
    _hasMore = true;
    _loadingMore = false;
    final page = await ref
        .watch(reelRepositoryProvider)
        .getReelsPage(arg, pageSize: pageSize);
    _cursor = page.cursor;
    _hasMore = page.hasMore;
    return page.reels;
  }

  Future<void> loadMore() async {
    if (_loadingMore || !_hasMore || arg.isEmpty) return;
    _loadingMore = true;
    try {
      final page = await ref
          .read(reelRepositoryProvider)
          .getReelsPage(arg, pageSize: pageSize, before: _cursor);
      final current = state.valueOrNull ?? const <ReelModel>[];
      final seen = current.map((r) => r.id).toSet();
      final merged = [
        ...current,
        ...page.reels.where((r) => seen.add(r.id)),
      ];
      _cursor = page.cursor ?? _cursor;
      _hasMore = page.hasMore;
      state = AsyncValue.data(merged);
    } finally {
      _loadingMore = false;
    }
  }
}

/// Saved reels for the signed-in user.
final savedReelsProvider = FutureProvider<List<ReelModel>>((ref) {
  return ref.watch(reelRepositoryProvider).getSavedReels();
});

/// Live stream of the signed-in user's saved reels (with save timestamps) for
/// the unified bookmarks system. Re-saving or un-saving a reel updates every
/// listener immediately.
final savedReelsStreamProvider = StreamProvider<List<SavedReel>>((ref) {
  return ref.watch(reelRepositoryProvider).streamSavedReels();
});

/// Live set of the signed-in user's saved reel ids — shared source of truth for
/// the reels feed save button and the bookmarks system, so saving from the feed
/// or elsewhere stays consistent and updates in real time.
final savedReelIdsProvider = StreamProvider<Set<String>>((ref) {
  return ref.watch(reelRepositoryProvider).streamSavedReelIds();
});
