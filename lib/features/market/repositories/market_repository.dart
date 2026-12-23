import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';

final _marketAuthUserProvider = StreamProvider<User?>((ref) {
  try {
    return FirebaseAuth.instance.authStateChanges();
  } catch (_) {
    return const Stream<User?>.empty();
  }
});

final marketCurrentUidProvider = Provider<String>((ref) {
  final authAsync = ref.watch(_marketAuthUserProvider);
  final streamUid = authAsync.valueOrNull?.uid;
  if (streamUid != null) return streamUid;
  try {
    return FirebaseAuth.instance.currentUser?.uid ?? '';
  } catch (_) {
    return '';
  }
});

final marketRepositoryProvider = Provider<MarketRepository>((ref) {
  return MarketRepository(
    firestore: FirebaseFirestore.instance,
    auth: FirebaseAuth.instance,
  );
});

final marketItemsLimitedProvider = StreamProvider.autoDispose
    .family<List<MarketItem>, ({String? category, int limit})>((ref, args) {
  return ref
      .watch(marketRepositoryProvider)
      .streamItems(category: args.category, limit: args.limit);
});

final marketOrdersProvider =
    StreamProvider.autoDispose<List<MarketOrder>>((ref) {
  return ref.watch(marketRepositoryProvider).streamMyOrders();
});

class MarketItem {
  const MarketItem({
    required this.id,
    required this.sellerUid,
    required this.sellerName,
    required this.title,
    required this.description,
    required this.priceUsd,
    required this.category,
    this.imageUrl,
    this.isSold = false,
    required this.createdAt,
  });

  final String id;
  final String sellerUid;
  final String sellerName;
  final String title;
  final String description;
  final double priceUsd;
  final String category;
  final String? imageUrl;
  final bool isSold;
  final DateTime createdAt;

  factory MarketItem.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawCreated = data['createdAt'];
    final createdAt = rawCreated is Timestamp
        ? rawCreated.toDate()
        : DateTime.now();
    return MarketItem(
      id: doc.id,
      sellerUid: (data['sellerUid'] ?? '').toString(),
      sellerName: (data['sellerName'] ?? 'Creator').toString(),
      title: (data['title'] ?? '').toString(),
      description: (data['description'] ?? '').toString(),
      priceUsd: (data['priceUsd'] as num?)?.toDouble() ?? 0.0,
      category: (data['category'] ?? 'Digital').toString(),
      imageUrl: data['imageUrl']?.toString(),
      isSold: data['isSold'] == true,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'sellerUid': sellerUid,
      'sellerName': sellerName,
      'title': title,
      'description': description,
      'priceUsd': priceUsd,
      'category': category,
      if (imageUrl != null && imageUrl!.isNotEmpty) 'imageUrl': imageUrl,
      'isSold': isSold,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}

class MarketOrder {
  const MarketOrder({
    required this.id,
    required this.buyerUid,
    required this.sellerUid,
    required this.itemId,
    required this.title,
    required this.priceUsd,
    required this.status,
    required this.createdAt,
    required this.isIncoming,
    this.buyerName = 'Buyer',
    this.sellerName = 'Seller',
    this.note = '',
  });

  final String id;
  final String buyerUid;
  final String sellerUid;
  final String itemId;
  final String title;
  final double priceUsd;
  final String status;
  final DateTime createdAt;
  final bool isIncoming;
  final String buyerName;
  final String sellerName;
  final String note;

  factory MarketOrder.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    required String currentUid,
  }) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawCreated = data['createdAt'];
    final sellerUid = (data['sellerUid'] ?? '').toString();
    return MarketOrder(
      id: doc.id,
      buyerUid: (data['buyerUid'] ?? '').toString(),
      sellerUid: sellerUid,
      itemId: (data['itemId'] ?? '').toString(),
      title: (data['title'] ?? 'Item').toString(),
      priceUsd: (data['priceUsd'] as num?)?.toDouble() ?? 0.0,
      status: (data['status'] ?? 'requested').toString(),
      createdAt: rawCreated is Timestamp ? rawCreated.toDate() : DateTime.now(),
      isIncoming: sellerUid == currentUid,
      buyerName: (data['buyerName'] ?? 'Buyer').toString(),
      sellerName: (data['sellerName'] ?? 'Seller').toString(),
      note: (data['note'] ?? '').toString(),
    );
  }
}

class MarketRepository {
  MarketRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestoreInstance = firestore,
        _authInstance = auth;

  final FirebaseFirestore? _firestoreInstance;
  final FirebaseAuth? _authInstance;

  FirebaseFirestore get _firestore =>
      _firestoreInstance ?? FirebaseFirestore.instance;

  FirebaseAuth get _auth => _authInstance ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _items =>
      _firestore.collection('market_items');

  CollectionReference<Map<String, dynamic>> get _orders =>
      _firestore.collection('market_orders');

  Stream<List<MarketItem>> streamItems({String? category, int limit = 40}) {
    Query<Map<String, dynamic>> query =
        _items.orderBy('createdAt', descending: true).limit(limit);
    if (category != null && category.isNotEmpty && category != 'All') {
      query = _items
          .where('category', isEqualTo: category)
          .orderBy('createdAt', descending: true)
          .limit(limit);
    }
    return query.snapshots().map(
          (snap) => snap.docs.map(MarketItem.fromFirestore).toList(),
        );
  }

  Stream<List<MarketOrder>> streamMyOrders() {
    final uid = _auth.currentUser?.uid ?? '';
    if (uid.isEmpty) return Stream.value(const <MarketOrder>[]);

    final controller = StreamController<List<MarketOrder>>();
    List<MarketOrder> buyerOrders = const [];
    List<MarketOrder> sellerOrders = const [];

    void emit() {
      final byId = <String, MarketOrder>{};
      for (final o in buyerOrders) {
        byId[o.id] = o;
      }
      for (final o in sellerOrders) {
        byId[o.id] = o;
      }
      final merged = byId.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      if (!controller.isClosed) {
        controller.add(merged);
      }
    }

    final sub1 = _orders
        .where('buyerUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(40)
        .snapshots()
        .listen(
      (snap) {
        buyerOrders = snap.docs
            .map((d) => MarketOrder.fromFirestore(d, currentUid: uid))
            .toList();
        emit();
      },
      onError: controller.addError,
    );

    final sub2 = _orders
        .where('sellerUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(40)
        .snapshots()
        .listen(
      (snap) {
        sellerOrders = snap.docs
            .map((d) => MarketOrder.fromFirestore(d, currentUid: uid))
            .toList();
        emit();
      },
      onError: controller.addError,
    );

    controller.onCancel = () async {
      await sub1.cancel();
      await sub2.cancel();
    };
    return controller.stream;
  }

  Future<MarketItem> createListing({
    required String title,
    required String description,
    required double priceUsd,
    required String category,
    Uint8List? imageBytes,
    String imageFileName = 'listing.jpg',
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in to publish a marketplace listing.');
    }

    final trimmedTitle = title.trim();
    final trimmedDesc = description.trim();
    if (trimmedTitle.isEmpty || trimmedTitle.length > 120) {
      throw ArgumentError('Title must be between 1 and 120 characters.');
    }
    if (trimmedDesc.length > 2000) {
      throw ArgumentError('Description must be 2000 characters or fewer.');
    }
    if (priceUsd < 0 || priceUsd > 100000) {
      throw ArgumentError('Price must be between 0 and 100,000 USD.');
    }

    String? imageUrl;
    if (imageBytes != null && imageBytes.isNotEmpty) {
      final result = await const MediaStorageService().uploadImageBytes(
        imageBytes,
        folder: 'market/${user.uid}',
        fileName: '${DateTime.now().millisecondsSinceEpoch}_$imageFileName',
        maxBytes: MediaSizeLimits.postMaxImageBytes,
      );
      imageUrl = result.url;
    }

    final docRef = _items.doc();
    final item = MarketItem(
      id: docRef.id,
      sellerUid: user.uid,
      sellerName: user.displayName?.trim().isNotEmpty == true
          ? user.displayName!.trim()
          : (user.email?.split('@').first ?? 'Creator'),
      title: trimmedTitle,
      description: trimmedDesc,
      priceUsd: priceUsd,
      category: category,
      imageUrl: imageUrl,
      createdAt: DateTime.now(),
    );

    final payload = item.toMap();
    payload['createdAt'] = FieldValue.serverTimestamp();
    await docRef.set(payload);
    return item;
  }

  Future<void> updateListing({
    required MarketItem existing,
    required String title,
    required String description,
    required double priceUsd,
    required String category,
    Uint8List? imageBytes,
    String imageFileName = 'listing.jpg',
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in to update a listing.');
    }
    if (existing.sellerUid != user.uid) {
      throw StateError('You can only edit your own listings.');
    }
    final trimmedTitle = title.trim();
    final trimmedDesc = description.trim();
    if (trimmedTitle.isEmpty || trimmedTitle.length > 120) {
      throw ArgumentError('Title must be between 1 and 120 characters.');
    }
    if (trimmedDesc.length > 2000) {
      throw ArgumentError('Description must be 2000 characters or fewer.');
    }
    if (priceUsd < 0 || priceUsd > 100000) {
      throw ArgumentError('Price must be between 0 and 100,000 USD.');
    }

    String? imageUrl = existing.imageUrl;
    if (imageBytes != null && imageBytes.isNotEmpty) {
      final result = await const MediaStorageService().uploadImageBytes(
        imageBytes,
        folder: 'market/${user.uid}',
        fileName: '${DateTime.now().millisecondsSinceEpoch}_$imageFileName',
        maxBytes: MediaSizeLimits.postMaxImageBytes,
      );
      imageUrl = result.url;
    }

    await _items.doc(existing.id).update({
      'title': trimmedTitle,
      'description': trimmedDesc,
      'priceUsd': priceUsd,
      'category': category,
      'updatedAt': FieldValue.serverTimestamp(),
      if (imageUrl != null && imageUrl.isNotEmpty) 'imageUrl': imageUrl,
    });
  }

  Future<void> deleteListing(MarketItem item) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in to delete a listing.');
    }
    if (item.sellerUid != user.uid) {
      throw StateError('You can only delete your own listings.');
    }
    await _items.doc(item.id).delete();
  }

  Future<void> toggleSoldStatus(MarketItem item, bool isSold) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in to update a listing.');
    }
    if (item.sellerUid != user.uid) {
      throw StateError('You can only update your own listings.');
    }
    await _items.doc(item.id).update({'isSold': isSold});
  }

  Future<void> placeOrder(MarketItem item, {String note = ''}) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in to place an order.');
    }
    if (item.sellerUid == user.uid) {
      throw StateError('You cannot order your own listing.');
    }
    if (item.isSold) {
      throw StateError('This item has already been sold.');
    }
    final buyerName = user.displayName?.trim().isNotEmpty == true
        ? user.displayName!.trim()
        : (user.email?.split('@').first ?? 'Buyer');
    final orderRef = await _orders.add({
      'buyerUid': user.uid,
      'buyerName': buyerName,
      'sellerUid': item.sellerUid,
      'sellerName': item.sellerName,
      'itemId': item.id,
      'title': item.title,
      'priceUsd': item.priceUsd,
      'status': 'requested',
      if (note.trim().isNotEmpty) 'note': note.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    // Best-effort notification to seller.
    try {
      await _firestore.collection('notifications').add({
        'targetUid': item.sellerUid,
        'actorUid': user.uid,
        'actorName': buyerName,
        'actorUsername': buyerName,
        'actorDisplayName': buyerName,
        'type': 'system',
        'title': 'New order request',
        'body': '$buyerName requested "${item.title}"',
        'previewText': 'requested "${item.title}"',
        'targetPath': '/market?mode=orders',
        'orderId': orderRef.id,
        'itemId': item.id,
        'isRead': false,
        'createdAt': DateTime.now().toIso8601String(),
      });
    } catch (_) {
      // Non-fatal: order succeeded.
    }
  }

  /// Validates and applies a marketplace order status transition.
  /// Mirrors firestore.rules constraints:
  /// - Seller: requested -> accepted | declined; accepted -> completed
  /// - Buyer: requested -> cancelled
  Future<void> updateOrderStatus(MarketOrder order, String newStatus) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in to update an order.');
    }
    final isSeller = order.sellerUid == user.uid;
    final isBuyer = order.buyerUid == user.uid;
    final validSellerTransition =
        isSeller &&
        ((order.status == 'requested' &&
                (newStatus == 'accepted' || newStatus == 'declined')) ||
            (order.status == 'accepted' && newStatus == 'completed'));
    final validBuyerTransition =
        isBuyer && order.status == 'requested' && newStatus == 'cancelled';
    if (!validSellerTransition && !validBuyerTransition) {
      throw StateError('Invalid order status transition.');
    }
    await _orders.doc(order.id).update({
      'status': newStatus,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    // Best-effort notification to counterparty.
    final targetUid = isSeller ? order.buyerUid : order.sellerUid;
    final actorName = user.displayName?.trim().isNotEmpty == true
        ? user.displayName!.trim()
        : (user.email?.split('@').first ?? 'User');
    try {
      await _firestore.collection('notifications').add({
        'targetUid': targetUid,
        'actorUid': user.uid,
        'actorName': actorName,
        'actorUsername': actorName,
        'actorDisplayName': actorName,
        'type': 'system',
        'title': 'Order ${newStatus.toUpperCase()}',
        'body': '"${order.title}" was marked as $newStatus',
        'previewText': '"${order.title}" was marked as $newStatus',
        'targetPath': '/market?mode=orders',
        'orderId': order.id,
        'itemId': order.itemId,
        'isRead': false,
        'createdAt': DateTime.now().toIso8601String(),
      });
    } catch (_) {
      // Non-fatal: status update succeeded.
    }
  }

  /// Reports a marketplace listing to the shared moderation `reports` queue.
  Future<void> reportListing({
    required MarketItem item,
    required String reason,
    String details = '',
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in to report a listing.');
    }
    await _firestore.collection('reports').add({
      'reporterUid': user.uid,
      'targetType': 'market_item',
      'targetId': item.id,
      'targetOwnerUid': item.sellerUid,
      'reason': reason.trim(),
      if (details.trim().isNotEmpty) 'details': details.trim(),
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
