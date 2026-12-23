import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/analytics/event_tracker.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/feed/models/feed_post_model.dart';
import 'package:postgram/features/feed/repositories/feed_repository.dart';
import 'package:postgram/features/settings/models/feed_preferences_model.dart';
import 'package:postgram/features/settings/repositories/feed_preferences_repository.dart';
import 'package:postgram/features/settings/repositories/settings_repository.dart';

/// ============================================================================
/// FEED PROVIDERS
/// ============================================================================
///
/// Riverpod providers for feed state management
///
/// ============================================================================

// Feed tab enum
enum FeedTab { forYou, latest, following, groups, gaming }

/// Current feed tab provider
final feedTabProvider = StateProvider<FeedTab>((ref) => FeedTab.forYou);
FeedPostsNotifier _createFeedNotifier(Ref ref, {FeedTab? tab}) {
  final notifier = FeedPostsNotifier(
    ref.read(feedRepositoryProvider),
    uidResolver: () => ref.read(authRepositoryProvider).currentUser?.uid,
    preferencesRepository: ref.read(feedPreferencesRepositoryProvider),
    settingsRepository: ref.read(settingsRepositoryProvider),
    eventTracker: ref.read(eventTrackerProvider),
  );
  if (tab != null) {
    Future.microtask(() => notifier.loadInitial(tab: tab));
  }
  return notifier;
}

/// Latest posts provider
final latestPostsProvider =
    StateNotifierProvider<FeedPostsNotifier, AsyncValue<List<FeedPost>>>(
      (ref) => _createFeedNotifier(ref, tab: FeedTab.forYou),
    );

/// For You posts provider
///
/// Kept for invalidation by post actions. It is NOT auto-loaded: nobody
/// watches it (the home screen watches [latestPostsProvider] for the For You
/// tab), and the old microtask-triggered fetch doubled the app's startup
/// network cost.
final forYouPostsProvider =
    StateNotifierProvider<FeedPostsNotifier, AsyncValue<List<FeedPost>>>(
      (ref) => _createFeedNotifier(ref),
    );

/// Following posts provider
final followingPostsProvider =
    StateNotifierProvider<FeedPostsNotifier, AsyncValue<List<FeedPost>>>(
      (ref) => _createFeedNotifier(ref, tab: FeedTab.following),
    );

/// Group posts provider (with groupId parameter)
final groupPostsProvider =
    StateNotifierProvider.family<
      FeedPostsNotifier,
      AsyncValue<List<FeedPost>>,
      String
    >((ref, groupId) => _createFeedNotifier(ref, tab: FeedTab.groups));

/// New posts count provider
final newPostsCountProvider = FutureProvider<int>((ref) async {
  final repo = ref.read(feedRepositoryProvider);
  // For now, return 0 or fetch from some timestamp
  return repo.getNewPostsCount(
    lastViewedAt: DateTime.now().subtract(const Duration(hours: 1)),
  );
});

/// Feed posts notifier
class FeedPostsNotifier extends StateNotifier<AsyncValue<List<FeedPost>>> {
  final FeedRepository _repository;

  // Pagination state
  String? _lastPostId;
  bool _hasMore = true;
  bool _isLoadingMore = false;

  // Filter state
  FeedTab _currentTab = FeedTab.latest;
  String? _groupId;

  // Analytics: candidate count captured during the last fetch so the notifier
  // can report candidates-generated vs filtered to the feed rollup (spec §4).
  int _lastCandidates = 0;

  // Preference caches — fetched once per notifier lifetime instead of on
  // every page load, removing two Firebase round-trips from each pagination
  // step. Feed preferences change rarely and only via the preferences screen.
  FeedPreferences? _prefsCache;
  List<String>? _blockedWordsCache;

  FeedPostsNotifier(
    this._repository, {
    String? Function()? uidResolver,
    FeedPreferencesRepository? preferencesRepository,
    SettingsRepository? settingsRepository,
    EventTracker? eventTracker,
  }) : _uidResolver = uidResolver,
       _preferencesRepository = preferencesRepository,
       _settingsRepository = settingsRepository,
       _eventTracker = eventTracker,
       super(const AsyncValue.data([]));

  final String? Function()? _uidResolver;
  final FeedPreferencesRepository? _preferencesRepository;
  final SettingsRepository? _settingsRepository;
  final EventTracker? _eventTracker;

  String? get _userId => _uidResolver?.call();

  /// Load initial posts
  Future<void> loadInitial({FeedTab? tab, String? groupId}) async {
    _currentTab = tab ?? _currentTab;
    _groupId = groupId;
    _lastPostId = null;
    _hasMore = true;

    try {
      final sw = Stopwatch()..start();
      final posts = await _fetchPosts();
      sw.stop();
      state = AsyncValue.data(posts);
      _lastPostId = posts.isNotEmpty ? posts.last.id : null;
      _hasMore = posts.length >= 20; // Assuming page size of 20
      _recordImpressions(posts, 0);
      _recordFeedRequest(sw.elapsedMilliseconds, posts.length);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }

  /// Load more posts
  Future<void> loadMore() async {
    if (!_hasMore || _isLoadingMore) return;

    _isLoadingMore = true;
    try {
      final currentPosts = state.valueOrNull ?? [];
      final sw = Stopwatch()..start();
      final newPosts = await _fetchPosts();
      sw.stop();

      state = AsyncValue.data([...currentPosts, ...newPosts]);
      _lastPostId = newPosts.isNotEmpty ? newPosts.last.id : _lastPostId;
      _hasMore = newPosts.length >= 20;
      _recordImpressions(newPosts, currentPosts.length);
      _recordFeedRequest(sw.elapsedMilliseconds, newPosts.length);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    } finally {
      _isLoadingMore = false;
    }
  }

  /// Refresh posts
  Future<void> refresh() async {
    await loadInitial();
  }

  /// Optimistically patch one post in the current list, returning the
  /// previous state so the caller can revert on failure.
  AsyncValue<List<FeedPost>>? _optimisticPatch(
    String postId,
    FeedPost Function(FeedPost post) patch,
  ) {
    final posts = state.valueOrNull;
    if (posts == null) return null;
    final previous = state;
    var changed = false;
    state = AsyncValue.data([
      for (final post in posts)
        post.id == postId ? (changed = true, patch(post)).$2 : post,
    ]);
    return changed ? previous : null;
  }

  void _restore(AsyncValue<List<FeedPost>> previous) {
    state = previous;
  }

  /// Like a post (optimistic: the card updates instantly; on backend failure
  /// the previous state is restored and the error rethrown for feedback).
  Future<bool> likePost(String postId, String userId) async {
    final previous = _optimisticPatch(postId, (post) {
      final nextLiked = !post.isLiked;
      return post.copyWith(
        isLiked: nextLiked,
        likeCount: (post.likeCount + (nextLiked ? 1 : -1))
            .clamp(0, 1 << 31)
            .toInt(),
      );
    });
    try {
      return await _repository.likePost(postId: postId, userId: userId);
    } catch (e) {
      if (previous != null) _restore(previous);
      rethrow;
    }
  }

  /// Love a post (optimistic, same pattern as [likePost]).
  Future<bool> lovePost(String postId, String userId) async {
    final previous = _optimisticPatch(postId, (post) {
      final nextLoved = !post.isLoved;
      return post.copyWith(
        isLoved: nextLoved,
        loveCount: (post.loveCount + (nextLoved ? 1 : -1))
            .clamp(0, 1 << 31)
            .toInt(),
      );
    });
    try {
      return await _repository.lovePost(postId: postId, userId: userId);
    } catch (e) {
      if (previous != null) _restore(previous);
      rethrow;
    }
  }

  /// Toggle repost state for a post.
  Future<bool> repostPost(
    String postId,
    String userId, {
    String actorUsername = '',
    String actorDisplayName = '',
    String? actorPhotoUrl,
  }) async {
    final isReposted = await _repository.repostPost(
      postId: postId,
      userId: userId,
      actorUsername: actorUsername,
      actorDisplayName: actorDisplayName,
      actorPhotoUrl: actorPhotoUrl,
    );
    state.whenData((posts) {
      state = AsyncValue.data(
        posts.map((post) {
          if (post.id != postId) return post;
          final delta = isReposted == post.isReposted
              ? 0
              : (isReposted ? 1 : -1);
          return post.copyWith(
            isReposted: isReposted,
            shareCount: (post.shareCount + delta).clamp(0, 1 << 31).toInt(),
          );
        }).toList(),
      );
    });
    return isReposted;
  }

  /// Save a post (optimistic, same pattern as [likePost]).
  Future<bool> savePost(String postId, String userId) async {
    final previous = _optimisticPatch(postId, (post) {
      final nextSaved = !post.isSaved;
      return post.copyWith(
        isSaved: nextSaved,
        saveCount: (post.saveCount + (nextSaved ? 1 : -1))
            .clamp(0, 1 << 31)
            .toInt(),
      );
    });
    try {
      return await _repository.savePost(postId: postId, userId: userId);
    } catch (e) {
      if (previous != null) _restore(previous);
      rethrow;
    }
  }

  /// Synchronize an action completed from a post detail screen with the feed
  /// card already held in memory, without issuing the same write twice.
  void updatePostActionState(
    String postId, {
    bool? isLiked,
    bool? isSaved,
    bool? isReposted,
    int commentCountDelta = 0,
  }) {
    state.whenData((posts) {
      state = AsyncValue.data(
        posts.map((post) {
          if (post.id != postId) return post;

          final nextLiked = isLiked ?? post.isLiked;
          final nextSaved = isSaved ?? post.isSaved;
          final nextReposted = isReposted ?? post.isReposted;
          final likeDelta = nextLiked == post.isLiked
              ? 0
              : nextLiked
              ? 1
              : -1;
          final saveDelta = nextSaved == post.isSaved
              ? 0
              : nextSaved
              ? 1
              : -1;
          final repostDelta = nextReposted == post.isReposted
              ? 0
              : nextReposted
              ? 1
              : -1;

          return post.copyWith(
            isLiked: nextLiked,
            isSaved: nextSaved,
            isReposted: nextReposted,
            likeCount: (post.likeCount + likeDelta).clamp(0, 1 << 31).toInt(),
            saveCount: (post.saveCount + saveDelta).clamp(0, 1 << 31).toInt(),
            shareCount: (post.shareCount + repostDelta)
                .clamp(0, 1 << 31)
                .toInt(),
            commentCount: (post.commentCount + commentCountDelta)
                .clamp(0, 1 << 31)
                .toInt(),
          );
        }).toList(),
      );
    });
  }

  /// Record a served-impression for each post on a freshly loaded page, tagged
  /// with its absolute feed position and the active tab. Deduped per session by
  /// the tracker, so re-renders and refreshes never double-count (spec §3).
  void _recordImpressions(List<FeedPost> posts, int startOffset) {
    final tracker = _eventTracker;
    if (tracker == null || posts.isEmpty) return;
    final feedMode = _currentTab.name;
    for (var i = 0; i < posts.length; i++) {
      tracker.impression(
        posts[i].id,
        position: startOffset + i,
        feedMode: feedMode,
      );
    }
  }

  /// Report one feed request to the rollup: candidates generated, how many were
  /// filtered out by preferences, whether the page came back empty, and the
  /// measured generation latency (spec §4 "Feed Analytics").
  void _recordFeedRequest(int latencyMs, int delivered) {
    final tracker = _eventTracker;
    if (tracker == null) return;
    tracker.recordFeedRequest(
      candidates: _lastCandidates,
      filtered: (_lastCandidates - delivered).clamp(0, 1 << 31),
      empty: delivered == 0,
      latencyMs: latencyMs,
    );
  }

  /// Fetch posts based on current tab and enforce user feed preferences
  /// (muted keywords, blocked words, and topic prioritization).
  Future<List<FeedPost>> _fetchPosts() async {
    late final List<FeedPost> raw;
    switch (_currentTab) {
      case FeedTab.forYou:
        raw = await _repository.getForYouPosts(
          limit: 20,
          lastPostId: _lastPostId,
          engagedHashtags: await _engagedHashtags(),
        );
        break;
      case FeedTab.latest:
        raw = await _repository.getLatestPosts(
          limit: 20,
          lastPostId: _lastPostId,
        );
        break;
      case FeedTab.gaming:
        raw = await _repository.getLatestPosts(
          limit: 20,
          lastPostId: _lastPostId,
        );
        break;
      case FeedTab.following:
        raw = await _repository.getFollowingPosts(
          userId: _userId ?? '',
          limit: 20,
          lastPostId: _lastPostId,
        );
        break;
      case FeedTab.groups:
        if (_groupId != null) {
          raw = await _repository.getGroupPosts(
            groupId: _groupId!,
            limit: 20,
            lastPostId: _lastPostId,
          );
        } else {
          raw = await _repository.getLatestPosts(
            limit: 20,
            lastPostId: _lastPostId,
          );
        }
        break;
    }

    _lastCandidates = raw.length;
    return _applyPreferences(raw);
  }

  /// Lower-cased hashtags/topics the viewer has expressed interest in (selected
  /// feed topics). Loaded once and cached with the rest of the preferences so
  /// the For You ranker can apply topic affinity without an extra read per page.
  Future<Set<String>> _engagedHashtags() async {
    FeedPreferences prefs = _prefsCache ?? defaultFeedPreferences;
    if (_prefsCache == null) {
      final prefsRepo = _preferencesRepository;
      if (prefsRepo != null) {
        try {
          prefs = await prefsRepo.getFeedPreferences();
          _prefsCache = prefs;
        } catch (_) {}
      }
    }
    return prefs.selectedTopics
        .map((t) => t.name.trim().toLowerCase().replaceAll('#', ''))
        .where((t) => t.isNotEmpty)
        .toSet();
  }

  Future<List<FeedPost>> _applyPreferences(List<FeedPost> posts) async {
    if (posts.isEmpty) return posts;

    FeedPreferences prefs = _prefsCache ?? defaultFeedPreferences;
    final prefsRepo = _preferencesRepository;
    if (prefsRepo != null && _prefsCache == null) {
      try {
        prefs = await prefsRepo.getFeedPreferences();
        _prefsCache = prefs;
      } catch (_) {}
    }

    var blockedWords = _blockedWordsCache ?? const <String>[];
    final settingsRepo = _settingsRepository;
    if (settingsRepo != null && _blockedWordsCache == null) {
      try {
        blockedWords = await settingsRepo.watchBlockedWords().first;
        _blockedWordsCache = blockedWords;
      } catch (_) {}
    }

    final hiddenTerms = <String>{
      ...prefs.mutedKeywords.map((k) => k.trim().toLowerCase()),
      ...blockedWords.map((k) => k.trim().toLowerCase()),
    }..removeWhere((k) => k.isEmpty);

    var filtered = posts;
    if (hiddenTerms.isNotEmpty) {
      filtered = posts.where((post) {
        final haystack = [
          post.caption,
          ...(post.hashtags ?? const <String>[]),
        ].join(' ').toLowerCase();
        return !hiddenTerms.any(haystack.contains);
      }).toList();
    }

    // Topic prioritisation for For You now lives inside [FeedRanker] (scored
    // affinity), so we deliberately do NOT re-sort here — that would flatten the
    // algorithm's personalised ordering.

    return filtered;
  }
}
