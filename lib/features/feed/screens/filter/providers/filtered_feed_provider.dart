import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/feed/models/feed_post_model.dart';
import 'package:postgram/features/feed/repositories/feed_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/shared/models/user_profile.dart';

import '../models/feed_filter.dart';
import 'feed_filter_provider.dart';

/// Server-side filtered feed for the active [feedFilterProvider].
///
/// When the user has filters on, the home feed watches this instead of the
/// plain [latestPostsProvider] so the hashtag / author / date constraints are
/// pushed into a real Firestore query (drawing from the whole collection) rather
/// than only trimming the already-loaded window. Content-type / media-only are
/// still refined client-side on top of this page by the feed screen.
final serverFilteredFeedProvider =
    FutureProvider.autoDispose<List<FeedPost>>((ref) async {
  final filter = ref.watch(feedFilterProvider);
  if (!filter.hasFilters) return const <FeedPost>[];

  final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

  // Resolve people / following-only constraints to author uids.
  List<String>? authorUids;
  final List<UserProfile> following = uid.isEmpty
      ? const <UserProfile>[]
      : (ref.watch(profileFollowingProvider(uid)).valueOrNull ??
            const <UserProfile>[]);
  final usernameToUid = {for (final p in following) p.username: p.uid};
  final followingUids = [for (final p in following) p.uid];

  if (filter.selectedPeople.isNotEmpty) {
    final uids = filter.selectedPeople
        .map((name) => usernameToUid[name])
        .whereType<String>()
        .toList();
    // If none of the chosen people resolve (e.g. not followed), fall back to
    // the plain query and let the client-side people filter drop the rest.
    if (uids.isNotEmpty) authorUids = uids;
  } else if (filter.followingOnly && followingUids.isNotEmpty) {
    authorUids = followingUids.take(30).toList();
  }

  final now = DateTime.now();
  final DateTime? since = switch (filter.dateRange) {
    DateRange.today => DateTime(now.year, now.month, now.day),
    DateRange.thisWeek => now.subtract(const Duration(days: 7)),
    DateRange.thisMonth => DateTime(now.year, now.month, 1),
    DateRange.anyTime => null,
  };

  return ref.read(feedRepositoryProvider).getFilteredPosts(
    hashtags: filter.selectedHashtags,
    authorUids: authorUids,
    since: since,
  );
});
