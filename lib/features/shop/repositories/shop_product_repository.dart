import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:postgram/features/shop/models/shop_models.dart';

/// Repository for Shop Products, custom Shop Categories, and Shop Posts.
class ShopProductRepository {
  ShopProductRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestoreInstance = firestore,
        _authInstance = auth;

  final FirebaseFirestore? _firestoreInstance;
  final FirebaseAuth? _authInstance;

  FirebaseFirestore get _db => _firestoreInstance ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _authInstance ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _products =>
      _db.collection('shop_products');
  CollectionReference<Map<String, dynamic>> get _categories =>
      _db.collection('shop_categories');
  CollectionReference<Map<String, dynamic>> get _posts =>
      _db.collection('shop_posts');

  // ── Categories ──────────────────────────────────────────────────────────

  Stream<List<ShopCategory>> streamCategories(String shopId) {
    if (shopId.isEmpty) return Stream.value(const <ShopCategory>[]);
    return _categories
        .where('shopId', isEqualTo: shopId)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(ShopCategory.fromFirestore).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      return list;
    });
  }

  Future<ShopCategory> createCategory({
    required String shopId,
    required String name,
    int sortOrder = 0,
  }) async {
    final clean = name.trim();
    if (clean.isEmpty || clean.length > 60) {
      throw ArgumentError('Category name must be 1–60 characters.');
    }
    final ref = await _categories.add({
      'shopId': shopId,
      'name': clean,
      'sortOrder': sortOrder,
      'isActive': true,
      'productCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });
    final snap = await ref.get();
    return ShopCategory.fromFirestore(snap);
  }

  Future<void> updateCategory({
    required String categoryId,
    String? name,
    int? sortOrder,
    bool? isActive,
  }) async {
    final updates = <String, dynamic>{};
    if (name != null) updates['name'] = name.trim();
    if (sortOrder != null) updates['sortOrder'] = sortOrder;
    if (isActive != null) updates['isActive'] = isActive;
    if (updates.isEmpty) return;
    await _categories.doc(categoryId).update(updates);
  }

  Future<void> deleteCategory(String categoryId) async {
    await _categories.doc(categoryId).delete();
  }

  // ── Products ────────────────────────────────────────────────────────────

  Stream<List<ShopProduct>> streamShopProducts(
    String shopId, {
    bool publishedOnly = true,
  }) {
    if (shopId.isEmpty) return Stream.value(const <ShopProduct>[]);
    Query<Map<String, dynamic>> query = _products.where(
      'shopId',
      isEqualTo: shopId,
    );
    if (publishedOnly) {
      query = query.where('status', isEqualTo: 'published');
    }
    return query.orderBy('createdAt', descending: true).snapshots().map(
          (snap) => snap.docs.map(ShopProduct.fromFirestore).toList(),
        );
  }

  Stream<ShopProduct?> streamProduct(String productId) {
    if (productId.isEmpty) return Stream.value(null);
    return _products.doc(productId).snapshots().map(
          (doc) => doc.exists ? ShopProduct.fromFirestore(doc) : null,
        );
  }

  /// One-shot product fetch (used to rehydrate a persisted cart on launch).
  Future<ShopProduct?> getProductById(String productId) async {
    if (productId.isEmpty) return null;
    try {
      final doc = await _products.doc(productId).get();
      return doc.exists ? ShopProduct.fromFirestore(doc) : null;
    } catch (_) {
      return null;
    }
  }

  Future<ShopProduct> createProduct({
    required Shop shop,
    required String title,
    required String description,
    required double priceUsd,
    double? discountPriceUsd,
    required int stock,
    int lowStockThreshold = 3,
    String sku = '',
    String? shopCategoryId,
    required String globalCategory,
    List<String> tags = const <String>[],
    List<ProductVariant> variants = const <ProductVariant>[],
    String status = 'published',
    bool isFeatured = false,
    String? videoUrl,
    Uint8List? videoBytes,
    List<Uint8List> imageBytesList = const <Uint8List>[],
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in to add a product.');
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty || cleanTitle.length > 140) {
      throw ArgumentError('Title must be between 1 and 140 characters.');
    }
    if (priceUsd < 0) throw ArgumentError('Price must be 0 or higher.');
    if (stock < 0) throw ArgumentError('Stock must be 0 or higher.');

    const storage = MediaStorageService();
    final imageUrls = <String>[];
    for (var i = 0; i < imageBytesList.length; i++) {
      final bytes = imageBytesList[i];
      if (bytes.isEmpty) continue;
      final res = await storage.uploadImageBytes(
        bytes,
        folder: 'shops/${shop.id}/products',
        fileName: 'img_${DateTime.now().millisecondsSinceEpoch}_$i.jpg',
        maxBytes: MediaSizeLimits.postMaxImageBytes,
      );
      imageUrls.add(res.url);
    }

    // Upload an attached product video (compressed via MediaStorageService).
    String? resolvedVideoUrl =
        (videoUrl != null && videoUrl.trim().isNotEmpty) ? videoUrl.trim() : null;
    if (videoBytes != null && videoBytes.isNotEmpty) {
      final res = await storage.uploadVideoBytes(
        videoBytes,
        folder: 'shops/${shop.id}/products',
        fileName: 'vid_${DateTime.now().millisecondsSinceEpoch}.mp4',
        contentType: 'video/mp4',
        maxBytes: MediaSizeLimits.postMaxVideoBytes,
      );
      resolvedVideoUrl = res.url;
    }

    final docRef = _products.doc();
    await docRef.set({
      'shopId': shop.id,
      'ownerUid': shop.ownerUid,
      'shopName': shop.name,
      'shopHandle': shop.handle,
      'shopType': shop.type,
      if (shopCategoryId != null && shopCategoryId.isNotEmpty)
        'shopCategoryId': shopCategoryId,
      'globalCategory': globalCategory,
      'title': cleanTitle,
      'description': description.trim(),
      'priceUsd': priceUsd,
      if (discountPriceUsd != null && discountPriceUsd >= 0)
        'discountPriceUsd': discountPriceUsd,
      'stock': stock,
      'lowStockThreshold': lowStockThreshold,
      'sku': sku.trim(),
      'tags': tags,
      'imageUrls': imageUrls,
      if (resolvedVideoUrl != null && resolvedVideoUrl.isNotEmpty)
        'videoUrl': resolvedVideoUrl,
      'variants': variants.map((v) => v.toMap()).toList(),
      'status': status,
      'isFeatured': isFeatured,
      'isBoosted': false,
      if (shop.lat != null) 'lat': shop.lat,
      if (shop.lng != null) 'lng': shop.lng,
      if (shop.geohash != null) 'geohash': shop.geohash,
      'viewCount': 0,
      'clickCount': 0,
      'orderCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await _db.collection('shops').doc(shop.id).update({
      'productCount': FieldValue.increment(1),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (shopCategoryId != null && shopCategoryId.isNotEmpty) {
      await _categories.doc(shopCategoryId).update({
        'productCount': FieldValue.increment(1),
      });
    }

    final snap = await docRef.get();
    return ShopProduct.fromFirestore(snap);
  }

  Future<void> updateProduct({
    required ShopProduct existing,
    required String title,
    required String description,
    required double priceUsd,
    double? discountPriceUsd,
    required int stock,
    int lowStockThreshold = 3,
    String sku = '',
    String? shopCategoryId,
    required String globalCategory,
    List<String> tags = const <String>[],
    List<ProductVariant> variants = const <ProductVariant>[],
    String status = 'published',
    bool isFeatured = false,
    bool? isBoosted,
    String? videoUrl,
    Uint8List? videoBytes,
    bool removeVideo = false,
    List<String>? keepImageUrls,
    List<Uint8List> newImageBytes = const <Uint8List>[],
  }) async {
    const storage = MediaStorageService();
    final urls = List<String>.from(keepImageUrls ?? existing.imageUrls);
    for (var i = 0; i < newImageBytes.length; i++) {
      final bytes = newImageBytes[i];
      if (bytes.isEmpty) continue;
      final res = await storage.uploadImageBytes(
        bytes,
        folder: 'shops/${existing.shopId}/products',
        fileName: 'img_${DateTime.now().millisecondsSinceEpoch}_$i.jpg',
        maxBytes: MediaSizeLimits.postMaxImageBytes,
      );
      urls.add(res.url);
    }

    // Resolve the product video: remove, replace with a fresh upload, or keep.
    Object? videoFieldValue;
    if (removeVideo) {
      videoFieldValue = FieldValue.delete();
    } else if (videoBytes != null && videoBytes.isNotEmpty) {
      final res = await storage.uploadVideoBytes(
        videoBytes,
        folder: 'shops/${existing.shopId}/products',
        fileName: 'vid_${DateTime.now().millisecondsSinceEpoch}.mp4',
        contentType: 'video/mp4',
        maxBytes: MediaSizeLimits.postMaxVideoBytes,
      );
      videoFieldValue = res.url;
    } else {
      final keep = (videoUrl != null && videoUrl.trim().isNotEmpty)
          ? videoUrl.trim()
          : (existing.videoUrl ?? '').trim();
      videoFieldValue = keep.isNotEmpty ? keep : FieldValue.delete();
    }

    await _products.doc(existing.id).update({
      'title': title.trim(),
      'description': description.trim(),
      'priceUsd': priceUsd,
      'discountPriceUsd': (discountPriceUsd != null && discountPriceUsd >= 0)
          ? discountPriceUsd
          : FieldValue.delete(),
      'stock': stock,
      'lowStockThreshold': lowStockThreshold,
      'sku': sku.trim(),
      if (shopCategoryId != null && shopCategoryId.isNotEmpty)
        'shopCategoryId': shopCategoryId
      else
        'shopCategoryId': FieldValue.delete(),
      'globalCategory': globalCategory,
      'tags': tags,
      'imageUrls': urls,
      'videoUrl': videoFieldValue,
      'variants': variants.map((v) => v.toMap()).toList(),
      'status': status,
      'isFeatured': isFeatured,
      if (isBoosted != null) 'isBoosted': isBoosted,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setProductStatus(ShopProduct product, String status) async {
    await _products.doc(product.id).update({
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteProduct(ShopProduct product) async {
    await _products.doc(product.id).delete();
    await _db.collection('shops').doc(product.shopId).update({
      'productCount': FieldValue.increment(-1),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (product.shopCategoryId != null && product.shopCategoryId!.isNotEmpty) {
      await _categories.doc(product.shopCategoryId!).update({
        'productCount': FieldValue.increment(-1),
      });
    }
  }

  Future<void> recordProductView(String productId) async {
    try {
      await _products.doc(productId).update({
        'viewCount': FieldValue.increment(1),
      });
    } catch (_) {
      // Non-fatal analytics write.
    }
  }

  // ── Shop Posts / Updates ────────────────────────────────────────────────

  Stream<List<ShopPost>> streamShopPosts(String shopId) {
    if (shopId.isEmpty) return Stream.value(const <ShopPost>[]);
    return _posts
        .where('shopId', isEqualTo: shopId)
        .orderBy('createdAt', descending: true)
        .limit(30)
        .snapshots()
        .map((snap) => snap.docs.map(ShopPost.fromFirestore).toList());
  }

  Future<void> createShopPost({
    required Shop shop,
    required String caption,
    Uint8List? imageBytes,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in to post a shop update.');
    final clean = caption.trim();
    if (clean.isEmpty) throw ArgumentError('Write an update caption first.');

    String? imageUrl;
    if (imageBytes != null && imageBytes.isNotEmpty) {
      final res = await const MediaStorageService().uploadImageBytes(
        imageBytes,
        folder: 'shops/${shop.id}/posts',
        fileName: 'post_${DateTime.now().millisecondsSinceEpoch}.jpg',
        maxBytes: MediaSizeLimits.postMaxImageBytes,
      );
      imageUrl = res.url;
    }

    await _posts.add({
      'shopId': shop.id,
      'authorUid': user.uid,
      'shopName': shop.name,
      if (shop.logoUrl != null) 'shopLogoUrl': shop.logoUrl,
      'caption': clean,
      if (imageUrl != null) 'imageUrl': imageUrl,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
