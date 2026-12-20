import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';

/// Current user's followed account IDs, shared by discovery and feed cards.
final followingUidsProvider = StreamProvider.autoDispose<Set<String>>((ref) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid ?? '';
  return ref.watch(followRepositoryProvider).streamFollowingUids(uid);
});

/// Target account IDs the current user has a pending follow request to
/// (private accounts). Lets discovery/feed surfaces restore the "Requested"
/// button state after a reload.
final sentFollowRequestsProvider = StreamProvider.autoDispose<Set<String>>((ref) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid ?? '';
  return ref.watch(followRepositoryProvider).streamSentFollowRequestUids(uid);
});
