import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/shared/models/post_model.dart';

final bookmarkRepositoryProvider = Provider<BookmarkRepository>((ref) {
  return BookmarkRepository();
});

/// A saved post together with the moment it was saved.
@immutable
class BookmarkEntry {
  const BookmarkEntry({required this.postId, required this.savedAt, this.post});

  final String postId;
  final DateTime savedAt;

  /// The saved post, or `null` when the post was deleted by its author.
  final PostModel? post;

  bool get isAvailable => post != null;
}

/// Reads and writes the private saved posts of a user.
///
/// The saved list lives in `users/{uid}/bookmarks/{postId}`; the posts
/// themselves are read from the canonical `posts` collection. Posts are
/// fetched in batches (one query per 30 ids) instead of one query per
/// bookmark.
class BookmarkRepository {
  final FirebaseFirestore? _firestoreInstance;

  BookmarkRepository([FirebaseFirestore? firestore])
    : _firestoreInstance = firestore;

  /// Resolved on first use so the repository can be created before Firebase is
  /// ready.
  FirebaseFirestore get _firestore =>
      _firestoreInstance ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _bookmarks(String uid) {
    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection(AppConstants.bookmarksCollection);
  }

  /// Streams the saved posts of [uid] newest-first.
  ///
  /// The ordering is applied on the client so mixed timestamp formats (ISO
  /// strings written by older builds and server timestamps written now) never
  /// break the query.
  Stream<List<PostModel>> streamBookmarks(
    String uid, {
    String collectionName = 'All',
  }) {
    return streamBookmarkEntries(uid).map((entries) {
      final posts = entries
          .where((entry) => entry.post != null)
          .map((entry) => entry.post!)
          .toList();
      if (collectionName == 'All' || collectionName.isEmpty) return posts;
      return posts
          .where((post) => _matchesCollection(post, collectionName))
          .toList();
    });
  }

  /// Streams the saved posts including their saved-at timestamp.
  Stream<List<BookmarkEntry>> streamBookmarkEntries(String uid) {
    return _bookmarks(uid).limit(500).snapshots().asyncMap((snapshot) async {
      final entries = snapshot.docs.map((doc) {
        final data = doc.data();
        return BookmarkEntry(
          postId: (data['postId'] ?? doc.id).toString(),
          savedAt: _parseDate(data['savedAt']),
        );
      }).toList()..sort((a, b) => b.savedAt.compareTo(a.savedAt));

      final posts = await _fetchPosts(
        entries.map((entry) => entry.postId).toList(),
      );
      return entries
          .map(
            (entry) => BookmarkEntry(
              postId: entry.postId,
              savedAt: entry.savedAt,
              post: posts[entry.postId],
            ),
          )
          .toList();
    });
  }

  /// Live per-post bookmark state for action-bar highlight.
  Stream<bool> streamIsBookmarked(String uid, String postId) {
    return _bookmarks(
      uid,
    ).doc(postId).snapshots().map((snapshot) => snapshot.exists);
  }

  /// Save a post into the user's bookmarks and keep the post's public
  /// `saveCount` in sync (the same counter the feed and post detail update), so
  /// saving from any screen produces one consistent number.
  Future<void> savePost(String uid, String postId) async {
    final postRef = _firestore
        .collection(AppConstants.postsCollection)
        .doc(postId);
    final bookmarkRef = _bookmarks(uid).doc(postId);
    await _firestore.runTransaction((transaction) async {
      final bookmarkSnapshot = await transaction.get(bookmarkRef);
      if (bookmarkSnapshot.exists) return; // already saved: no double count
      final postSnapshot = await transaction.get(postRef);
      transaction.set(bookmarkRef, {
        'postId': postId,
        'savedAt': FieldValue.serverTimestamp(),
      });
      if (postSnapshot.exists) {
        final current = (postSnapshot.data()?['saveCount'] as num?)?.toInt() ?? 0;
        transaction.update(postRef, {
          'saveCount': current + 1,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  /// Remove a saved post from the user's bookmarks and decrement the post's
  /// `saveCount`.
  Future<void> unsavePost(String uid, String postId) async {
    final postRef = _firestore
        .collection(AppConstants.postsCollection)
        .doc(postId);
    final bookmarkRef = _bookmarks(uid).doc(postId);
    await _firestore.runTransaction((transaction) async {
      final bookmarkSnapshot = await transaction.get(bookmarkRef);
      if (!bookmarkSnapshot.exists) return; // already unsaved: no double decrement
      final postSnapshot = await transaction.get(postRef);
      transaction.delete(bookmarkRef);
      if (postSnapshot.exists) {
        final current = (postSnapshot.data()?['saveCount'] as num?)?.toInt() ?? 0;
        transaction.update(postRef, {
          'saveCount': current > 0 ? current - 1 : 0,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  /// Removes several saved posts at once, decrementing each post's `saveCount`.
  Future<void> unsavePosts(String uid, List<String> postIds) async {
    if (postIds.isEmpty) return;
    final bookmarkRefs = postIds.map((id) => _bookmarks(uid).doc(id)).toList();
    final postRefs = postIds
        .map((id) => _firestore.collection(AppConstants.postsCollection).doc(id))
        .toList();
    final bookmarkSnapshots = await Future.wait(bookmarkRefs.map((r) => r.get()));
    final postSnapshots = await Future.wait(postRefs.map((r) => r.get()));
    final batch = _firestore.batch();
    for (var i = 0; i < postIds.length; i++) {
      if (!bookmarkSnapshots[i].exists) continue;
      batch.delete(bookmarkRefs[i]);
      if (postSnapshots[i].exists) {
        final current =
            (postSnapshots[i].data()?['saveCount'] as num?)?.toInt() ?? 0;
        batch.update(postRefs[i], {
          'saveCount': current > 0 ? current - 1 : 0,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    }
    await batch.commit();
  }

  /// Returns the ids of the saved posts (used for export/cleanup flows).
  Future<List<String>> listSavedPostIds(String uid) async {
    final snapshot = await _bookmarks(uid).limit(500).get();
    return snapshot.docs
        .map((doc) => (doc.data()['postId'] ?? doc.id).toString())
        .toList();
  }

  /// Fetches the posts for the given ids in batches.
  Future<Map<String, PostModel>> _fetchPosts(List<String> postIds) async {
    final unique = postIds.toSet().toList();
    final result = <String, PostModel>{};
    if (unique.isEmpty) return result;

    // Read each bookmarked post by id: the rules decide per document whether
    // its audience still allows this reader, and a query by document id cannot
    // carry that check.
    for (final id in unique) {
      final doc = await _firestore
          .collection(AppConstants.postsCollection)
          .doc(id)
          .get();
      if (!doc.exists) continue;
      final data = doc.data() ?? const <String, dynamic>{};
      result[doc.id] = PostModel.fromMap(data, doc.id);
    }
    return result;
  }

  static DateTime _parseDate(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    return parsed ?? DateTime.fromMillisecondsSinceEpoch(0);
  }

  static bool _matchesCollection(PostModel post, String collectionName) {
    switch (collectionName.toLowerCase()) {
      case 'posts':
        return post.videoUrl == null && post.mediaUrls.isEmpty;
      case 'reels':
      case 'videos':
        return post.videoUrl != null;
      case 'media':
        return post.mediaUrls.isNotEmpty || post.videoUrl != null;
      case 'articles':
        return post.content.length > 180;
      default:
        return true;
    }
  }
}
