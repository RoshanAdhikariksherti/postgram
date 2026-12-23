import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/features/shop/models/shop_models.dart';

/// Repository for Shop Orders, Reviews, Promotions, Staff, Analytics & Activity Log.
class ShopOrderRepository {
  ShopOrderRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestoreInstance = firestore,
        _authInstance = auth;

  final FirebaseFirestore? _firestoreInstance;
  final FirebaseAuth? _authInstance;

  FirebaseFirestore get _db => _firestoreInstance ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _authInstance ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _orders =>
      _db.collection('shop_orders');
  CollectionReference<Map<String, dynamic>> get _reviews =>
      _db.collection('shop_reviews');
  CollectionReference<Map<String, dynamic>> get _promotions =>
      _db.collection('shop_promotions');
  CollectionReference<Map<String, dynamic>> get _staff =>
      _db.collection('shop_staff');
  CollectionReference<Map<String, dynamic>> get _activity =>
      _db.collection('shop_activity_log');

  // ── Orders ──────────────────────────────────────────────────────────────

  Stream<List<ShopOrder>> streamShopOrders(String shopId) {
    if (shopId.isEmpty) return Stream.value(const <ShopOrder>[]);
    return _orders
        .where('shopId', isEqualTo: shopId)
        .orderBy('createdAt', descending: true)
        .limit(60)
        .snapshots()
        .map((snap) => snap.docs.map(ShopOrder.fromFirestore).toList());
  }

  Stream<List<ShopOrder>> streamBuyerOrders() {
    final uid = _auth.currentUser?.uid ?? '';
    if (uid.isEmpty) return Stream.value(const <ShopOrder>[]);
    return _orders
        .where('buyerUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(60)
        .snapshots()
        .map((snap) => snap.docs.map(ShopOrder.fromFirestore).toList());
  }

  Future<ShopOrder> placeOrder({
    required ShopProduct product,
    ProductVariant? variant,
    int quantity = 1,
    String note = '',
    int discountPercent = 0,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in to place an order.');
    if (product.ownerUid == user.uid) {
      throw StateError('You cannot order your own shop product.');
    }
    if (quantity < 1) throw ArgumentError('Quantity must be at least 1.');
    final safeDiscount = discountPercent.clamp(0, 95);
    final unitPrice = variant?.priceUsd ?? product.effectivePriceUsd;
    final subtotal = unitPrice * quantity;
    final discountUsd = subtotal * (safeDiscount / 100.0);
    final total = (subtotal - discountUsd).clamp(0.0, double.infinity);
    final buyerName = user.displayName?.trim().isNotEmpty == true
        ? user.displayName!.trim()
        : (user.email?.split('@').first ?? 'Buyer');

    final entry = ShopOrderHistoryEntry(
      status: 'requested',
      byUid: user.uid,
      at: DateTime.now(),
    );

    final ref = await _orders.add({
      'shopId': product.shopId,
      'sellerUid': product.ownerUid,
      'buyerUid': user.uid,
      'buyerName': buyerName,
      'productId': product.id,
      'productTitle': product.title,
      'variantName': variant?.name ?? '',
      'quantity': quantity,
      'unitPriceUsd': unitPrice,
      'subtotalUsd': double.parse(subtotal.toStringAsFixed(2)),
      'discountPercent': safeDiscount,
      'discountUsd': double.parse(discountUsd.toStringAsFixed(2)),
      'totalUsd': double.parse(total.toStringAsFixed(2)),
      'status': 'requested',
      if (note.trim().isNotEmpty) 'note': note.trim(),
      'history': [entry.toMap()],
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    // Best-effort product counter, analytics rollup & seller notification.
    try {
      await _db.collection('shop_products').doc(product.id).update({
        'orderCount': FieldValue.increment(1),
      });
      await _incrementDailyAnalytics(
        product.shopId,
        orders: 1,
        revenueUsd: double.parse(total.toStringAsFixed(2)),
      );
      await _db.collection('notifications').add({
        'targetUid': product.ownerUid,
        'actorUid': user.uid,
        'actorName': buyerName,
        'actorUsername': buyerName,
        'actorDisplayName': buyerName,
        'type': 'system',
        'title': 'New shop order',
        'body': '$buyerName ordered $quantity× "${product.title}"',
        'previewText': 'ordered "${product.title}" from your shop',
        'targetPath': '/shops/${product.shopId}/dashboard',
        'shopId': product.shopId,
        'orderId': ref.id,
        'postId': product.id,
        'isRead': false,
        'createdAt': DateTime.now().toIso8601String(),
      });
    } catch (_) {
      // Non-fatal.
    }

    final snap = await ref.get();
    return ShopOrder.fromFirestore(snap);
  }

  /// Validate a coupon code across the shops present in a cart. Returns the
  /// discount percent (0 when no active coupon matches). Moves the query out of
  /// the UI so the cart screen stays presentation-only.
  Future<int> validateCoupon({
    required String code,
    required Set<String> shopIds,
  }) async {
    final trimmed = code.trim().toUpperCase();
    if (trimmed.isEmpty || shopIds.isEmpty) return 0;
    try {
      final snap = await _promotions
          .where('shopId', whereIn: shopIds.toList())
          .where('type', isEqualTo: 'coupon')
          .where('isActive', isEqualTo: true)
          .where('code', isEqualTo: trimmed)
          .limit(1)
          .get();
      if (snap.docs.isEmpty) return 0;
      final raw = snap.docs.first.data()['discountPercent'];
      return raw is num ? raw.toInt().clamp(0, 95) : 0;
    } catch (_) {
      return 0;
    }
  }

  /// Allowed order status transitions — kept in lock-step with the
  /// `shop_orders` Firestore rules (manager: requested→accepted/declined,
  /// accepted→completed; buyer: requested→cancelled).
  static const Map<String, Set<String>> _orderTransitions = {
    'requested': {'accepted', 'declined', 'cancelled'},
    'accepted': {'completed'},
    'completed': {},
    'declined': {},
    'cancelled': {},
  };

  Future<void> updateOrderStatus(ShopOrder order, String nextStatus) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in to update an order.');
    final allowed = _orderTransitions[order.status] ?? const <String>{};
    if (!allowed.contains(nextStatus)) {
      throw StateError(
        'Cannot move an order from "${order.status}" to "$nextStatus".',
      );
    }
    final entry = ShopOrderHistoryEntry(
      status: nextStatus,
      byUid: user.uid,
      at: DateTime.now(),
    );
    await _orders.doc(order.id).update({
      'status': nextStatus,
      'history': FieldValue.arrayUnion([entry.toMap()]),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    final targetUid =
        user.uid == order.buyerUid ? order.sellerUid : order.buyerUid;
    try {
      await _db.collection('notifications').add({
        'targetUid': targetUid,
        'actorUid': user.uid,
        'actorUsername': user.displayName ?? 'User',
        'actorDisplayName': user.displayName ?? 'User',
        'type': 'system',
        'title': 'Shop order ${nextStatus.toUpperCase()}',
        'body': '"${order.productTitle}" is now $nextStatus',
        'previewText': '"${order.productTitle}" is now $nextStatus',
        'targetPath': '/shops/orders',
        'shopId': order.shopId,
        'orderId': order.id,
        'isRead': false,
        'createdAt': DateTime.now().toIso8601String(),
      });
    } catch (_) {
      // Non-fatal.
    }
  }

  // ── Reviews ─────────────────────────────────────────────────────────────

  Stream<List<ShopReview>> streamReviews(String shopId) {
    if (shopId.isEmpty) return Stream.value(const <ShopReview>[]);
    return _reviews
        .where('shopId', isEqualTo: shopId)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) => snap.docs.map(ShopReview.fromFirestore).toList());
  }

  Future<void> addReview({
    required Shop shop,
    required int rating,
    String comment = '',
    String? productId,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in to leave a review.');
    final clamped = rating.clamp(1, 5);
    final authorName = user.displayName?.trim().isNotEmpty == true
        ? user.displayName!.trim()
        : (user.email?.split('@').first ?? 'Customer');

    await _reviews.add({
      'shopId': shop.id,
      if (productId != null) 'productId': productId,
      'authorUid': user.uid,
      'authorName': authorName,
      'rating': clamped,
      'comment': comment.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });

    final nextCount = shop.ratingCount + 1;
    final nextAvg = ((shop.ratingAvg * shop.ratingCount) + clamped) / nextCount;
    try {
      await _db.collection('shops').doc(shop.id).update({
        'ratingCount': nextCount,
        'ratingAvg': double.parse(nextAvg.toStringAsFixed(2)),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Non-fatal rollup.
    }
  }

  // ── Promotions & Offers ─────────────────────────────────────────────────

  Stream<List<ShopPromotion>> streamPromotions(
    String shopId, {
    bool activeOnly = false,
  }) {
    if (shopId.isEmpty) return Stream.value(const <ShopPromotion>[]);
    Query<Map<String, dynamic>> query = _promotions.where(
      'shopId',
      isEqualTo: shopId,
    );
    if (activeOnly) {
      query = query.where('isActive', isEqualTo: true);
    }
    return query.orderBy('createdAt', descending: true).snapshots().map(
          (snap) => snap.docs.map(ShopPromotion.fromFirestore).toList(),
        );
  }

  Future<void> createPromotion({
    required String shopId,
    required String type,
    required String title,
    String code = '',
    int discountPercent = 0,
    String description = '',
    DateTime? expiresAt,
  }) async {
    await _promotions.add({
      'shopId': shopId,
      'type': type,
      'title': title.trim(),
      'code': code.trim().toUpperCase(),
      'discountPercent': discountPercent.clamp(0, 95),
      'description': description.trim(),
      'isActive': true,
      if (expiresAt != null) 'expiresAt': Timestamp.fromDate(expiresAt),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> togglePromotion(String promoId, bool isActive) async {
    await _promotions.doc(promoId).update({'isActive': isActive});
  }

  Future<void> deletePromotion(String promoId) async {
    await _promotions.doc(promoId).delete();
  }

  // ── Staff / Roles ───────────────────────────────────────────────────────

  Stream<List<ShopStaffMember>> streamStaff(String shopId) {
    if (shopId.isEmpty) return Stream.value(const <ShopStaffMember>[]);
    return _staff
        .where('shopId', isEqualTo: shopId)
        .snapshots()
        .map((snap) => snap.docs.map(ShopStaffMember.fromFirestore).toList());
  }

  Future<void> addOrUpdateStaff({
    required String shopId,
    required String userId,
    required String displayName,
    required String role,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in to manage staff.');
    if (!['manager', 'editor'].contains(role)) {
      throw ArgumentError('Role must be manager or editor.');
    }
    await _staff.doc('${shopId}_${userId.trim()}').set({
      'shopId': shopId,
      'userId': userId.trim(),
      'displayName': displayName.trim().isEmpty ? 'Member' : displayName.trim(),
      'role': role,
      'addedBy': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> removeStaff(String shopId, String userId) async {
    await _staff.doc('${shopId}_$userId').delete();
  }

  // ── Analytics & Activity Log ────────────────────────────────────────────

  Future<void> _incrementDailyAnalytics(
    String shopId, {
    int orders = 0,
    double revenueUsd = 0.0,
  }) async {
    if (shopId.isEmpty) return;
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
        if (orders != 0) 'orders': FieldValue.increment(orders),
        if (revenueUsd != 0.0) 'revenueUsd': FieldValue.increment(revenueUsd),
      }, SetOptions(merge: true));
    } catch (_) {
      // Non-fatal analytics rollup.
    }
  }

  Stream<List<ShopDailyAnalytics>> streamDailyAnalytics(String shopId) {
    if (shopId.isEmpty) return Stream.value(const <ShopDailyAnalytics>[]);
    return _db
        .collection('shop_analytics')
        .doc(shopId)
        .collection('daily')
        .orderBy('date', descending: true)
        .limit(14)
        .snapshots()
        .map(
          (snap) => snap.docs.map(ShopDailyAnalytics.fromFirestore).toList(),
        );
  }

  Stream<List<ShopActivityEntry>> streamActivityLog(String shopId) {
    if (shopId.isEmpty) return Stream.value(const <ShopActivityEntry>[]);
    return _activity
        .where('shopId', isEqualTo: shopId)
        .orderBy('createdAt', descending: true)
        .limit(40)
        .snapshots()
        .map((snap) => snap.docs.map(ShopActivityEntry.fromFirestore).toList());
  }
}
