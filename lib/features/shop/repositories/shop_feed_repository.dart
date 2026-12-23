import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:postgram/features/shop/models/shop_models.dart';
import 'package:postgram/features/shop/services/geo_service.dart';

/// Result page for cursor-based ranked feed loading.
class ShopFeedPage {
  const ShopFeedPage({
    required this.shops,
    required this.products,
    required this.lastShopDoc,
    required this.lastProductDoc,
    required this.hasMore,
  });

  final List<Shop> shops;
  final List<ShopProduct> products;
  final DocumentSnapshot<Map<String, dynamic>>? lastShopDoc;
  final DocumentSnapshot<Map<String, dynamic>>? lastProductDoc;
  final bool hasMore;
}

/// 4-tier priority ranking & discovery engine for Postgram Shop:
/// 1. Followed shops & shops owned by followed users (newest/most relevant)
/// 2. Geo-weighted shuffled nearest shops & products (expanding radius rings)
/// 3. Trending / popular
/// 4. General active catalog fallback
///
/// Deduplicates all entities via `seenShopIds` / `seenProductIds`.
class ShopFeedRepository {
  ShopFeedRepository({
    FirebaseFirestore? firestore,
    this.config = const ShopRankingConfig(),
  }) : _firestoreInstance = firestore;

  final FirebaseFirestore? _firestoreInstance;
  final ShopRankingConfig config;

  FirebaseFirestore get _db => _firestoreInstance ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _shops =>
      _db.collection('shops');
  CollectionReference<Map<String, dynamic>> get _products =>
      _db.collection('shop_products');

  Future<Set<String>> _getFollowedUserIds(String uid) async {
    if (uid.isEmpty) return const <String>{};
    try {
      final snap = await _db
          .collection('follows')
          .where('followerUid', isEqualTo: uid)
          .limit(100)
          .get();
      return snap.docs
          .map((d) => (d.data()['followingUid'] ?? d.data()['targetUid'] ?? '')
              .toString())
          .where((id) => id.isNotEmpty)
          .toSet();
    } catch (_) {
      return const <String>{};
    }
  }

  Future<Set<String>> _getFollowedShopIds(String uid) async {
    if (uid.isEmpty) return const <String>{};
    try {
      final snap = await _db
          .collection('shop_followers')
          .where('userId', isEqualTo: uid)
          .limit(100)
          .get();
      return snap.docs
          .map((d) => (d.data()['shopId'] ?? '').toString())
          .where((id) => id.isNotEmpty)
          .toSet();
    } catch (_) {
      return const <String>{};
    }
  }

  Future<Set<String>> _getBlockedShopIds(String uid) async {
    if (uid.isEmpty) return const <String>{};
    try {
      final snap = await _db
          .collection('shop_blocks')
          .where('blockerUid', isEqualTo: uid)
          .limit(100)
          .get();
      return snap.docs
          .map((d) => (d.data()['shopId'] ?? '').toString())
          .where((id) => id.isNotEmpty)
          .toSet();
    } catch (_) {
      return const <String>{};
    }
  }

  /// Fetches a ranked, deduplicated page of Shops and Products.
  Future<ShopFeedPage> fetchRankedFeed({
    required String currentUid,
    required String tab, // 'Following', 'Nearby', 'Categories', 'Trending'
    String? category,
    UserGeoLocation? userLocation,
    double? maxRadiusKm,
    Set<String>? seenShopIds,
    Set<String>? seenProductIds,
    DocumentSnapshot<Map<String, dynamic>>? lastShopDoc,
    DocumentSnapshot<Map<String, dynamic>>? lastProductDoc,
    int? seed,
  }) async {
    final rng = math.Random(seed ?? DateTime.now().millisecondsSinceEpoch);
    final blockedIds = await _getBlockedShopIds(currentUid);
    final followedShopIds = await _getFollowedShopIds(currentUid);
    final followedUserIds = await _getFollowedUserIds(currentUid);

    final outShops = <Shop>[];
    final outProducts = <ShopProduct>[];
    final usedShopIds = <String>{...?seenShopIds};
    final usedProductIds = <String>{...?seenProductIds};

    void addShop(Shop s) {
      if (blockedIds.contains(s.id)) return;
      if (s.status == 'deactivated' || s.status == 'suspended') return;
      if (!usedShopIds.add(s.id)) return;
      double? dist;
      if (userLocation != null && s.lat != null && s.lng != null) {
        dist = GeoService.distanceKm(
          userLocation.lat,
          userLocation.lng,
          s.lat!,
          s.lng!,
        );
      }
      outShops.add(dist != null ? s.copyWith(distanceKm: dist) : s);
    }

    void addProduct(ShopProduct p) {
      if (blockedIds.contains(p.shopId)) return;
      if (p.status != 'published') return;
      if (!usedProductIds.add(p.id)) return;
      double? dist;
      if (userLocation != null && p.lat != null && p.lng != null) {
        dist = GeoService.distanceKm(
          userLocation.lat,
          userLocation.lng,
          p.lat!,
          p.lng!,
        );
      }
      outProducts.add(dist != null ? p.copyWith(distanceKm: dist) : p);
    }

    // ── Tier 1: Followed shops & followed users' shops ───────────────────
    if (tab == 'Following' || (lastShopDoc == null && tab == 'Trending')) {
      final shopIdChunks = _chunk(followedShopIds.toList(), 10);
      for (final chunk in shopIdChunks) {
        final snap = await _shops
            .where(FieldPath.documentId, whereIn: chunk)
            .get();
        for (final doc in snap.docs) {
          addShop(Shop.fromFirestore(doc));
        }
        final pSnap = await _products
            .where('shopId', whereIn: chunk)
            .where('status', isEqualTo: 'published')
            .orderBy('createdAt', descending: true)
            .limit(config.pageSize)
            .get();
        for (final doc in pSnap.docs) {
          addProduct(ShopProduct.fromFirestore(doc));
        }
      }

      final userChunks = _chunk(followedUserIds.toList(), 10);
      for (final chunk in userChunks) {
        final snap = await _shops
            .where('ownerUid', whereIn: chunk)
            .where('status', isEqualTo: 'active')
            .limit(config.pageSize)
            .get();
        for (final doc in snap.docs) {
          addShop(Shop.fromFirestore(doc));
        }
      }
    }

    // If user is on the dedicated Following tab, return only Tier 1 items.
    if (tab == 'Following') {
      outProducts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return ShopFeedPage(
        shops: outShops,
        products: outProducts,
        lastShopDoc: null,
        lastProductDoc: null,
        hasMore: false,
      );
    }

    // ── Tier 2: Geo-weighted shuffled Nearby (expanding rings) ───────────
    if (tab == 'Nearby' && userLocation != null) {
      final rings = maxRadiusKm != null
          ? <double>[maxRadiusKm]
          : config.radiusRingsKm;
      for (final ringKm in rings) {
        if (outShops.length >= config.pageSize &&
            outProducts.length >= config.pageSize) {
          break;
        }
        final bounds = GeoService.prefixBounds(
          userLocation.lat,
          userLocation.lng,
          ringKm,
        );
        final nearbyShops = await _shops
            .where('status', isEqualTo: 'active')
            .where('geohash', isGreaterThanOrEqualTo: bounds.start)
            .where('geohash', isLessThanOrEqualTo: bounds.end)
            .limit(config.pageSize * 2)
            .get();

        final candidates = <({Shop shop, double score})>[];
        for (final doc in nearbyShops.docs) {
          final s = Shop.fromFirestore(doc);
          if (s.lat == null || s.lng == null) continue;
          final d = GeoService.distanceKm(
            userLocation.lat,
            userLocation.lng,
            s.lat!,
            s.lng!,
          );
          if (d > ringKm) continue;
          final base = config.nearbyWeight * (1.0 - (d / ringKm)).clamp(0.0, 1.0);
          final rating = s.ratingAvg * 4.0;
          final boost = s.isBoosted ? config.boostMultiplier : 1.0;
          final jitter = 1.0 + ((rng.nextDouble() * 2 - 1) * config.shuffleJitter);
          candidates.add((shop: s.copyWith(distanceKm: d), score: (base + rating) * boost * jitter));
        }
        candidates.sort((a, b) => b.score.compareTo(a.score));
        for (final c in candidates) {
          addShop(c.shop);
        }

        final nearbyProducts = await _products
            .where('status', isEqualTo: 'published')
            .where('geohash', isGreaterThanOrEqualTo: bounds.start)
            .where('geohash', isLessThanOrEqualTo: bounds.end)
            .limit(config.pageSize * 2)
            .get();

        final prodCandidates = <({ShopProduct product, double score})>[];
        for (final doc in nearbyProducts.docs) {
          final p = ShopProduct.fromFirestore(doc);
          if (p.lat == null || p.lng == null) continue;
          final d = GeoService.distanceKm(
            userLocation.lat,
            userLocation.lng,
            p.lat!,
            p.lng!,
          );
          if (d > ringKm) continue;
          final base = config.nearbyWeight * (1.0 - (d / ringKm)).clamp(0.0, 1.0);
          final boost = p.isBoosted ? config.boostMultiplier : 1.0;
          final jitter = 1.0 + ((rng.nextDouble() * 2 - 1) * config.shuffleJitter);
          prodCandidates.add((product: p.copyWith(distanceKm: d), score: base * boost * jitter));
        }
        prodCandidates.sort((a, b) => b.score.compareTo(a.score));
        for (final c in prodCandidates) {
          addProduct(c.product);
        }
      }
    }

    // ── Tier 3 & 4: Trending / Category / General fallback ───────────────
    Query<Map<String, dynamic>> shopQuery =
        _shops.where('status', isEqualTo: 'active');
    Query<Map<String, dynamic>> productQuery =
        _products.where('status', isEqualTo: 'published');

    if (category != null && category.isNotEmpty && category != 'All') {
      shopQuery = shopQuery.where('category', isEqualTo: category);
      productQuery = productQuery.where('globalCategory', isEqualTo: category);
    }

    if (tab == 'Trending' && (category == null || category == 'All')) {
      shopQuery = shopQuery.orderBy('followerCount', descending: true);
      productQuery = productQuery.orderBy('orderCount', descending: true);
    } else {
      shopQuery = shopQuery.orderBy('createdAt', descending: true);
      productQuery = productQuery.orderBy('createdAt', descending: true);
    }

    if (lastShopDoc != null) {
      shopQuery = shopQuery.startAfterDocument(lastShopDoc);
    }
    if (lastProductDoc != null) {
      productQuery = productQuery.startAfterDocument(lastProductDoc);
    }

    final shopSnap = await shopQuery.limit(config.pageSize).get();
    final productSnap = await productQuery.limit(config.pageSize).get();

    for (final doc in shopSnap.docs) {
      addShop(Shop.fromFirestore(doc));
    }
    for (final doc in productSnap.docs) {
      addProduct(ShopProduct.fromFirestore(doc));
    }

    final nextLastShop =
        shopSnap.docs.isNotEmpty ? shopSnap.docs.last : lastShopDoc;
    final nextLastProduct =
        productSnap.docs.isNotEmpty ? productSnap.docs.last : lastProductDoc;
    final hasMore = shopSnap.docs.length == config.pageSize ||
        productSnap.docs.length == config.pageSize;

    return ShopFeedPage(
      shops: outShops,
      products: outProducts,
      lastShopDoc: nextLastShop,
      lastProductDoc: nextLastProduct,
      hasMore: hasMore,
    );
  }

  List<List<T>> _chunk<T>(List<T> list, int size) {
    final chunks = <List<T>>[];
    for (var i = 0; i < list.length; i += size) {
      chunks.add(list.sublist(i, math.min(i + size, list.length)));
    }
    return chunks;
  }
}
