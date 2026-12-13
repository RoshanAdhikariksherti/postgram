import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/settings/models/feed_preferences_model.dart';

/// ============================================================================
/// FEED PREFERENCES REPOSITORY
/// ============================================================================
///
/// Repository for managing feed preferences in Firestore.
/// Handles all CRUD operations for user feed preferences.
///
/// ============================================================================

/// Provider for the repository
final feedPreferencesRepositoryProvider =
    Provider<FeedPreferencesRepository>((ref) {
  final firestore = ref.watch(firestoreProvider);
  return FeedPreferencesRepository(firestore: firestore);
});

/// Firestore provider
final firestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instance;
});

/// Firebase Auth provider
final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

/// Repository class
class FeedPreferencesRepository {
  final FirebaseFirestore _firestore;

  const FeedPreferencesRepository({required FirebaseFirestore firestore})
      : _firestore = firestore;

  /// Collection name in Firestore
  static const String _collectionName = 'feed_preferences';

  /// Get the current user's feed preferences
  Future<FeedPreferences> getFeedPreferences() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return defaultFeedPreferences;
    }

    try {
      final doc =
          await _firestore.collection(_collectionName).doc(user.uid).get();

      if (doc.exists) {
        final data = doc.data()!;
        return FeedPreferences.fromJson(data);
      } else {
        // Create default preferences if they don't exist
        final newPreferences = defaultFeedPreferences;
        await saveFeedPreferences(newPreferences);
        return newPreferences;
      }
    } catch (e) {
      // Return defaults on error
      return defaultFeedPreferences;
    }
  }

  /// Save feed preferences
  Future<void> saveFeedPreferences(FeedPreferences preferences) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('User not authenticated');
    }

    try {
      await _firestore
          .collection(_collectionName)
          .doc(user.uid)
          .set(preferences.toJson());
    } catch (e) {
      throw Exception('Failed to save feed preferences: $e');
    }
  }

  /// Update a specific preference
  Future<void> updatePreference(Map<String, dynamic> updates) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('User not authenticated');
    }

    try {
      await _firestore
          .collection(_collectionName)
          .doc(user.uid)
          .update(updates);
    } catch (e) {
      throw Exception('Failed to update feed preference: $e');
    }
  }

  /// Reset preferences to default
  Future<void> resetToDefault() async {
    await saveFeedPreferences(defaultFeedPreferences);
  }

  /// Add a muted keyword
  Future<void> addMutedKeyword(String keyword) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('User not authenticated');
    }

    try {
      await _firestore.collection(_collectionName).doc(user.uid).update({
        'mutedKeywords': FieldValue.arrayUnion([keyword])
      });
    } catch (e) {
      throw Exception('Failed to add muted keyword: $e');
    }
  }

  /// Remove a muted keyword
  Future<void> removeMutedKeyword(String keyword) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('User not authenticated');
    }

    try {
      await _firestore.collection(_collectionName).doc(user.uid).update({
        'mutedKeywords': FieldValue.arrayRemove([keyword])
      });
    } catch (e) {
      throw Exception('Failed to remove muted keyword: $e');
    }
  }

  /// Toggle a topic selection
  Future<void> toggleTopic(TopicCategory topic, bool selected) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('User not authenticated');
    }

    try {
      if (selected) {
        await _firestore.collection(_collectionName).doc(user.uid).update({
          'selectedTopics': FieldValue.arrayUnion([topic.name])
        });
      } else {
        await _firestore.collection(_collectionName).doc(user.uid).update({
          'selectedTopics': FieldValue.arrayRemove([topic.name])
        });
      }
    } catch (e) {
      throw Exception('Failed to toggle topic: $e');
    }
  }
}
