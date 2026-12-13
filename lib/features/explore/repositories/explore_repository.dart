import 'package:cloud_firestore/cloud_firestore.dart';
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

  /// Fetch trending topics/hashtags
  Future<List<TrendingTopic>> fetchTrendingTopics({int limit = 10}) async {
    try {
      final snapshot = await _firestore
          .collection('hashtags')
          .orderBy('postCount', descending: true)
          .limit(limit)
          .get();

      return snapshot.docs.map((doc) {
        return TrendingTopic(
          hashtag: doc['name'] ?? '',
          description: doc['description'] ?? '',
          postCount: doc['postCount'] ?? 0,
        );
      }).toList();
    } catch (e) {
      throw StateError('Could not load trending topics: $e');
    }
  }

  /// Fetch popular accounts
  Future<List<PopularAccount>> fetchPopularAccounts({int limit = 10}) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .orderBy('followersCount', descending: true)
          .limit(limit)
          .get();

      return snapshot.docs.map((doc) {
        return PopularAccount(
          uid: doc.id,
          displayName: doc['displayName'] ?? '',
          username: doc['username'] ?? '',
          photoUrl: doc['photoUrl'],
          isVerified: doc['isVerified'] ?? false,
          followersCount: doc['followersCount'] ?? 0,
        );
      }).toList();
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
