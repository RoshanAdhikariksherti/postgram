import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/hashtags/models/hashtag_model.dart';
import 'package:postgram/shared/models/post_model.dart';

/// Hashtag Repository - Manages hashtag data and operations
final hashtagRepositoryProvider = Provider<HashtagRepository>((ref) {
  return HashtagRepository(FirebaseFirestore.instance);
});

class HashtagRepository {
  final FirebaseFirestore _firestore;

  HashtagRepository(this._firestore);

  /// Get hashtag by name.
  ///
  /// A hashtag that has no catalogue document yet still returns a model, so
  /// the detail screen can show the tag and the posts that use it.
  Future<HashtagModel?> getHashtag(String hashtagName) async {
    final name = hashtagName.toLowerCase().replaceAll('#', '');
    if (name.isEmpty) return null;
    try {
      final doc = await _firestore.collection('hashtags').doc(name).get();
      final followers = await _firestore
          .collection('hashtags')
          .doc(name)
          .collection('followers')
          .get();

      if (doc.exists) {
        return HashtagModel.fromFirestore(doc).copyWith(
              followerCount: followers.docs.length,
            );
      }

      final posts = await getPostsForHashtag(hashtag: name, limit: 100);
      return HashtagModel(
        name: name,
        postCount: posts.length,
        followerCount: followers.docs.length,
      );
    } catch (e) {
      return HashtagModel(name: name);
    }
  }

  /// Get posts for a specific hashtag
  Future<List<PostModel>> getPostsForHashtag({
    required String hashtag,
    String sortBy = 'trending',
    int limit = 20,
    DocumentSnapshot? lastDocument,
  }) async {
    try {
      final normalized = hashtag.toLowerCase().replaceAll('#', '');
      final values = <String>{normalized, '#$normalized'};
      final snapshots = await Future.wait([
        for (final value in values)
          _firestore
              .collection('posts')
              .where('audience', isEqualTo: 'public')
              .where('hashtags', arrayContains: value)
              .limit(limit)
              .get(),
      ]);
      final byId = <String, PostModel>{};
      for (final snapshot in snapshots) {
        for (final doc in snapshot.docs) {
          byId.putIfAbsent(doc.id, () => PostModel.fromFirestore(doc));
        }
      }
      final posts = byId.values.toList()
        ..sort((a, b) => sortBy == 'trending'
            ? b.likesCount.compareTo(a.likesCount)
            : b.createdAt.compareTo(a.createdAt));
      if (posts.isNotEmpty) return posts.take(limit).toList();
      // Composite (audience + hashtags) query returned nothing usable — try the
      // client-side fallback so the screen still works if that index is absent.
      return _fallbackPostsForHashtag(normalized, sortBy, limit);
    } catch (e) {
      return _fallbackPostsForHashtag(
        hashtag.toLowerCase().replaceAll('#', ''),
        sortBy,
        limit,
      );
    }
  }

  /// Fallback used when the array-contains query throws (missing composite
  /// index) or yields nothing: scan recent public posts (covered by the
  /// audience+createdAt index) and filter by the hashtag in memory.
  Future<List<PostModel>> _fallbackPostsForHashtag(
    String normalized,
    String sortBy,
    int limit,
  ) async {
    try {
      final snapshot = await _firestore
          .collection('posts')
          .where('audience', isEqualTo: 'public')
          .orderBy('createdAt', descending: true)
          .limit(300)
          .get();
      final matches = <PostModel>[];
      for (final doc in snapshot.docs) {
        final raw = doc.data()['hashtags'];
        if (raw is! List) continue;
        final has = raw.any((t) =>
            t is String &&
            t.trim().toLowerCase().replaceAll('#', '') == normalized);
        if (has) matches.add(PostModel.fromFirestore(doc));
      }
      matches.sort((a, b) => sortBy == 'trending'
          ? b.likesCount.compareTo(a.likesCount)
          : b.createdAt.compareTo(a.createdAt));
      return matches.take(limit).toList();
    } catch (_) {
      return const [];
    }
  }

  /// Follow a hashtag
  Future<void> followHashtag(String hashtagName, String userId) async {
    final name = hashtagName.toLowerCase().replaceAll('#', '');
    final userRef = _firestore.collection('users').doc(userId);
    final followRef = userRef.collection('followedHashtags').doc(name);
    await _firestore.runTransaction((transaction) async {
      final followSnapshot = await transaction.get(followRef);
      if (followSnapshot.exists) return;
      transaction.set(followRef, {
        'name': name,
        'followedAt': FieldValue.serverTimestamp(),
      });
    });

    // The catalogue keeps the follower list of the hashtag.
    await _firestore
        .collection('hashtags')
        .doc(name)
        .collection('followers')
        .doc(userId)
        .set({'uid': userId, 'followedAt': FieldValue.serverTimestamp()});
  }

  /// Unfollow a hashtag
  Future<void> unfollowHashtag(String hashtagName, String userId) async {
    final name = hashtagName.toLowerCase().replaceAll('#', '');
    final followRef = _firestore
        .collection('users')
        .doc(userId)
        .collection('followedHashtags')
        .doc(name);
    await _firestore.runTransaction((transaction) async {
      final followSnapshot = await transaction.get(followRef);
      if (!followSnapshot.exists) return;
      transaction.delete(followRef);
    });

    await _firestore
        .collection('hashtags')
        .doc(name)
        .collection('followers')
        .doc(userId)
        .delete();
  }

  /// Check if user follows a hashtag
  Future<bool> isFollowingHashtag(String hashtagName, String userId) async {
    final name = hashtagName.toLowerCase().replaceAll('#', '');
    final doc = await _firestore
        .collection('users')
        .doc(userId)
        .collection('followedHashtags')
        .doc(name)
        .get();
    return doc.exists;
  }

  /// Get trending hashtags, derived live from recent public posts.
  ///
  /// The `hashtags` catalogue collection is not maintained on every post write,
  /// so ranking directly from the posts (the same source `fetchTrendingTopics`
  /// uses) keeps this correct and dynamic without a background job. Follower
  /// counts are read from the `hashtags/{name}/followers` subcollection, which
  /// `followHashtag` does maintain.
  Future<List<HashtagModel>> getTrendingHashtags({int limit = 10}) async {
    try {
      final snapshot = await _firestore
          .collection('posts')
          .where('audience', isEqualTo: 'public')
          .orderBy('createdAt', descending: true)
          .limit(300)
          .get();

      final counts = <String, int>{};
      final latest = <String, DateTime>{};
      for (final doc in snapshot.docs) {
        final rawTags = doc.data()['hashtags'];
        if (rawTags is! List) continue;
        final createdAt = _asDate(doc.data()['createdAt']);
        for (final raw in rawTags) {
          if (raw is! String) continue;
          final tag = raw.trim().toLowerCase().replaceAll('#', '');
          if (tag.isEmpty) continue;
          counts[tag] = (counts[tag] ?? 0) + 1;
          if (createdAt != null &&
              (latest[tag] == null || createdAt.isAfter(latest[tag]!))) {
            latest[tag] = createdAt;
          }
        }
      }

      final top = counts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      final result = <HashtagModel>[];
      for (final entry in top.take(limit)) {
        final name = entry.key;
        var followerCount = 0;
        try {
          final followers = await _firestore
              .collection('hashtags')
              .doc(name)
              .collection('followers')
              .get();
          followerCount = followers.docs.length;
        } catch (_) {
          followerCount = 0;
        }
        result.add(
          HashtagModel(
            name: name,
            postCount: entry.value,
            followerCount: followerCount,
            updatedAt: latest[name] ?? DateTime.now(),
          ),
        );
      }
      return result;
    } catch (e) {
      return [];
    }
  }

  static DateTime? _asDate(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
