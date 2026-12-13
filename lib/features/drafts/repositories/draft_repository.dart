import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/drafts/models/draft_model.dart';

/// ============================================================================
/// DRAFT REPOSITORY
/// ============================================================================
///
/// Repository for managing post drafts.
/// Handles Firestore operations for drafts.
///
/// ============================================================================

/// Firestore collection name for drafts
const String _draftsCollection = 'drafts';

/// Riverpod provider for draft repository
final draftRepositoryProvider = Provider<DraftRepository>((ref) {
  return DraftRepository(FirebaseFirestore.instance);
});

/// Repository class for draft operations
class DraftRepository {
  final FirebaseFirestore _firestore;

  DraftRepository(this._firestore);

  /// Get the drafts collection for a user
  CollectionReference<DraftModel> _getUserDraftsCollection(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection(_draftsCollection)
        .withConverter<DraftModel>(
          fromFirestore: (snapshot, _) => DraftModel.fromFirestore(snapshot),
          toFirestore: (draft, _) => draft.toFirestore(),
        );
  }

  /// Get all drafts for a user
  Future<List<DraftModel>> getUserDrafts(String uid) async {
    try {
      final snapshot = await _getUserDraftsCollection(uid)
          .orderBy('updatedAt', descending: true)
          .get();
      return snapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      rethrow;
    }
  }

  /// Get a single draft by ID
  Future<DraftModel?> getDraft(String uid, String draftId) async {
    try {
      final doc = await _getUserDraftsCollection(uid).doc(draftId).get();
      return doc.exists ? doc.data() : null;
    } catch (e) {
      rethrow;
    }
  }

  /// Save a new draft
  Future<DraftModel> saveDraft(DraftModel draft) async {
    try {
      final docRef = _getUserDraftsCollection(draft.uid).doc();
      final now = DateTime.now();
      final newDraft = draft.copyWith(
        id: docRef.id,
        createdAt: draft.id.isEmpty ? now : draft.createdAt,
        updatedAt: now,
        status: DraftStatus.saved,
      );

      await docRef.set(newDraft);
      return newDraft;
    } catch (e) {
      rethrow;
    }
  }

  /// Update an existing draft
  Future<DraftModel> updateDraft(DraftModel draft) async {
    try {
      final newDraft = draft.copyWith(
        updatedAt: DateTime.now(),
      );

      await _getUserDraftsCollection(draft.uid)
          .doc(draft.id)
          .update(newDraft.toFirestore());
      return newDraft;
    } catch (e) {
      rethrow;
    }
  }

  /// Delete a draft
  Future<void> deleteDraft(String uid, String draftId) async {
    try {
      await _getUserDraftsCollection(uid).doc(draftId).delete();
    } catch (e) {
      rethrow;
    }
  }

  /// Delete multiple drafts
  Future<void> deleteMultipleDrafts(String uid, List<String> draftIds) async {
    try {
      final batch = _firestore.batch();
      for (final draftId in draftIds) {
        batch.delete(
          _getUserDraftsCollection(uid).doc(draftId),
        );
      }
      await batch.commit();
    } catch (e) {
      rethrow;
    }
  }

  /// Update draft status
  Future<void> updateDraftStatus(
    String uid,
    String draftId,
    DraftStatus status,
  ) async {
    try {
      await _getUserDraftsCollection(uid).doc(draftId).update({
        'status': status.name,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });
    } catch (e) {
      rethrow;
    }
  }

  /// Search drafts by content
  Future<List<DraftModel>> searchDrafts(String uid, String query) async {
    try {
      final snapshot = await _getUserDraftsCollection(uid)
          .orderBy('updatedAt', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => doc.data())
          .where(
            (draft) =>
                draft.content.toLowerCase().contains(query.toLowerCase()) ||
                (draft.location?.toLowerCase().contains(query.toLowerCase()) ??
                    false),
          )
          .toList();
    } catch (e) {
      rethrow;
    }
  }

  /// Sort drafts
  List<DraftModel> sortDrafts(
    List<DraftModel> drafts,
    DraftSortOption sortOption,
  ) {
    switch (sortOption) {
      case DraftSortOption.recent:
        return drafts..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      case DraftSortOption.oldest:
        return drafts..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
      case DraftSortOption.alphabetical:
        return drafts..sort((a, b) => a.content.compareTo(b.content));
      case DraftSortOption.mediaFirst:
        return drafts
          ..sort(
            (a, b) => b.hasMedia == a.hasMedia ? 0 : (b.hasMedia ? 1 : -1),
          );
    }
  }

  /// Get draft count for a user
  Future<int> getDraftCount(String uid) async {
    try {
      final snapshot = await _getUserDraftsCollection(uid).count().get();
      return snapshot.count ?? 0;
    } catch (e) {
      // Fallback for older Firestore versions
      final snapshot = await _getUserDraftsCollection(uid).get();
      return snapshot.docs.length;
    }
  }
}
