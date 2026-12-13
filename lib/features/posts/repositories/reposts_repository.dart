import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/posts/repositories/post_repository.dart';
import 'package:postgram/shared/models/post_model.dart';

final repostsRepositoryProvider = Provider<RepostsRepository>((ref) {
  FirebaseFirestore? firestore;
  try {
    firestore = FirebaseFirestore.instance;
  } catch (_) {}
  return RepostsRepository(firestore, ref);
});

/// Model for repost information
class RepostInfo {
  final String userId;
  final String username;
  final String displayName;
  final String? photoUrl;
  final bool isVerified;
  final DateTime repostedAt;
  final bool isFollowing;

  RepostInfo({
    required this.userId,
    required this.username,
    required this.displayName,
    this.photoUrl,
    this.isVerified = false,
    required this.repostedAt,
    this.isFollowing = false,
  });

  String get displayNameOrUsername =>
      displayName.trim().isNotEmpty ? displayName.trim() : username;

  factory RepostInfo.fromMap(Map<String, dynamic> map, String userId) {
    return RepostInfo(
      userId: userId,
      username: map['username'] ?? '',
      displayName: map['displayName'] ?? '',
      photoUrl: map['photoUrl'],
      isVerified: map['isVerified'] ?? false,
      repostedAt: _parseDate(map['repostedAt']),
      isFollowing: map['isFollowing'] ?? false,
    );
  }

  static DateTime _parseDate(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    return DateTime.now();
  }
}

/// Repository for managing reposts
class RepostsRepository {
  final FirebaseFirestore? _firestore;
  final Ref _ref;

  RepostsRepository(this._firestore, this._ref);

  /// Get the original post that was reposted
  Future<PostModel?> getOriginalPost(String postId) async {
    if (_firestore == null) return null;
    try {
      final doc = await _firestore
          .collection(AppConstants.postsCollection)
          .doc(postId)
          .get();

      if (doc.exists && doc.data() != null) {
        return PostModel.fromMap(doc.data()!, doc.id);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Get all users who reposted a specific post
  Stream<List<RepostInfo>> getRepostsForPost(String postId) {
    if (_firestore == null) return Stream.value([]);
    return _firestore
        .collection(AppConstants.postsCollection)
        .doc(postId)
        .collection('reposts')
        .orderBy('repostedAt', descending: true)
        .snapshots()
        .asyncMap((snapshot) async {
          final reposts = <RepostInfo>[];

          for (final doc in snapshot.docs) {
            final userId = doc.id;
            final repostData = doc.data();

            // Get user info
            final userDoc = await _firestore
                .collection(AppConstants.usersCollection)
                .doc(userId)
                .get();

            if (userDoc.exists && userDoc.data() != null) {
              final userData = userDoc.data()!;
              final currentUser = _ref.read(authRepositoryProvider).currentUser;

              // Check if current user is following this user
              final followers = userData['followers'] as List?;
              final isFollowing =
                  currentUser != null &&
                  followers != null &&
                  followers.contains(currentUser.uid);

              reposts.add(
                RepostInfo(
                  userId: userId,
                  username: userData['username'] ?? '',
                  displayName: userData['displayName'] ?? '',
                  photoUrl: userData['photoUrl'],
                  isVerified: userData['isVerified'] ?? false,
                  repostedAt: RepostInfo._parseDate(repostData['repostedAt']),
                  isFollowing: isFollowing,
                ),
              );
            }
          }

          return reposts;
        });
  }

  /// Get the count of reposts for a post
  Stream<int> getRepostCount(String postId) {
    final fs = _firestore;
    if (fs == null) return Stream.value(0);
    return fs
        .collection(AppConstants.postsCollection)
        .doc(postId)
        .collection('reposts')
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  /// Get quote posts (reposts with comments) for a post
  Stream<List<PostModel>> getQuotePostsForPost(String postId) {
    final fs = _firestore;
    if (fs == null) return Stream.value([]);
    return fs
        .collection(AppConstants.postsCollection)
        .where('originalPostId', isEqualTo: postId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => PostModel.fromMap(doc.data(), doc.id))
              .toList();
        });
  }

  /// Repost a post.
  ///
  /// The repost state (counter, reposted accounts) is owned by
  /// [PostRepository], so both entry points stay in sync.
  Future<bool> repostPost(String postId, {String? quoteText}) async {
    final currentUser = _ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return false;

    try {
      await _ref
          .read(postRepositoryProvider)
          .toggleRepost(
            postId: postId,
            userId: currentUser.uid,
            actorUsername: currentUser.email?.split('@').first ?? '',
            actorDisplayName: currentUser.displayName ?? 'Postgram User',
            actorPhotoUrl: currentUser.photoURL,
          );
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Undo a repost
  Future<bool> undoRepost(String postId) async {
    final currentUser = _ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return false;

    try {
      await _ref
          .read(postRepositoryProvider)
          .toggleRepost(
            postId: postId,
            userId: currentUser.uid,
            actorUsername: currentUser.email?.split('@').first ?? '',
            actorDisplayName: currentUser.displayName ?? 'Postgram User',
            actorPhotoUrl: currentUser.photoURL,
          );
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Follow a user
  Future<bool> followUser(String userId) async {
    final fs = _firestore;
    if (fs == null) return false;
    final currentUser = _ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) {
      return false;
    }

    try {
      await fs
          .collection(AppConstants.usersCollection)
          .doc(currentUser.uid)
          .update({
            'following': FieldValue.arrayUnion([userId]),
          });

      await fs.collection(AppConstants.usersCollection).doc(userId).update({
        'followers': FieldValue.arrayUnion([currentUser.uid]),
      });

      return true;
    } catch (e) {
      return false;
    }
  }

  /// Unfollow a user
  Future<bool> unfollowUser(String userId) async {
    final fs = _firestore;
    if (fs == null) return false;
    final currentUser = _ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) {
      return false;
    }

    try {
      await fs
          .collection(AppConstants.usersCollection)
          .doc(currentUser.uid)
          .update({
            'following': FieldValue.arrayRemove([userId]),
          });

      await fs.collection(AppConstants.usersCollection).doc(userId).update({
        'followers': FieldValue.arrayRemove([currentUser.uid]),
      });

      return true;
    } catch (e) {
      return false;
    }
  }
}
