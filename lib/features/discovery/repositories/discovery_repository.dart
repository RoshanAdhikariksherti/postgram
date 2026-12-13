import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/features/discovery/models/user_suggestion_model.dart';

/// Discovery Repository - Handles user suggestions and discovery features
class DiscoveryRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _currentUserId => _auth.currentUser?.uid ?? '';

  /// Get suggested users for the current user
  Future<List<UserSuggestionModel>> getSuggestedUsers({int limit = 10}) async {
    try {
      final ranked = await _firestore
          .collection('users')
          .orderBy('followersCount', descending: true)
          .limit(limit + 1)
          .get();
      var users = _mapUsers(ranked.docs);
      if (users.isEmpty) {
        final fallback =
            await _firestore.collection('users').limit(limit + 1).get();
        users = _mapUsers(fallback.docs);
      }
      return users
          .where((user) => user.id != _currentUserId)
          .take(limit)
          .toList();
    } catch (_) {
      return [];
    }
  }

  List<UserSuggestionModel> _mapUsers(List<QueryDocumentSnapshot> docs) {
    return docs
        .map((doc) => UserSuggestionModel.fromMap({
              ...doc.data() as Map<String, dynamic>,
              'id': doc.id,
            }))
        .where((user) => user.username.isNotEmpty)
        .toList();
  }

  /// Search for users by name or username
  Future<List<UserSuggestionModel>> searchUsers(String query) async {
    try {
      final searchQuery = query.toLowerCase();
      final snapshot = await _firestore.collection('users').get();

      return snapshot.docs
          .where((doc) {
            final data = doc.data();
            final name = data['name']?.toString().toLowerCase() ?? '';
            final username = data['username']?.toString().toLowerCase() ?? '';
            return name.contains(searchQuery) || username.contains(searchQuery);
          })
          .map((doc) => UserSuggestionModel.fromMap({
                ...doc.data(),
                'id': doc.id,
              }))
          .take(20)
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Follow a user
  Future<void> followUser(String userId) async {
    try {
      final batch = _firestore.batch();
      final followingRef = _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection('following')
          .doc(userId);
      final followersRef = _firestore
          .collection('users')
          .doc(userId)
          .collection('followers')
          .doc(_currentUserId);
      batch.set(followingRef, {'followedAt': FieldValue.serverTimestamp()});
      batch.set(followersRef, {'followedAt': FieldValue.serverTimestamp()});
      batch.update(
        _firestore.collection('users').doc(_currentUserId),
        {'followingCount': FieldValue.increment(1)},
      );
      batch.set(
        _firestore.collection('users').doc(userId),
        {'followersCount': FieldValue.increment(1)},
        SetOptions(merge: true),
      );
      await batch.commit();
    } catch (e) {
      rethrow;
    }
  }

  /// Unfollow a user
  Future<void> unfollowUser(String userId) async {
    try {
      final batch = _firestore.batch();
      final followingRef = _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection('following')
          .doc(userId);
      final followersRef = _firestore
          .collection('users')
          .doc(userId)
          .collection('followers')
          .doc(_currentUserId);
      batch.delete(followingRef);
      batch.delete(followersRef);
      batch.update(
        _firestore.collection('users').doc(_currentUserId),
        {'followingCount': FieldValue.increment(-1)},
      );
      batch.set(
        _firestore.collection('users').doc(userId),
        {'followersCount': FieldValue.increment(-1)},
        SetOptions(merge: true),
      );
      await batch.commit();
    } catch (e) {
      rethrow;
    }
  }

  /// Get connection count (users who follow both current user and target user)
  Future<int> getConnectionCount(String userId) async {
    try {
      final currentUserFollowing = await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection('following')
          .get();

      final targetUserFollowing = await _firestore
          .collection('users')
          .doc(userId)
          .collection('following')
          .get();

      final currentUserFollowingIds =
          currentUserFollowing.docs.map((doc) => doc.id).toSet();
      final targetUserFollowingIds =
          targetUserFollowing.docs.map((doc) => doc.id).toSet();

      return currentUserFollowingIds
          .intersection(targetUserFollowingIds)
          .length;
    } catch (e) {
      return 0;
    }
  }

  /// Fallback sample suggestions
}
