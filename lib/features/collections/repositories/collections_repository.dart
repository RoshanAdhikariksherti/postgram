import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/services/storage/cloudinary_admin_client.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';

/// A saved-post collection owned by the current user.
class CollectionModel {
  const CollectionModel({
    required this.id,
    required this.name,
    this.description,
    this.isPrivate = true,
    this.postIds = const [],
    this.ownerId,
    this.sharedWith = const [],
    this.coverUrl,
    this.createdAt,
  });

  final String id;
  final String name;
  final String? description;
  final bool isPrivate;
  final List<String> postIds;
  final String? ownerId;
  final List<String> sharedWith;
  final String? coverUrl;
  final DateTime? createdAt;

  int get postCount => postIds.length;

  factory CollectionModel.fromMap(
    String id,
    Map<String, dynamic> map, {
    String? ownerId,
  }) {
    return CollectionModel(
      id: id,
      name: (map['name'] as String?) ?? 'Untitled',
      description: map['description'] as String?,
      isPrivate: (map['isPrivate'] as bool?) ?? true,
      postIds: List<String>.from((map['postIds'] as List?) ?? []),
      ownerId: ownerId ?? map['ownerId'] as String?,
      sharedWith: List<String>.from((map['sharedWith'] as List?) ?? []),
      coverUrl: map['coverUrl'] as String?,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        if (description != null) 'description': description,
        'isPrivate': isPrivate,
        'postIds': postIds,
        if (ownerId != null) 'ownerId': ownerId,
        'sharedWith': sharedWith,
        if (coverUrl != null) 'coverUrl': coverUrl,
      };
}

/// Real Firestore-backed CRUD for saved-post collections.
class CollectionsRepository {
  CollectionsRepository(this._firestore, this._auth);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  String get _uid {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('No signed-in user for collections');
    }
    return uid;
  }

  CollectionReference<Map<String, dynamic>> get _col =>
      _firestore.collection('users').doc(_uid).collection('collections');

  /// Live stream of the current user's collections.
  Stream<List<CollectionModel>> streamCollections() {
    try {
      return _col.orderBy('createdAt', descending: true).snapshots().map(
            (snap) => snap.docs
                .map((d) => CollectionModel.fromMap(
                      d.id,
                      d.data(),
                      ownerId: _uid,
                    ))
                .toList(),
          );
    } catch (_) {
      return Stream.value([]);
    }
  }

  Stream<CollectionModel?> streamCollection(String id) {
    return streamCollectionForOwner(ownerId: _uid, id: id);
  }

  Stream<CollectionModel?> streamCollectionForOwner({
    required String ownerId,
    required String id,
  }) {
    if (ownerId.isEmpty || id.isEmpty) return Stream.value(null);
    final collection = _firestore
        .collection('users')
        .doc(ownerId)
        .collection('collections')
        .doc(id);
    return collection.snapshots().map((snapshot) => snapshot.exists
        ? CollectionModel.fromMap(snapshot.id, snapshot.data()!,
            ownerId: ownerId)
        : null);
  }

  Stream<List<CollectionModel>> streamSharedCollections() {
    try {
      return _firestore
          .collectionGroup('collections')
          .where('sharedWith', arrayContains: _uid)
          .snapshots()
          .map((snapshot) => snapshot.docs.map((document) {
                final ownerId = document.reference.parent.parent?.id ?? '';
                return CollectionModel.fromMap(
                  document.id,
                  document.data(),
                  ownerId: ownerId,
                );
              }).toList());
    } catch (_) {
      return Stream.value([]);
    }
  }

  /// Publicly discoverable collections (isPrivate == false) owned by anyone.
  Stream<List<CollectionModel>> streamPublicCollections({int limit = 60}) {
    try {
      return _firestore
          .collectionGroup('collections')
          .where('isPrivate', isEqualTo: false)
          .limit(limit)
          .snapshots()
          .map((snapshot) => snapshot.docs.map((document) {
                final ownerId = document.reference.parent.parent?.id ?? '';
                return CollectionModel.fromMap(
                  document.id,
                  document.data(),
                  ownerId: ownerId,
                );
              }).toList());
    } catch (_) {
      return Stream.value([]);
    }
  }

  /// Create a collection and return its id.
  Future<String> createCollection({
    required String name,
    String? description,
    bool isPrivate = true,
    String? coverUrl,
  }) async {
    final doc = await _col.add({
      'name': name,
      if (description != null) 'description': description,
      'isPrivate': isPrivate,
      'postIds': <String>[],
      'ownerId': _uid,
      'sharedWith': <String>[],
      if (coverUrl != null) 'coverUrl': coverUrl,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  /// Update a collection's metadata.
  Future<void> updateCollection(
    String id, {
    String? name,
    String? description,
    bool? isPrivate,
    String? coverUrl,
  }) async {
    await _col.doc(id).set({
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (isPrivate != null) 'isPrivate': isPrivate,
      if (coverUrl != null) 'coverUrl': coverUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Delete a collection.
  Future<void> deleteCollection(String id) async {
    await _col.doc(id).delete();
  }

  Future<void> shareCollectionWithUser(
      String collectionId, String userId) async {
    if (userId.isEmpty || userId == _uid) return;
    final document = _col.doc(collectionId);
    final snapshot = await document.get();
    if (!snapshot.exists || snapshot.data()?['ownerId'] != _uid) {
      throw StateError('Only the collection owner can share it.');
    }
    final sharedWith =
        List<String>.from(snapshot.data()?['sharedWith'] ?? []);
    if (sharedWith.contains(userId)) return;
    if (sharedWith.length >= 100) {
      throw StateError('A collection can be shared with up to 100 people.');
    }
    await document.update({
      'sharedWith': FieldValue.arrayUnion([userId]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> removeCollectionCollaborator(
    String collectionId,
    String userId,
  ) async {
    await _col.doc(collectionId).update({
      'sharedWith': FieldValue.arrayRemove([userId]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> leaveSharedCollection({
    required String ownerId,
    required String collectionId,
  }) async {
    final userId = _uid;
    if (ownerId == userId) return;
    await _firestore
        .collection('users')
        .doc(ownerId)
        .collection('collections')
        .doc(collectionId)
        .update({
      'sharedWith': FieldValue.arrayRemove([userId]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<String> uploadCover(String collectionId, XFile image) async {
    final uid = _uid;
    final extension = image.name.contains('.')
        ? image.name.split('.').last.toLowerCase()
        : 'jpg';
    final mimeType = image.mimeType ?? 'image/jpeg';
    final result = await MediaStorageService().uploadImageBytes(
      await image.readAsBytes(),
      folder: 'collections/$uid/$collectionId',
      fileName: '${_firestore.collection('_ids').doc().id}.$extension',
      contentType: mimeType,
      maxBytes: MediaSizeLimits.postMaxImageBytes,
    );
    return result.url;
  }

  Future<void> deleteOwnedCover(String? url) async {
    if (url == null || url.isEmpty) return;
    final admin = await cloudinaryAdminClient();
    // Covers are uploaded under collections/{uid}/{id}; only delete our own.
    if (url.contains('collections/$_uid/')) {
      await admin.deleteByUrl(url);
    }
  }

  /// Save a post into a collection (idempotent).
  Future<void> savePost(String collectionId, String postId) async {
    await _col.doc(collectionId).update({
      'postIds': FieldValue.arrayUnion([postId]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Remove a post from a collection.
  Future<void> removePost(String collectionId, String postId) async {
    await _col.doc(collectionId).update({
      'postIds': FieldValue.arrayRemove([postId]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}

final collectionsRepositoryProvider = Provider<CollectionsRepository>((ref) {
  return CollectionsRepository(
    FirebaseFirestore.instance,
    FirebaseAuth.instance,
  );
});

/// Live collections stream for the signed-in user.
final collectionsStreamProvider = StreamProvider<List<CollectionModel>>((ref) {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return Stream.value([]);
  return ref.watch(collectionsRepositoryProvider).streamCollections();
});

final collectionByIdProvider = StreamProvider.autoDispose
    .family<CollectionModel?, ({String ownerId, String id})>((ref, key) {
  if (key.id.isEmpty || key.ownerId.isEmpty) return Stream.value(null);
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return Stream.value(null);
  return ref.watch(collectionsRepositoryProvider).streamCollectionForOwner(
        ownerId: key.ownerId,
        id: key.id,
      );
});

final sharedCollectionsStreamProvider =
    StreamProvider.autoDispose<List<CollectionModel>>((ref) {
  if (FirebaseAuth.instance.currentUser == null) return Stream.value([]);
  return ref.watch(collectionsRepositoryProvider).streamSharedCollections();
});

final publicCollectionsStreamProvider =
    StreamProvider.autoDispose<List<CollectionModel>>((ref) {
  if (FirebaseAuth.instance.currentUser == null) return Stream.value([]);
  return ref.watch(collectionsRepositoryProvider).streamPublicCollections();
});
