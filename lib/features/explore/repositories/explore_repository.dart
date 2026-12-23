import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/features/explore/models/explore_models.dart';

/// ============================================================================
/// EXPLORE REPOSITORY
/// ============================================================================
///
/// Repository for fetching trending topics, popular accounts, and discover content.
///
/// ============================================================================

class ExploreRepository {
  final FirebaseFirestore _firestore;

  const ExploreRepository(this._firestore);

  /// Fetch trending topics/hashtags, derived live from recent public posts.
  ///
  /// The `hashtags` catalogue collection is not maintained on every post write,
  /// so aggregating directly from posts keeps this correct and dynamic (the
  /// same source the dedicated trending feature uses) instead of returning an
  /// empty list from a never-populated collection.
  Future<List<TrendingTopic>> fetchTrendingTopics({int limit = 10}) async {
    try {
      final snapshot = await _firestore
          .collection('posts')
          .where('audience', isEqualTo: 'public')
          .orderBy('createdAt', descending: true)
          .limit(300)
          .get();

      final counts = <String, int>{};
      for (final doc in snapshot.docs) {
        final rawTags = doc.data()['hashtags'];
        if (rawTags is! List) continue;
        for (final raw in rawTags) {
          if (raw is! String) continue;
          final tag = raw.trim().toLowerCase().replaceAll('#', '');
          if (tag.isEmpty) continue;
          counts[tag] = (counts[tag] ?? 0) + 1;
        }
      }

      final ranked = counts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      return ranked.take(limit).map((entry) {
        return TrendingTopic(
          hashtag: '#${entry.key}',
          description:
              '${entry.value} ${entry.value == 1 ? 'post' : 'posts'} using this tag',
          postCount: entry.value,
        );
      }).toList();
    } catch (e) {
      throw StateError('Could not load trending topics: $e');
    }
  }

  /// Fetch popular accounts (home rail + discover).
  ///
  /// Same canonical ranking as the discovery `users` query: ordered by
  /// `followersCount` (descending). Deactivated accounts and the current user
  /// are filtered out so the rail stays consistent with the full Popular
  /// Accounts screen.
  Future<List<PopularAccount>> fetchPopularAccounts({int limit = 10}) async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      final snapshot = await _firestore
          .collection('users')
          .orderBy('followersCount', descending: true)
          .limit(limit * 3)
          .get();

      return snapshot.docs
          .where((doc) =>
              doc['username'] != null &&
              (doc['username'] as String).isNotEmpty &&
              doc.id != uid &&
              doc['isDeactivated'] != true)
          .map((doc) {
            return PopularAccount(
              uid: doc.id,
              displayName: doc['displayName'] ?? '',
              username: doc['username'] ?? '',
              photoUrl: doc['photoUrl'],
              isVerified: doc['isVerified'] ?? false,
              followersCount: (doc['followersCount'] as num?)?.toInt() ?? 0,
            );
          })
          .take(limit)
          .toList();
    } catch (e) {
      throw StateError('Could not load popular accounts: $e');
    }
  }

  /// Fetch discover posts
  Future<List<DiscoverPost>> fetchDiscoverPosts({
    DiscoverFilter filter = DiscoverFilter.top,
    int limit = 20,
  }) async {
    try {
      final snapshot = await _firestore
          .collection('posts')
          .where('audience', isEqualTo: 'public')
          .orderBy('likeCount', descending: true)
          .limit(limit * 4)
          .get();

// photos/videos are filtered in memory: an inequality filter combined with
// orderBy(likeCount) needs a composite index that Firestore rejects for
// array fields such as mediaUrls.
      final filtered = snapshot.docs.where((doc) {
        if (filter == DiscoverFilter.photos) {
          final mediaUrls = doc['mediaUrls'];
          return mediaUrls is List && mediaUrls.isNotEmpty;
        }
        if (filter == DiscoverFilter.videos) {
          final videoUrl = doc['videoUrl'];
          return videoUrl is String && videoUrl.isNotEmpty;
        }
        return true;
      }).take(limit);

      return filtered.map((doc) {
        final d = doc.data();
        final mediaUrls = d['mediaUrls'];
        final videoUrl = d['videoUrl']?.toString();
        return DiscoverPost(
          id: doc.id,
          imageUrl: mediaUrls is List && mediaUrls.isNotEmpty
              ? mediaUrls.first as String?
              : d['imageUrl'] as String?,
          likeCount: (d['likesCount'] ?? d['likeCount'] ?? 0) as int,
          authorName: (d['authorDisplayName'] ?? d['authorUsername'] ?? 'Postgram User').toString(),
          authorPhotoUrl: d['authorPhotoUrl']?.toString(),
          isVerified: d['authorIsVerified'] == true,
          caption: (d['content'] ?? d['caption'] ?? '').toString(),
          isVideo: videoUrl != null && videoUrl.isNotEmpty,
        );
      }).toList();
    } catch (e) {
      throw StateError('Could not load discover posts: $e');
    }
  }

  /// Search for content
  Future<List<dynamic>> search(String query) async {
    try {
      final postsSnapshot = await _firestore
          .collection('posts')
          .where('audience', isEqualTo: 'public')
          .where('content', isGreaterThanOrEqualTo: query)
          .where('content', isLessThan: '${query}z')
          .limit(10)
          .get();

      final usersSnapshot = await _firestore
          .collection('users')
          .where('username', isGreaterThanOrEqualTo: query)
          .where('username', isLessThan: '${query}z')
          .limit(10)
          .get();

      return [...postsSnapshot.docs, ...usersSnapshot.docs];
    } catch (e) {
      return [];
    }
  }
}
