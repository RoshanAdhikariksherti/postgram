import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/core/services/storage/cloudinary_admin_client.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:postgram/features/story_highlights/models/story_highlight_model.dart';

/// Story Highlight Repository - Handles all data operations for story highlights
class StoryHighlightRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  StoryHighlightRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  // Collection names
  static const String _highlightsCollection = 'story_highlights';
  static const String _categoriesCollection = 'story_highlight_categories';

  String? _uploadedCoverUrl;

  // Get current user ID
  String get _currentUserId => _auth.currentUser?.uid ?? '';

  // ===========================================================================
  // HIGHLIGHT OPERATIONS
  // ===========================================================================

  /// Create a story highlight
  Future<StoryHighlightModel> createHighlight({
    required String storyId,
    List<String>? storyIds,
    String? coverImageUrl,
    String? category,
    StoryHighlightCategory categoryType = StoryHighlightCategory.custom,
    String? title,
    String? description,
    File? coverImage,
    StoryHighlightPrivacy privacy = StoryHighlightPrivacy.public,
    int position = 0,
  }) async {
    try {
      // Upload cover image if provided
      if (coverImage != null) {
        _uploadedCoverUrl = await _uploadImage(coverImage);
      }

      final highlight = StoryHighlightModel(
        id: _firestore.collection(_highlightsCollection).doc().id,
        userId: _currentUserId,
        storyId: storyId,
        category: category ?? 'Uncategorized',
        categoryType: categoryType,
        title: title,
        description: description,
        coverImageUrl: coverImageUrl ?? _uploadedCoverUrl,
        storyIds: storyIds,
        privacy: privacy,
        createdAt: DateTime.now(),
        position: position,
      );

      await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection(_highlightsCollection)
          .doc(highlight.id)
          .set(highlight.toFirestore());

      return highlight;
    } catch (e) {
      throw Exception('Failed to create highlight: $e');
    }
  }

  /// Upload the image directly to Cloudinary via MediaStorageService.
  Future<String> _uploadImage(File imageFile) async {
    try {
      final result = await MediaStorageService().uploadImageFile(
        imageFile,
        folder: 'story_highlights/$_currentUserId',
        fileName:
            '${DateTime.now().millisecondsSinceEpoch}_${imageFile.path.split('/').last}',
        maxBytes: MediaSizeLimits.postMaxImageBytes,
      );
      return result.url;
    } catch (e) {
      throw Exception('Failed to upload image: $e');
    }
  }

  /// Upload a cover image and return its download URL.
  Future<String> uploadCoverImage(File imageFile) => _uploadImage(imageFile);

  /// Get story highlight by ID
  Future<StoryHighlightModel?> getHighlight(String highlightId) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection(_highlightsCollection)
          .doc(highlightId)
          .get();

      if (doc.exists) {
        return StoryHighlightModel.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Get all story highlights for current user
  Future<List<StoryHighlightModel>> getHighlights() async {
    try {
      final query = await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection(_highlightsCollection)
          .orderBy('position')
          .orderBy('createdAt', descending: true)
          .get();

      return query.docs
          .map((doc) => StoryHighlightModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Failed to get highlights: $e');
    }
  }

  /// Get story highlights for a user (with privacy check)
  Future<List<StoryHighlightModel>> getHighlightsForUser(String userId) async {
    try {
      final query = await _firestore
          .collection('users')
          .doc(userId)
          .collection(_highlightsCollection)
          .where(
            'privacy',
            whereIn: [
              StoryHighlightPrivacy.public.name,
              StoryHighlightPrivacy.followers.name,
            ],
          )
          .orderBy('position')
          .orderBy('createdAt', descending: true)
          .get();

      return query.docs
          .map((doc) => StoryHighlightModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Failed to get highlights for user: $e');
    }
  }

  /// Update a story highlight
  Future<void> updateHighlight(StoryHighlightModel highlight) async {
    try {
      await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection(_highlightsCollection)
          .doc(highlight.id)
          .update(highlight.toFirestore());
    } catch (e) {
      throw Exception('Failed to update highlight: $e');
    }
  }

  /// Delete a story highlight
  Future<void> deleteHighlight(String highlightId) async {
    try {
      final highlight = await getHighlight(highlightId);
      if (highlight != null) {
        // Delete cover image if it exists
        if (highlight.coverImageUrl != null &&
            highlight.coverImageUrl!.isNotEmpty) {
          await _deleteImage(highlight.coverImageUrl!);
        }

        await _firestore
            .collection('users')
            .doc(_currentUserId)
            .collection(_highlightsCollection)
            .doc(highlightId)
            .delete();
      }
    } catch (e) {
      throw Exception('Failed to delete highlight: $e');
    }
  }

  /// Delete an image from Cloudinary when its credentials are configured.
  Future<void> _deleteImage(String imageUrl) async {
    try {
      final admin = await cloudinaryAdminClient();
      await admin.deleteByUrl(imageUrl);
    } catch (_) {
      // Silently fail
    }
  }

  /// Reorder highlights
  Future<void> reorderHighlights(List<String> highlightIds) async {
    try {
      final batch = _firestore.batch();

      for (int i = 0; i < highlightIds.length; i++) {
        final docRef = _firestore
            .collection('users')
            .doc(_currentUserId)
            .collection(_highlightsCollection)
            .doc(highlightIds[i]);

        batch.update(docRef, {'position': i});
      }

      await batch.commit();
    } catch (e) {
      throw Exception('Failed to reorder highlights: $e');
    }
  }

  /// Increment view count
  Future<void> incrementViewCount(String highlightId) async {
    try {
      final docRef = _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection(_highlightsCollection)
          .doc(highlightId);

      await docRef.update({'viewCount': FieldValue.increment(1)});
    } catch (e) {
      // Silently fail
    }
  }

  /// Record one unique, authenticated view without exposing other viewers' IDs.
  /// The marker and aggregate are committed atomically; the rules only permit
  /// this counter change when the matching viewer marker is created.
  Future<bool> recordView({
    required String userId,
    required String highlightId,
  }) async {
    final viewerUid = _auth.currentUser?.uid;
    if (viewerUid == null || viewerUid == userId) return false;

    final highlightRef = _firestore
        .collection('users')
        .doc(userId)
        .collection(_highlightsCollection)
        .doc(highlightId);
    final viewRef = highlightRef.collection('views').doc(viewerUid);

    return _firestore.runTransaction((transaction) async {
      final highlight = await transaction.get(highlightRef);
      if (!highlight.exists) return false;
      final existingView = await transaction.get(viewRef);
      if (existingView.exists) return false;

      transaction.set(viewRef, {
        'viewerUid': viewerUid,
        'viewedAt': FieldValue.serverTimestamp(),
      });
      transaction.update(highlightRef, {'viewCount': FieldValue.increment(1)});
      return true;
    });
  }

  /// Pin/Unpin a highlight
  Future<void> togglePin(String highlightId, bool isPinned) async {
    try {
      await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection(_highlightsCollection)
          .doc(highlightId)
          .update({'isPinned': isPinned});
    } catch (e) {
      throw Exception('Failed to toggle pin: $e');
    }
  }

  // ===========================================================================
  // CATEGORY OPERATIONS
  // ===========================================================================

  /// Create a custom category
  Future<StoryHighlightCategoryModel> createCategory({
    required String name,
    int color = 0xFFFFFFFF,
    String? icon,
    int position = 0,
  }) async {
    try {
      final category = StoryHighlightCategoryModel(
        id: _firestore.collection(_categoriesCollection).doc().id,
        userId: _currentUserId,
        name: name,
        type: StoryHighlightCategory.custom,
        color: color,
        icon: icon,
        createdAt: DateTime.now(),
        position: position,
      );

      await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection(_categoriesCollection)
          .doc(category.id)
          .set(category.toFirestore());

      return category;
    } catch (e) {
      throw Exception('Failed to create category: $e');
    }
  }

  /// Get all categories for current user
  Future<List<StoryHighlightCategoryModel>> getCategories() async {
    try {
      // Get default categories
      final defaultCategories = getDefaultCategories();

      // Get custom categories
      final query = await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection(_categoriesCollection)
          .orderBy('position')
          .get();

      final customCategories = query.docs
          .map((doc) => StoryHighlightCategoryModel.fromFirestore(doc))
          .toList();

      return [...defaultCategories, ...customCategories];
    } catch (e) {
      return getDefaultCategories();
    }
  }

  /// Get default categories
  List<StoryHighlightCategoryModel> getDefaultCategories() {
    return [
      StoryHighlightCategoryModel(
        id: 'default_profile',
        userId: '',
        name: 'Profile',
        type: StoryHighlightCategory.profile,
        color: 0xFF00BCD4,
        createdAt: DateTime.now(),
        isDefault: true,
      ),
      StoryHighlightCategoryModel(
        id: 'default_travel',
        userId: '',
        name: 'Travel',
        type: StoryHighlightCategory.travel,
        color: 0xFF4CAF50,
        createdAt: DateTime.now(),
        isDefault: true,
      ),
      StoryHighlightCategoryModel(
        id: 'default_food',
        userId: '',
        name: 'Food',
        type: StoryHighlightCategory.food,
        color: 0xFFFF5722,
        createdAt: DateTime.now(),
        isDefault: true,
      ),
      StoryHighlightCategoryModel(
        id: 'default_fashion',
        userId: '',
        name: 'Fashion',
        type: StoryHighlightCategory.fashion,
        color: 0xFF9C27B0,
        createdAt: DateTime.now(),
        isDefault: true,
      ),
    ];
  }

  /// Get category by ID
  Future<StoryHighlightCategoryModel?> getCategory(String categoryId) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection(_categoriesCollection)
          .doc(categoryId)
          .get();

      if (doc.exists) {
        return StoryHighlightCategoryModel.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Update a category
  Future<void> updateCategory(StoryHighlightCategoryModel category) async {
    try {
      await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection(_categoriesCollection)
          .doc(category.id)
          .update(category.toFirestore());
    } catch (e) {
      throw Exception('Failed to update category: $e');
    }
  }

  /// Delete a category
  Future<void> deleteCategory(String categoryId) async {
    try {
      // First, remove category from all highlights
      final highlights = await getHighlights();
      for (final highlight in highlights) {
        if (highlight.category == categoryId) {
          await updateHighlight(highlight.copyWith(category: 'Uncategorized'));
        }
      }

      await _firestore
          .collection('users')
          .doc(_currentUserId)
          .collection(_categoriesCollection)
          .doc(categoryId)
          .delete();
    } catch (e) {
      throw Exception('Failed to delete category: $e');
    }
  }

  /// Reorder categories
  Future<void> reorderCategories(List<String> categoryIds) async {
    try {
      final batch = _firestore.batch();

      for (int i = 0; i < categoryIds.length; i++) {
        final docRef = _firestore
            .collection('users')
            .doc(_currentUserId)
            .collection(_categoriesCollection)
            .doc(categoryIds[i]);

        batch.update(docRef, {'position': i});
      }

      await batch.commit();
    } catch (e) {
      throw Exception('Failed to reorder categories: $e');
    }
  }

  // ===========================================================================
  // STATISTICS
  // ===========================================================================

  /// Get highlight statistics
  Future<StoryHighlightStatistics> getStatistics() async {
    try {
      final highlights = await getHighlights();
      final categories = await getCategories();
      return StoryHighlightStatistics.fromHighlights(highlights, categories);
    } catch (e) {
      throw Exception('Failed to get statistics: $e');
    }
  }

  // ===========================================================================
  // SEARCH
  // ===========================================================================

  /// Search highlights
  Future<List<StoryHighlightModel>> searchHighlights(String query) async {
    try {
      final allHighlights = await getHighlights();
      final normalizedQuery = query.toLowerCase();
      return allHighlights.where((highlight) {
        return (highlight.title?.toLowerCase().contains(normalizedQuery) ??
                false) ||
            highlight.category.toLowerCase().contains(normalizedQuery) ||
            (highlight.description?.toLowerCase().contains(normalizedQuery) ??
                false);
      }).toList();
    } catch (e) {
      return [];
    }
  }
}

/// A story owned by the signed-in user, used when building a highlight.
class HighlightStoryCandidate {
  const HighlightStoryCandidate({
    required this.id,
    required this.mediaUrl,
    required this.createdAt,
  });

  final String id;
  final String mediaUrl;
  final DateTime createdAt;
}

/// Every story the signed-in user has posted (newest first).
extension StoryHighlightUserStories on StoryHighlightRepository {
  Future<List<HighlightStoryCandidate>> getUserStories({int limit = 40}) async {
    if (_currentUserId.isEmpty) return [];
    final snapshot = await _firestore
        .collection('stories')
        .where('authorUid', isEqualTo: _currentUserId)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      final createdAt = data['createdAt'];
      return HighlightStoryCandidate(
        id: doc.id,
        mediaUrl: (data['mediaUrl'] as String?) ?? '',
        createdAt: createdAt is Timestamp ? createdAt.toDate() : DateTime.now(),
      );
    }).toList();
  }
}

/// Repository provider for highlight operations.
final storyHighlightRepositoryProvider = Provider<StoryHighlightRepository>(
  (ref) => StoryHighlightRepository(),
);
