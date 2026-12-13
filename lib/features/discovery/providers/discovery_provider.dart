import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/discovery/models/user_suggestion_model.dart';
import 'package:postgram/features/discovery/repositories/discovery_repository.dart';

/// Discovery feature providers
final discoveryRepositoryProvider = Provider<DiscoveryRepository>((ref) {
  return DiscoveryRepository();
});

/// User suggestions provider
final userSuggestionsProvider =
    FutureProvider<List<UserSuggestionModel>>((ref) async {
  final repository = ref.watch(discoveryRepositoryProvider);
  return repository.getSuggestedUsers();
});

/// Search user suggestions provider
final searchUserSuggestionsProvider =
    FutureProvider.family<List<UserSuggestionModel>, String>(
        (ref, query) async {
  final repository = ref.watch(discoveryRepositoryProvider);
  return repository.searchUsers(query);
});

/// Follow/unfollow provider
final followUserProvider =
    StateNotifierProvider<FollowUserNotifier, bool>((ref) {
  return FollowUserNotifier(ref.watch(discoveryRepositoryProvider));
});

class FollowUserNotifier extends StateNotifier<bool> {
  final DiscoveryRepository _repository;

  FollowUserNotifier(this._repository) : super(false);

  Future<void> followUser(String userId) async {
    state = true; // Loading
    try {
      await _repository.followUser(userId);
      state = false;
    } catch (e) {
      state = false;
      rethrow;
    }
  }

  Future<void> unfollowUser(String userId) async {
    state = true; // Loading
    try {
      await _repository.unfollowUser(userId);
      state = false;
    } catch (e) {
      state = false;
      rethrow;
    }
  }
}
