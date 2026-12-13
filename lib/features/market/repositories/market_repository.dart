import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';

final marketRepositoryProvider = Provider<MarketRepository>((ref) {
  return MarketRepository(
    firestore: FirebaseFirestore.instance,
    auth: FirebaseAuth.instance,
  );
});

final marketItemsProvider = StreamProvider.autoDispose
    .family<List<MarketItem>, String?>((ref, category) {
  return ref.watch(marketRepositoryProvider).streamItems(category: category);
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
      'createdAt': Timestamp.fromDate(createdAt),
    };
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

  Stream<List<MarketItem>> streamItems({String? category}) {
    Query<Map<String, dynamic>> query =
        _items.orderBy('createdAt', descending: true).limit(40);
    if (category != null && category.isNotEmpty && category != 'All') {
      query = _items
          .where('category', isEqualTo: category)
          .orderBy('createdAt', descending: true)
          .limit(40);
    }
    return query.snapshots().map(
          (snap) => snap.docs.map(MarketItem.fromFirestore).toList(),
        );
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

    String? imageUrl;
    if (imageBytes != null && imageBytes.isNotEmpty) {
      final result = await MediaStorageService().uploadImageBytes(
        imageBytes,
        folder: 'market/${user.uid}',
        fileName: '${DateTime.now().millisecondsSinceEpoch}_$imageFileName',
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
      title: title.trim(),
      description: description.trim(),
      priceUsd: priceUsd,
      category: category,
      imageUrl: imageUrl,
      createdAt: DateTime.now(),
    );

    await docRef.set(item.toMap());
    return item;
  }

  Future<void> placeOrder(MarketItem item) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in to place an order.');
    }
    await _orders.add({
      'buyerUid': user.uid,
      'sellerUid': item.sellerUid,
      'itemId': item.id,
      'title': item.title,
      'priceUsd': item.priceUsd,
      'status': 'requested',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
