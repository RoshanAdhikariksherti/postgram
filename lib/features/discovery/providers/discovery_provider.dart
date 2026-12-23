import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/discovery/models/user_suggestion_model.dart';
import 'package:postgram/features/discovery/repositories/discovery_repository.dart';
import 'package:postgram/features/discovery/repositories/popular_accounts_repository.dart';
import 'package:postgram/features/followers/providers/following_provider.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';

/// Discovery feature providers
final discoveryRepositoryProvider = Provider<DiscoveryRepository>((ref) {
  return DiscoveryRepository();
});

/// Dedicated repository for the dynamic, paginated Popular Accounts feed.
final popularAccountsRepositoryProvider =
    Provider<PopularAccountsRepository>((ref) {
  return PopularAccountsRepository();
});

/// User suggestions provider
final userSuggestionsProvider =
    FutureProvider<List<UserSuggestionModel>>((ref) async {
  final repository = ref.watch(discoveryRepositoryProvider);
  return repository.getSuggestedUsers();
});

/// Fully dynamic, cursor-paginated Popular Accounts feed, one instance per
/// category (`All` / `Verified` / `Creators` / `New`).
///
/// - Excludes the current user, already-followed accounts and pending follow
///   requests (read reactively from [followingUidsProvider] /
///   [sentFollowRequestsProvider]).
/// - [loadMore] appends the next ranked page using the stored Firestore cursor.
/// - [refresh] re-reads the current category from the top.
class PopularAccountsNotifier
    extends AutoDisposeFamilyAsyncNotifier<List<UserSuggestionModel>, String> {
  DocumentSnapshot? _cursor;
  bool _hasMore = true;
  bool _loadingMore = false;

  bool get hasMore => _hasMore;
  bool get isLoadingMore => _loadingMore;

  static const int _pageSize = 20;

  Set<String> _excludeUids() {
    final following =
        ref.read(followingUidsProvider).valueOrNull ?? const <String>{};
    final requested =
        ref.read(sentFollowRequestsProvider).valueOrNull ?? const <String>{};
    final self = ref.read(authRepositoryProvider).currentUser?.uid;
    return {...following, ...requested, if (self != null) self};
  }

  @override
  Future<List<UserSuggestionModel>> build(String category) async {
    _cursor = null;
    _hasMore = true;
    final page = await ref
        .watch(popularAccountsRepositoryProvider)
        .getPopularAccountsPage(
          category: category,
          limit: _pageSize,
          excludeUids: _excludeUids(),
        );
    _cursor = page.cursor;
    _hasMore = page.hasMore;
    return page.users;
  }

  /// Fetch and append the next page for the current category.
  Future<void> loadMore() async {
    if (_loadingMore || !_hasMore) return;
    final current = state.valueOrNull ?? const <UserSuggestionModel>[];
    if (current.isEmpty) return;
    _loadingMore = true;
    try {
      final page = await ref
          .read(popularAccountsRepositoryProvider)
          .getPopularAccountsPage(
            category: arg,
            limit: _pageSize,
            after: _cursor,
            excludeUids: _excludeUids(),
          );
      _cursor = page.cursor;
      _hasMore = page.hasMore;
      final existingIds = current.map((u) => u.id).toSet();
      final merged = [
        ...current,
        ...page.users.where((u) => !existingIds.contains(u.id)),
      ];
      state = AsyncData(merged);
    } finally {
      _loadingMore = false;
    }
  }

  /// Reload the current category from the top.
  Future<void> refresh() async {
    _cursor = null;
    _hasMore = true;
    final page = await ref
        .read(popularAccountsRepositoryProvider)
        .getPopularAccountsPage(
          category: arg,
          limit: _pageSize,
          excludeUids: _excludeUids(),
        );
    _cursor = page.cursor;
    _hasMore = page.hasMore;
    state = AsyncData(page.users);
  }
}

final popularAccountsFeedProvider =
    AsyncNotifierProvider.family.autoDispose<
        PopularAccountsNotifier,
        List<UserSuggestionModel>,
        String>(PopularAccountsNotifier.new);

/// Search user suggestions provider
final searchUserSuggestionsProvider =
    FutureProvider.family<List<UserSuggestionModel>, String>(
        (ref, query) async {
  final repository = ref.watch(discoveryRepositoryProvider);
  return repository.searchUsers(query);
});

/// Outcome of a successful follow attempt.
enum FollowOutcome {
  /// Followed immediately (the target account is public).
  following,

  /// A follow request was sent (the target account is private).
  requested,
}

/// Follow/unfollow provider.
///
/// Delegates to the canonical [FollowRepository] so every follow surface in the
/// app shares one correct implementation: the relationship is written to the
/// `users/{uid}/following` + `users/{target}/followers` subcollections (with
/// the `uid` field the Firestore security rules require), private accounts
/// receive a follow request instead of a direct follow, and the target user is
/// notified. Errors are rethrown so callers can roll back optimistic UI and
/// surface a message.
final followUserProvider =
    StateNotifierProvider<FollowUserNotifier, bool>((ref) {
  return FollowUserNotifier(ref);
});

class FollowUserNotifier extends StateNotifier<bool> {
  final Ref _ref;

  FollowUserNotifier(this._ref) : super(false);

  String get _uid => _ref.read(authRepositoryProvider).currentUser?.uid ?? '';

  /// Follows [userId]. Returns [FollowOutcome.following] for a public account
  /// or [FollowOutcome.requested] for a private one. Throws on failure.
  Future<FollowOutcome> followUser(String userId) async {
    if (userId.isEmpty) throw StateError('Cannot follow this account.');
    if (userId == _uid) throw StateError('You cannot follow yourself.');
    state = true; // loading
    try {
      final targetDoc = await FirebaseFirestore.instance
          .collection(AppConstants.usersCollection)
          .doc(userId)
          .get();
      final isPrivate = targetDoc.data()?['isPrivate'] == true;
      await _ref.read(followRepositoryProvider).followUser(
            currentUid: _uid,
            targetUid: userId,
            isTargetPrivate: isPrivate,
          );
      return isPrivate ? FollowOutcome.requested : FollowOutcome.following;
    } finally {
      if (mounted) state = false;
    }
  }

  /// Removes the follow relationship with [userId] (or a pending request).
  Future<void> unfollowUser(String userId) async {
    if (userId.isEmpty || userId == _uid) return;
    state = true; // loading
    try {
      await _ref.read(followRepositoryProvider).unfollowUser(
            currentUid: _uid,
            targetUid: userId,
          );
    } finally {
      if (mounted) state = false;
    }
  }

  /// Cancels a pending follow request the current user sent to [targetUid].
  Future<void> cancelFollowRequest(String targetUid) async {
    if (targetUid.isEmpty || targetUid == _uid) return;
    state = true; // loading
    try {
      await _ref.read(followRepositoryProvider).cancelFollowRequest(
            currentUid: _uid,
            targetUid: targetUid,
          );
    } finally {
      if (mounted) state = false;
    }
  }
}
