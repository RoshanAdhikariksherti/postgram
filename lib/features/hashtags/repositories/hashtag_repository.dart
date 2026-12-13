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
      return posts.take(limit).toList();
    } catch (e) {
      return [];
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

  /// Get trending hashtags
  Future<List<HashtagModel>> getTrendingHashtags({int limit = 10}) async {
    try {
      final snapshot = await _firestore
          .collection('hashtags')
          .orderBy('postCount', descending: true)
          .limit(limit)
          .get();

      return snapshot.docs
          .map((doc) => HashtagModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      return [];
    }
  }
}
