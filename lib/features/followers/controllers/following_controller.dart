import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/feed/repositories/feed_repository.dart';
import 'package:postgram/features/followers/models/following_model.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/shared/models/user_profile.dart';

/// ============================================================================
/// FOLLOWING CONTROLLER
/// ============================================================================
///
/// Riverpod controller for managing following relationships.
/// Handles loading, filtering, and managing users the current user follows.
///
/// ============================================================================

/// State for following list
class FollowingState {
  final FollowingList followingList;
  final UserProfile? ownerProfile;
  final String? searchQuery;
  final FollowingFilter filter;
  final bool isMultiSelectMode;
  final Set<String> selectedUids;

  const FollowingState({
    this.followingList = const FollowingList(),
    this.ownerProfile,
    this.searchQuery,
    this.filter = FollowingFilter.all,
    this.isMultiSelectMode = false,
    this.selectedUids = const {},
  });

  /// Get filtered users
  List<FollowingUser> get filteredUsers {
    var users = followingList.users;

    // Apply search filter
    if (searchQuery != null && searchQuery!.isNotEmpty) {
      final query = searchQuery!.toLowerCase();
      users = users.where((u) {
        return u.user.displayName.toLowerCase().contains(query) ||
            u.user.username.toLowerCase().contains(query);
      }).toList();
    }

    // Apply category filter
    switch (filter) {
      case FollowingFilter.mutual:
        users = users.where((u) => u.mutualFollowers > 0).toList();
        break;
      case FollowingFilter.verified:
        users = users.where((u) => u.isVerified).toList();
        break;
      case FollowingFilter.recent:
        users = List<FollowingUser>.from(users)
          ..sort((a, b) => (b.followedAt ?? DateTime(0))
              .compareTo(a.followedAt ?? DateTime(0)));
        break;
      case FollowingFilter.all:
        break;
    }

    return users;
  }

  /// Get selected users
  List<FollowingUser> get selectedUsers {
    return filteredUsers
        .where((u) => selectedUids.contains(u.user.uid))
        .toList();
  }

  /// Check if all are selected
  bool get allSelected =>
      selectedUids.length == filteredUsers.length && filteredUsers.isNotEmpty;

  /// Copy with method
  FollowingState copyWith({
    FollowingList? followingList,
    UserProfile? ownerProfile,
    String? searchQuery,
    bool clearSearchQuery = false,
    FollowingFilter? filter,
    bool? isMultiSelectMode,
    Set<String>? selectedUids,
  }) {
    return FollowingState(
      followingList: followingList ?? this.followingList,
      ownerProfile: ownerProfile ?? this.ownerProfile,
      searchQuery: clearSearchQuery ? null : searchQuery ?? this.searchQuery,
      filter: filter ?? this.filter,
      isMultiSelectMode: isMultiSelectMode ?? this.isMultiSelectMode,
      selectedUids: selectedUids ?? this.selectedUids,
    );
  }
}

/// Initial state
const FollowingState initialFollowingState = FollowingState();

/// Controller provider
final followingControllerProvider =
    StateNotifierProvider<FollowingController, FollowingState>((ref) {
  final repository = ref.watch(followRepositoryProvider);
  final profiles = ref.watch(profileRepositoryProvider);
  final feed = ref.watch(feedRepositoryProvider);
  return FollowingController(repository, profiles, feed);
});

/// Controller class
class FollowingController extends StateNotifier<FollowingState> {
  final FollowRepository _repository;
  final ProfileRepository _profiles;
  final FeedRepository _feed;
  int _loadRequest = 0;

  FollowingController(this._repository, this._profiles, this._feed)
      : super(initialFollowingState);

  /// Load following list for a user
  Future<void> loadFollowing(String uid) async {
    final request = ++_loadRequest;
    state = FollowingState(
      followingList: FollowingList(
        currentUserUid: uid,
        isLoading: true,
      ),
    );

    try {
      final ownerFuture = _profiles.getUserProfile(uid);
      final pageFuture = _repository.getFollowingPage(uid);
      final ownerProfile = await ownerFuture;
      final page = await pageFuture;
      final mutualCounts = await _repository.getMutualFollowerCounts(
        uid,
        page.users.map((user) => user.uid),
      );
      if (request != _loadRequest) return;

      final followingUsers = page.users
          .map((user) => FollowingUser(
                user: user,
                status: FollowingStatus.following,
                mutualFollowers: mutualCounts[user.uid] ?? 0,
                isVerified: user.isVerified,
                followedAt: page.followedAt[user.uid],
              ))
          .toList();

      state = state.copyWith(
        followingList: FollowingList(
          users: followingUsers,
          currentUserUid: uid,
          isLoading: false,
          hasMore: page.hasMore,
          cursorUid: page.cursorUid,
        ),
        ownerProfile: ownerProfile,
      );
    } catch (e) {
      if (request != _loadRequest) return;
      state = state.copyWith(
        followingList: state.followingList.copyWith(
          isLoading: false,
          error: 'Failed to load following: $e',
        ),
      );
    }
  }

  Future<void> loadMoreFollowing() async {
    final current = state.followingList;
    final uid = current.currentUserUid;
    final cursorUid = current.cursorUid;
    if (uid == null ||
        uid.isEmpty ||
        cursorUid == null ||
        !current.hasMore ||
        current.isLoadingMore) {
      return;
    }
    final request = _loadRequest;
    state = state.copyWith(
      followingList: current.copyWith(isLoadingMore: true, clearError: true),
    );
    try {
      final page = await _repository.getFollowingPage(uid, afterUid: cursorUid);
      final mutualCounts = await _repository.getMutualFollowerCounts(
        uid,
        page.users.map((user) => user.uid),
      );
      if (request != _loadRequest) return;
      final nextUsers = page.users.map((user) => FollowingUser(
            user: user,
            status: FollowingStatus.following,
            mutualFollowers: mutualCounts[user.uid] ?? 0,
            isVerified: user.isVerified,
            followedAt: page.followedAt[user.uid],
          ));
      state = state.copyWith(
        followingList: state.followingList.copyWith(
          users: [...state.followingList.users, ...nextUsers],
          cursorUid: page.cursorUid,
          hasMore: page.hasMore,
          isLoadingMore: false,
          clearCursor: !page.hasMore,
          clearError: true,
        ),
      );
    } catch (error) {
      if (request != _loadRequest) return;
      state = state.copyWith(
        followingList: state.followingList.copyWith(
          isLoadingMore: false,
          error: 'Could not load more accounts: $error',
        ),
      );
    }
  }

  /// Search following
  void search(String query) {
    state = state.copyWith(
      searchQuery: query.isEmpty ? null : query,
      clearSearchQuery: query.isEmpty,
    );
  }

  /// Set filter
  void setFilter(FollowingFilter filter) {
    state = state.copyWith(filter: filter);
  }

  /// Toggle follow status
  Future<void> toggleFollow(String uid, FollowingStatus newStatus) async {
    try {
      // Get the index
      final index = state.followingList.users.indexWhere(
        (u) => u.user.uid == uid,
      );

      if (index != -1) {
        // Update state immediately
        state = state.copyWith(
          followingList: state.followingList.updateUserStatus(uid, newStatus),
        );

        // Call repository
        if (newStatus == FollowingStatus.notFollowing) {
          await _repository.unfollowUser(
            currentUid: state.followingList.currentUserUid ?? '',
            targetUid: uid,
          );
        } else if (newStatus == FollowingStatus.following) {
          await _repository.followUser(
            currentUid: state.followingList.currentUserUid ?? '',
            targetUid: uid,
            isTargetPrivate: false,
          );
        }
      }
    } catch (e) {
      // Revert on error
      state = state.copyWith(
        followingList: state.followingList.updateUserStatus(
          uid,
          FollowingStatus.following,
        ),
      );
    }
  }

  /// Unfollow a user
  Future<void> unfollowUser(String uid) async {
    await toggleFollow(uid, FollowingStatus.notFollowing);
  }

  Future<bool> togglePostsMuted(String targetUid) {
    final currentUid = state.followingList.currentUserUid ?? '';
    return _feed.toggleMutedAuthor(userId: currentUid, authorId: targetUid);
  }

  Future<bool> toggleNotificationsMuted(String targetUid) {
    final currentUid = state.followingList.currentUserUid ?? '';
    return _repository.toggleNotificationMute(
      currentUid: currentUid,
      actorUid: targetUid,
    );
  }

  /// Follow a user
  Future<void> followUser(String uid) async {
    await toggleFollow(uid, FollowingStatus.following);
  }

  /// Toggle selection
  void toggleSelection(String uid) {
    final newSelected = Set<String>.from(state.selectedUids);

    if (newSelected.contains(uid)) {
      newSelected.remove(uid);
    } else {
      newSelected.add(uid);
    }

    state = state.copyWith(selectedUids: newSelected);
  }

  /// Toggle multi-select mode
  void toggleMultiSelectMode() {
    state = state.copyWith(
      isMultiSelectMode: !state.isMultiSelectMode,
      selectedUids: state.isMultiSelectMode ? {} : state.selectedUids,
    );
  }

  /// Select all
  void selectAll() {
    final allUids = state.filteredUsers.map((u) => u.user.uid).toSet();
    state = state.copyWith(selectedUids: allUids);
  }

  /// Deselect all
  void deselectAll() {
    state = state.copyWith(selectedUids: {});
  }

  /// Remove selected
  Future<void> removeSelected() async {
    for (final uid in state.selectedUids) {
      await unfollowUser(uid);
    }
    deselectAll();
  }

  /// Get following count
  int get followingCount => state.followingList.count;

  /// Get owner profile
  UserProfile? get ownerProfile => state.ownerProfile;

  /// Check if user is selected
  bool isSelected(String uid) => state.selectedUids.contains(uid);

  /// Check if following
  bool isFollowing(String uid) {
    return state.followingList.users
        .any((u) => u.user.uid == uid && u.isFollowing);
  }
}

/// Provider for following list
final followingListProvider = StateProvider<FollowingList>((ref) {
  return const FollowingList();
});
