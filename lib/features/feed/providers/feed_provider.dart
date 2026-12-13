import 'package:flutter_riverpod/flutter_riverpod.dart';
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
final forYouPostsProvider =
    StateNotifierProvider<FeedPostsNotifier, AsyncValue<List<FeedPost>>>(
      (ref) => _createFeedNotifier(ref, tab: FeedTab.forYou),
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

  FeedPostsNotifier(
    this._repository, {
    String? Function()? uidResolver,
    FeedPreferencesRepository? preferencesRepository,
    SettingsRepository? settingsRepository,
  }) : _uidResolver = uidResolver,
       _preferencesRepository = preferencesRepository,
       _settingsRepository = settingsRepository,
       super(const AsyncValue.data([]));

  final String? Function()? _uidResolver;
  final FeedPreferencesRepository? _preferencesRepository;
  final SettingsRepository? _settingsRepository;

  String? get _userId => _uidResolver?.call();

  /// Load initial posts
  Future<void> loadInitial({FeedTab? tab, String? groupId}) async {
    _currentTab = tab ?? _currentTab;
    _groupId = groupId;
    _lastPostId = null;
    _hasMore = true;

    try {
      final posts = await _fetchPosts();
      state = AsyncValue.data(posts);
      _lastPostId = posts.isNotEmpty ? posts.last.id : null;
      _hasMore = posts.length >= 20; // Assuming page size of 20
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
      final newPosts = await _fetchPosts();

      state = AsyncValue.data([...currentPosts, ...newPosts]);
      _lastPostId = newPosts.isNotEmpty ? newPosts.last.id : _lastPostId;
      _hasMore = newPosts.length >= 20;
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

  /// Like a post
  Future<bool> likePost(String postId, String userId) async {
    final isLiked = await _repository.likePost(postId: postId, userId: userId);
    state.whenData((posts) {
      state = AsyncValue.data(
        posts.map((post) {
          if (post.id != postId) return post;
          final delta = isLiked == post.isLiked ? 0 : (isLiked ? 1 : -1);
          return post.copyWith(
            isLiked: isLiked,
            likeCount: (post.likeCount + delta).clamp(0, 1 << 31).toInt(),
          );
        }).toList(),
      );
    });
    return isLiked;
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

  /// Save a post
  Future<bool> savePost(String postId, String userId) async {
    final isSaved = await _repository.savePost(postId: postId, userId: userId);
    state.whenData((posts) {
      state = AsyncValue.data(
        posts.map((post) {
          if (post.id != postId) return post;
          final delta = isSaved == post.isSaved ? 0 : (isSaved ? 1 : -1);
          return post.copyWith(
            isSaved: isSaved,
            saveCount: (post.saveCount + delta).clamp(0, 1 << 31).toInt(),
          );
        }).toList(),
      );
    });
    return isSaved;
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

  /// Fetch posts based on current tab and enforce user feed preferences
  /// (muted keywords, blocked words, and topic prioritization).
  Future<List<FeedPost>> _fetchPosts() async {
    late final List<FeedPost> raw;
    switch (_currentTab) {
      case FeedTab.forYou:
        raw = await _repository.getForYouPosts(
          limit: 20,
          lastPostId: _lastPostId,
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

    return _applyPreferences(raw);
  }

  Future<List<FeedPost>> _applyPreferences(List<FeedPost> posts) async {
    if (posts.isEmpty) return posts;

    FeedPreferences prefs = defaultFeedPreferences;
    final prefsRepo = _preferencesRepository;
    if (prefsRepo != null) {
      try {
        prefs = await prefsRepo.getFeedPreferences();
      } catch (_) {}
    }

    var blockedWords = const <String>[];
    final settingsRepo = _settingsRepository;
    if (settingsRepo != null) {
      try {
        blockedWords = await settingsRepo.watchBlockedWords().first;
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

    if (_currentTab == FeedTab.forYou && prefs.selectedTopics.isNotEmpty) {
      final topicTerms = prefs.selectedTopics
          .map((t) => t.name.toLowerCase())
          .toSet();
      filtered.sort((a, b) {
        final aMatch = _matchesTopic(a, topicTerms) ? 1 : 0;
        final bMatch = _matchesTopic(b, topicTerms) ? 1 : 0;
        return bMatch.compareTo(aMatch);
      });
    }

    return filtered;
  }

  bool _matchesTopic(FeedPost post, Set<String> topicTerms) {
    final text = [
      post.caption,
      ...(post.hashtags ?? const <String>[]),
    ].join(' ').toLowerCase();
    return topicTerms.any(text.contains);
  }
}
