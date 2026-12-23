import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:postgram/features/shop/models/shop_models.dart';
import 'package:postgram/features/shop/services/geo_service.dart';

/// Core repository for Shop entity CRUD, unique `@handle` claiming,
/// follow/block/report, lifecycle control, and staff/analytics logging.
class ShopRepository {
  ShopRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestoreInstance = firestore,
        _authInstance = auth;

  final FirebaseFirestore? _firestoreInstance;
  final FirebaseAuth? _authInstance;

  FirebaseFirestore get _db => _firestoreInstance ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _authInstance ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _shops =>
      _db.collection('shops');
  CollectionReference<Map<String, dynamic>> get _handles =>
      _db.collection('shop_handles');
  CollectionReference<Map<String, dynamic>> get _followers =>
      _db.collection('shop_followers');
  CollectionReference<Map<String, dynamic>> get _staff =>
      _db.collection('shop_staff');
  CollectionReference<Map<String, dynamic>> get _blocks =>
      _db.collection('shop_blocks');

  String normalizeHandle(String raw) {
    return raw
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'^@+'), '')
        .replaceAll(RegExp(r'[^a-z0-9._-]'), '');
  }

  Future<bool> isHandleAvailable(String rawHandle) async {
    final handle = normalizeHandle(rawHandle);
    if (handle.length < 3 || handle.length > 30) return false;
    final snap = await _handles.doc(handle).get();
    return !snap.exists;
  }

  Stream<Shop?> streamShop(String shopId) {
    if (shopId.isEmpty) return Stream.value(null);
    return _shops.doc(shopId).snapshots().map(
          (doc) => doc.exists ? Shop.fromFirestore(doc) : null,
        );
  }

  /// Returns all shops owned by the signed-in user (or [uid]).
  Stream<List<Shop>> streamMyShops({String? uid}) {
    final targetUid = uid ?? _auth.currentUser?.uid ?? '';
    if (targetUid.isEmpty) return Stream.value(const <Shop>[]);
    return _shops
        .where('ownerUid', isEqualTo: targetUid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(Shop.fromFirestore).toList());
  }

  /// Streams whether the current user follows [shopId].
  Stream<bool> streamIsFollowing(String shopId) {
    final uid = _auth.currentUser?.uid ?? '';
    if (uid.isEmpty || shopId.isEmpty) return Stream.value(false);
    return _followers
        .doc('${shopId}_$uid')
        .snapshots()
        .map((doc) => doc.exists);
  }

  Future<Shop> createShop({
    required String name,
    required String handle,
    required String type,
    required String category,
    String description = '',
    String address = '',
    double? lat,
    double? lng,
    String openingHours = '',
    String contactPhone = '',
    String contactEmail = '',
    String website = '',
    Map<String, String> socialLinks = const <String, String>{},
    String policies = '',
    Uint8List? logoBytes,
    Uint8List? coverBytes,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in to create a shop.');
    }
    final cleanName = name.trim();
    final cleanHandle = normalizeHandle(handle);
    if (cleanName.length < 2 || cleanName.length > 80) {
      throw ArgumentError('Shop name must be between 2 and 80 characters.');
    }
    if (cleanHandle.length < 3 || cleanHandle.length > 30) {
      throw ArgumentError(
        'Handle must be 3–30 characters (letters, numbers, ".", "_", "-").',
      );
    }
    if (type != 'digital' && type != 'physical') {
      throw ArgumentError('Shop type must be digital or physical.');
    }

    final shopRef = _shops.doc();
    final handleRef = _handles.doc(cleanHandle);

    String? logoUrl;
    String? coverUrl;
    const storage = MediaStorageService();
    if (logoBytes != null && logoBytes.isNotEmpty) {
      final res = await storage.uploadImageBytes(
        logoBytes,
        folder: 'shops/${shopRef.id}',
        fileName: 'logo_${DateTime.now().millisecondsSinceEpoch}.jpg',
        maxBytes: MediaSizeLimits.postMaxImageBytes,
      );
      logoUrl = res.url;
    }
    if (coverBytes != null && coverBytes.isNotEmpty) {
      final res = await storage.uploadImageBytes(
        coverBytes,
        folder: 'shops/${shopRef.id}',
        fileName: 'cover_${DateTime.now().millisecondsSinceEpoch}.jpg',
        maxBytes: MediaSizeLimits.postMaxImageBytes,
      );
      coverUrl = res.url;
    }

    final geohash = (lat != null && lng != null)
        ? GeoService.encode(lat, lng, precision: 7)
        : null;

    final payload = <String, dynamic>{
      'ownerUid': user.uid,
      'name': cleanName,
      'handle': cleanHandle,
      'type': type,
      'category': category,
      'description': description.trim(),
      if (logoUrl != null) 'logoUrl': logoUrl,
      if (coverUrl != null) 'coverUrl': coverUrl,
      'status': 'active',
      'isVerified': false,
      'verificationRequested': false,
      'isBoosted': false,
      'address': address.trim(),
      if (lat != null) 'lat': lat,
      if (lng != null) 'lng': lng,
      if (geohash != null) 'geohash': geohash,
      'openingHours': openingHours.trim(),
      'contactPhone': contactPhone.trim(),
      'contactEmail': contactEmail.trim(),
      'website': website.trim(),
      'socialLinks': socialLinks,
      'policies': policies.trim(),
      'followerCount': 0,
      'productCount': 0,
      'ratingAvg': 0.0,
      'ratingCount': 0,
      'viewCount': 0,
      'clickCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    await _db.runTransaction((tx) async {
      final existingHandle = await tx.get(handleRef);
      if (existingHandle.exists) {
        throw StateError('@$cleanHandle is already taken. Try another handle.');
      }
      tx.set(handleRef, {
        'shopId': shopRef.id,
        'ownerUid': user.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.set(shopRef, payload);
    });

    // The owner staff record is written AFTER the transaction commits: the
    // shop_staff create rule checks isShopOwner(), which reads the shops doc —
    // and rules cannot see documents created inside the same transaction, so
    // writing it there always failed with permission-denied.
    await _staff.doc('${shopRef.id}_${user.uid}').set({
      'shopId': shopRef.id,
      'userId': user.uid,
      'role': 'owner',
      'displayName': user.displayName?.trim().isNotEmpty == true
          ? user.displayName!.trim()
          : (user.email?.split('@').first ?? 'Owner'),
      'addedBy': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await _logActivity(
      shopId: shopRef.id,
      actorUid: user.uid,
      action: 'shop_created',
      summary: 'Created $type shop "$cleanName" (@$cleanHandle)',
    );

    final created = await shopRef.get();
    return Shop.fromFirestore(created);
  }

  Future<void> updateShop({
    required Shop shop,
    String? name,
    String? description,
    String? category,
    String? address,
    double? lat,
    double? lng,
    String? openingHours,
    String? contactPhone,
    String? contactEmail,
    String? website,
    Map<String, String>? socialLinks,
    String? policies,
    bool? isBoosted,
    Uint8List? logoBytes,
    Uint8List? coverBytes,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in to update shop settings.');

    final updates = <String, dynamic>{
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (name != null) updates['name'] = name.trim();
    if (description != null) updates['description'] = description.trim();
    if (category != null) updates['category'] = category;
    if (address != null) updates['address'] = address.trim();
    if (openingHours != null) updates['openingHours'] = openingHours.trim();
    if (contactPhone != null) updates['contactPhone'] = contactPhone.trim();
    if (contactEmail != null) updates['contactEmail'] = contactEmail.trim();
    if (website != null) updates['website'] = website.trim();
    if (socialLinks != null) updates['socialLinks'] = socialLinks;
    if (policies != null) updates['policies'] = policies.trim();
    if (isBoosted != null) updates['isBoosted'] = isBoosted;

    final nextLat = lat ?? shop.lat;
    final nextLng = lng ?? shop.lng;
    if (lat != null) updates['lat'] = lat;
    if (lng != null) updates['lng'] = lng;
    if (nextLat != null && nextLng != null && (lat != null || lng != null)) {
      updates['geohash'] = GeoService.encode(nextLat, nextLng, precision: 7);
    }

    const storage = MediaStorageService();
    if (logoBytes != null && logoBytes.isNotEmpty) {
      final res = await storage.uploadImageBytes(
        logoBytes,
        folder: 'shops/${shop.id}',
        fileName: 'logo_${DateTime.now().millisecondsSinceEpoch}.jpg',
        maxBytes: MediaSizeLimits.postMaxImageBytes,
      );
      updates['logoUrl'] = res.url;
    }
    if (coverBytes != null && coverBytes.isNotEmpty) {
      final res = await storage.uploadImageBytes(
        coverBytes,
        folder: 'shops/${shop.id}',
        fileName: 'cover_${DateTime.now().millisecondsSinceEpoch}.jpg',
        maxBytes: MediaSizeLimits.postMaxImageBytes,
      );
      updates['coverUrl'] = res.url;
    }

    await _shops.doc(shop.id).update(updates);
    await _logActivity(
      shopId: shop.id,
      actorUid: user.uid,
      action: 'shop_updated',
      summary: 'Updated shop profile settings',
    );
  }

  /// Lifecycle status change: `'active'`, `'closed'`, or `'deactivated'`.
  Future<void> setShopStatus(Shop shop, String nextStatus) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in to change shop status.');
    if (shop.ownerUid != user.uid) {
      throw StateError('Only the shop owner can change shop status.');
    }
    if (!['active', 'closed', 'deactivated'].contains(nextStatus)) {
      throw ArgumentError('Invalid shop status: $nextStatus');
    }
    await _shops.doc(shop.id).update({
      'status': nextStatus,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _logActivity(
      shopId: shop.id,
      actorUid: user.uid,
      action: 'status_changed',
      summary: 'Changed shop status to ${nextStatus.toUpperCase()}',
    );
  }

  Future<void> requestVerification(Shop shop) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in to request verification.');
    if (shop.ownerUid != user.uid) {
      throw StateError('Only the shop owner can request verification.');
    }
    await _shops.doc(shop.id).update({
      'verificationRequested': true,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _logActivity(
      shopId: shop.id,
      actorUid: user.uid,
      action: 'verification_requested',
      summary: 'Requested shop verification badge',
    );
  }

  Future<void> deleteShop(Shop shop) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in to delete a shop.');
    if (shop.ownerUid != user.uid) {
      throw StateError('Only the shop owner can delete this shop.');
    }
    await _db.runTransaction((tx) async {
      tx.delete(_shops.doc(shop.id));
      tx.delete(_handles.doc(shop.handle));
    });
  }

  Future<void> toggleFollow(Shop shop, {required bool follow}) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in to follow shops.');
    final followRef = _followers.doc('${shop.id}_${user.uid}');
    final shopRef = _shops.doc(shop.id);
    if (follow) {
      await _db.runTransaction((tx) async {
        final existing = await tx.get(followRef);
        if (existing.exists) return;
        tx.set(followRef, {
          'shopId': shop.id,
          'userId': user.uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
        tx.update(shopRef, {
          'followerCount': FieldValue.increment(1),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
      await _incrementDailyAnalytics(shop.id, newFollowers: 1);
    } else {
      await _db.runTransaction((tx) async {
        final existing = await tx.get(followRef);
        if (!existing.exists) return;
        tx.delete(followRef);
        tx.update(shopRef, {
          'followerCount': FieldValue.increment(-1),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    }
  }

  Future<void> blockShop(String shopId, {required bool block}) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in to block a shop.');
    final ref = _blocks.doc('${user.uid}_$shopId');
    if (block) {
      await ref.set({
        'blockerUid': user.uid,
        'shopId': shopId,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else {
      await ref.delete();
    }
  }

  Future<void> reportTarget({
    required String targetType,
    required String targetId,
    required String reason,
    String details = '',
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in to submit a report.');
    await _db.collection('reports').add({
      'reporterUid': user.uid,
      'targetType': targetType,
      'targetId': targetId,
      'reason': reason.trim(),
      if (details.trim().isNotEmpty) 'details': details.trim(),
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> recordShopView(String shopId) async {
    try {
      await _shops.doc(shopId).update({
        'viewCount': FieldValue.increment(1),
      });
      await _incrementDailyAnalytics(shopId, views: 1);
    } catch (_) {
      // Non-fatal analytics write.
    }
  }

  Future<void> _incrementDailyAnalytics(
    String shopId, {
    int views = 0,
    int clicks = 0,
    int orders = 0,
    double revenueUsd = 0.0,
    int newFollowers = 0,
  }) async {
    final now = DateTime.now();
    final dayId =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    try {
      await _db
          .collection('shop_analytics')
          .doc(shopId)
          .collection('daily')
          .doc(dayId)
          .set({
        'date': dayId,
        if (views != 0) 'views': FieldValue.increment(views),
        if (clicks != 0) 'clicks': FieldValue.increment(clicks),
        if (orders != 0) 'orders': FieldValue.increment(orders),
        if (revenueUsd != 0.0) 'revenueUsd': FieldValue.increment(revenueUsd),
        if (newFollowers != 0)
          'newFollowers': FieldValue.increment(newFollowers),
      }, SetOptions(merge: true));
    } catch (_) {
      // Non-fatal analytics rollup.
    }
  }

  Future<void> _logActivity({
    required String shopId,
    required String actorUid,
    required String action,
    required String summary,
  }) async {
    try {
      await _db.collection('shop_activity_log').add({
        'shopId': shopId,
        'actorUid': actorUid,
        'action': action,
        'summary': summary,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Non-fatal audit log write.
    }
  }
}
