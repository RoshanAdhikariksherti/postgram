import 'package:cloud_firestore/cloud_firestore.dart';

/// Platform-wide categories used for cross-shop discovery and filtering.
const kShopGlobalCategories = <String>[
  'Digital',
  'Fashion',
  'Electronics',
  'Food & Drink',
  'Home',
  'Beauty',
  'Presets',
  'Templates',
  'Merch',
  'Services',
  'Other',
];

DateTime _readTimestamp(Object? raw) {
  if (raw is Timestamp) return raw.toDate();
  if (raw is DateTime) return raw;
  return DateTime.now();
}

double? _readDouble(Object? raw) {
  if (raw is num) return raw.toDouble();
  return null;
}

int _readInt(Object? raw, {int fallback = 0}) {
  if (raw is num) return raw.toInt();
  return fallback;
}

List<String> _readStringList(Object? raw) {
  if (raw is Iterable) {
    return raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
  }
  return const <String>[];
}

/// Configurable ranking weights for the 4-tier Shop & Product feed engine.
class ShopRankingConfig {
  const ShopRankingConfig({
    this.followedWeight = 100.0,
    this.nearbyWeight = 60.0,
    this.trendingWeight = 30.0,
    this.boostMultiplier = 1.25,
    this.recencyDecayDays = 14.0,
    this.radiusRingsKm = const [5.0, 15.0, 50.0, 150.0],
    this.pageSize = 20,
    this.shuffleJitter = 0.25,
  });

  final double followedWeight;
  final double nearbyWeight;
  final double trendingWeight;
  final double boostMultiplier;
  final double recencyDecayDays;
  final List<double> radiusRingsKm;
  final int pageSize;
  final double shuffleJitter;
}

/// Shop entity — independent from `users/{uid}`. A user may own multiple shops.
class Shop {
  const Shop({
    required this.id,
    required this.ownerUid,
    required this.name,
    required this.handle,
    required this.type,
    required this.category,
    this.description = '',
    this.logoUrl,
    this.coverUrl,
    this.status = 'active',
    this.isVerified = false,
    this.verificationRequested = false,
    this.isBoosted = false,
    this.address = '',
    this.lat,
    this.lng,
    this.geohash,
    this.openingHours = '',
    this.contactPhone = '',
    this.contactEmail = '',
    this.website = '',
    this.socialLinks = const <String, String>{},
    this.policies = '',
    this.followerCount = 0,
    this.productCount = 0,
    this.ratingAvg = 0.0,
    this.ratingCount = 0,
    this.viewCount = 0,
    this.clickCount = 0,
    required this.createdAt,
    this.distanceKm,
  });

  final String id;
  final String ownerUid;
  final String name;
  final String handle;

  /// Either `'digital'` or `'physical'`.
  final String type;
  final String category;
  final String description;
  final String? logoUrl;
  final String? coverUrl;

  /// `'active'`, `'closed'`, `'deactivated'`, or `'suspended'`.
  final String status;
  final bool isVerified;
  final bool verificationRequested;
  final bool isBoosted;
  final String address;
  final double? lat;
  final double? lng;
  final String? geohash;
  final String openingHours;
  final String contactPhone;
  final String contactEmail;
  final String website;
  final Map<String, String> socialLinks;
  final String policies;
  final int followerCount;
  final int productCount;
  final double ratingAvg;
  final int ratingCount;
  final int viewCount;
  final int clickCount;
  final DateTime createdAt;

  /// Computed client-side when user location is available.
  final double? distanceKm;

  bool get isPhysical => type == 'physical';
  bool get isActive => status == 'active';
  bool get isClosed => status == 'closed';
  bool get isSuspended => status == 'suspended';

  Shop copyWith({double? distanceKm, String? status, bool? isVerified}) {
    return Shop(
      id: id,
      ownerUid: ownerUid,
      name: name,
      handle: handle,
      type: type,
      category: category,
      description: description,
      logoUrl: logoUrl,
      coverUrl: coverUrl,
      status: status ?? this.status,
      isVerified: isVerified ?? this.isVerified,
      verificationRequested: verificationRequested,
      isBoosted: isBoosted,
      address: address,
      lat: lat,
      lng: lng,
      geohash: geohash,
      openingHours: openingHours,
      contactPhone: contactPhone,
      contactEmail: contactEmail,
      website: website,
      socialLinks: socialLinks,
      policies: policies,
      followerCount: followerCount,
      productCount: productCount,
      ratingAvg: ratingAvg,
      ratingCount: ratingCount,
      viewCount: viewCount,
      clickCount: clickCount,
      createdAt: createdAt,
      distanceKm: distanceKm ?? this.distanceKm,
    );
  }

  factory Shop.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawSocial = data['socialLinks'];
    final social = <String, String>{};
    if (rawSocial is Map) {
      rawSocial.forEach((k, v) {
        final key = k.toString().trim();
        final val = v.toString().trim();
        if (key.isNotEmpty && val.isNotEmpty) social[key] = val;
      });
    }
    return Shop(
      id: doc.id,
      ownerUid: (data['ownerUid'] ?? '').toString(),
      name: (data['name'] ?? '').toString(),
      handle: (data['handle'] ?? '').toString(),
      type: (data['type'] ?? 'digital').toString(),
      category: (data['category'] ?? 'Digital').toString(),
      description: (data['description'] ?? '').toString(),
      logoUrl: data['logoUrl']?.toString(),
      coverUrl: data['coverUrl']?.toString(),
      status: (data['status'] ?? 'active').toString(),
      isVerified: data['isVerified'] == true,
      verificationRequested: data['verificationRequested'] == true,
      isBoosted: data['isBoosted'] == true,
      address: (data['address'] ?? '').toString(),
      lat: _readDouble(data['lat']),
      lng: _readDouble(data['lng']),
      geohash: data['geohash']?.toString(),
      openingHours: (data['openingHours'] ?? '').toString(),
      contactPhone: (data['contactPhone'] ?? '').toString(),
      contactEmail: (data['contactEmail'] ?? '').toString(),
      website: (data['website'] ?? '').toString(),
      socialLinks: social,
      policies: (data['policies'] ?? '').toString(),
      followerCount: _readInt(data['followerCount']),
      productCount: _readInt(data['productCount']),
      ratingAvg: _readDouble(data['ratingAvg']) ?? 0.0,
      ratingCount: _readInt(data['ratingCount']),
      viewCount: _readInt(data['viewCount']),
      clickCount: _readInt(data['clickCount']),
      createdAt: _readTimestamp(data['createdAt']),
    );
  }
}

class ShopCategory {
  const ShopCategory({
    required this.id,
    required this.shopId,
    required this.name,
    this.sortOrder = 0,
    this.isActive = true,
    this.productCount = 0,
    required this.createdAt,
  });

  final String id;
  final String shopId;
  final String name;
  final int sortOrder;
  final bool isActive;
  final int productCount;
  final DateTime createdAt;

  factory ShopCategory.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return ShopCategory(
      id: doc.id,
      shopId: (data['shopId'] ?? '').toString(),
      name: (data['name'] ?? '').toString(),
      sortOrder: _readInt(data['sortOrder']),
      isActive: data['isActive'] != false,
      productCount: _readInt(data['productCount']),
      createdAt: _readTimestamp(data['createdAt']),
    );
  }
}

class ProductVariant {
  const ProductVariant({
    required this.name,
    required this.priceUsd,
    required this.stock,
  });

  final String name;
  final double priceUsd;
  final int stock;

  factory ProductVariant.fromMap(Map<String, dynamic> map) {
    return ProductVariant(
      name: (map['name'] ?? '').toString(),
      priceUsd: _readDouble(map['priceUsd']) ?? 0.0,
      stock: _readInt(map['stock']),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'priceUsd': priceUsd,
        'stock': stock,
      };
}

class ShopProduct {
  const ShopProduct({
    required this.id,
    required this.shopId,
    required this.ownerUid,
    required this.shopName,
    required this.shopHandle,
    required this.shopType,
    this.shopCategoryId,
    required this.globalCategory,
    required this.title,
    this.description = '',
    required this.priceUsd,
    this.discountPriceUsd,
    this.stock = 1,
    this.lowStockThreshold = 3,
    this.sku = '',
    this.tags = const <String>[],
    this.imageUrls = const <String>[],
    this.videoUrl,
    this.variants = const <ProductVariant>[],
    this.status = 'published',
    this.isFeatured = false,
    this.isBoosted = false,
    this.lat,
    this.lng,
    this.geohash,
    this.viewCount = 0,
    this.clickCount = 0,
    this.orderCount = 0,
    required this.createdAt,
    this.distanceKm,
  });

  final String id;
  final String shopId;
  final String ownerUid;
  final String shopName;
  final String shopHandle;
  final String shopType;
  final String? shopCategoryId;
  final String globalCategory;
  final String title;
  final String description;
  final double priceUsd;
  final double? discountPriceUsd;
  final int stock;
  final int lowStockThreshold;
  final String sku;
  final List<String> tags;
  final List<String> imageUrls;
  final String? videoUrl;
  final List<ProductVariant> variants;

  /// `'published'`, `'draft'`, or `'archived'`.
  final String status;
  final bool isFeatured;
  final bool isBoosted;
  final double? lat;
  final double? lng;
  final String? geohash;
  final int viewCount;
  final int clickCount;
  final int orderCount;
  final DateTime createdAt;
  final double? distanceKm;

  double get effectivePriceUsd =>
      (discountPriceUsd != null &&
              discountPriceUsd! >= 0 &&
              discountPriceUsd! < priceUsd)
          ? discountPriceUsd!
          : priceUsd;

  bool get hasDiscount =>
      discountPriceUsd != null &&
      discountPriceUsd! >= 0 &&
      discountPriceUsd! < priceUsd;

  bool get isOutOfStock => stock <= 0;
  bool get isLowStock => stock > 0 && stock <= lowStockThreshold;
  String? get coverImageUrl => imageUrls.isNotEmpty ? imageUrls.first : null;

  ShopProduct copyWith({double? distanceKm}) {
    return ShopProduct(
      id: id,
      shopId: shopId,
      ownerUid: ownerUid,
      shopName: shopName,
      shopHandle: shopHandle,
      shopType: shopType,
      shopCategoryId: shopCategoryId,
      globalCategory: globalCategory,
      title: title,
      description: description,
      priceUsd: priceUsd,
      discountPriceUsd: discountPriceUsd,
      stock: stock,
      lowStockThreshold: lowStockThreshold,
      sku: sku,
      tags: tags,
      imageUrls: imageUrls,
      videoUrl: videoUrl,
      variants: variants,
      status: status,
      isFeatured: isFeatured,
      isBoosted: isBoosted,
      lat: lat,
      lng: lng,
      geohash: geohash,
      viewCount: viewCount,
      clickCount: clickCount,
      orderCount: orderCount,
      createdAt: createdAt,
      distanceKm: distanceKm ?? this.distanceKm,
    );
  }

  factory ShopProduct.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawVariants = data['variants'];
    final variants = <ProductVariant>[];
    if (rawVariants is Iterable) {
      for (final v in rawVariants) {
        if (v is Map) {
          variants.add(ProductVariant.fromMap(Map<String, dynamic>.from(v)));
        }
      }
    }
    return ShopProduct(
      id: doc.id,
      shopId: (data['shopId'] ?? '').toString(),
      ownerUid: (data['ownerUid'] ?? '').toString(),
      shopName: (data['shopName'] ?? 'Shop').toString(),
      shopHandle: (data['shopHandle'] ?? '').toString(),
      shopType: (data['shopType'] ?? 'digital').toString(),
      shopCategoryId: data['shopCategoryId']?.toString(),
      globalCategory: (data['globalCategory'] ?? 'Digital').toString(),
      title: (data['title'] ?? '').toString(),
      description: (data['description'] ?? '').toString(),
      priceUsd: _readDouble(data['priceUsd']) ?? 0.0,
      discountPriceUsd: _readDouble(data['discountPriceUsd']),
      stock: _readInt(data['stock'], fallback: 1),
      lowStockThreshold: _readInt(data['lowStockThreshold'], fallback: 3),
      sku: (data['sku'] ?? '').toString(),
      tags: _readStringList(data['tags']),
      imageUrls: _readStringList(data['imageUrls']),
      videoUrl: data['videoUrl']?.toString(),
      variants: variants,
      status: (data['status'] ?? 'published').toString(),
      isFeatured: data['isFeatured'] == true,
      isBoosted: data['isBoosted'] == true,
      lat: _readDouble(data['lat']),
      lng: _readDouble(data['lng']),
      geohash: data['geohash']?.toString(),
      viewCount: _readInt(data['viewCount']),
      clickCount: _readInt(data['clickCount']),
      orderCount: _readInt(data['orderCount']),
      createdAt: _readTimestamp(data['createdAt']),
    );
  }
}

class ShopStaffMember {
  const ShopStaffMember({
    required this.id,
    required this.shopId,
    required this.userId,
    required this.role,
    required this.displayName,
    required this.addedBy,
    required this.createdAt,
  });

  final String id;
  final String shopId;
  final String userId;

  /// `'owner'`, `'manager'`, or `'editor'`.
  final String role;
  final String displayName;
  final String addedBy;
  final DateTime createdAt;

  factory ShopStaffMember.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return ShopStaffMember(
      id: doc.id,
      shopId: (data['shopId'] ?? '').toString(),
      userId: (data['userId'] ?? '').toString(),
      role: (data['role'] ?? 'editor').toString(),
      displayName: (data['displayName'] ?? 'Member').toString(),
      addedBy: (data['addedBy'] ?? '').toString(),
      createdAt: _readTimestamp(data['createdAt']),
    );
  }
}

class ShopReview {
  const ShopReview({
    required this.id,
    required this.shopId,
    this.productId,
    required this.authorUid,
    required this.authorName,
    required this.rating,
    this.comment = '',
    required this.createdAt,
  });

  final String id;
  final String shopId;
  final String? productId;
  final String authorUid;
  final String authorName;
  final int rating;
  final String comment;
  final DateTime createdAt;

  factory ShopReview.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return ShopReview(
      id: doc.id,
      shopId: (data['shopId'] ?? '').toString(),
      productId: data['productId']?.toString(),
      authorUid: (data['authorUid'] ?? '').toString(),
      authorName: (data['authorName'] ?? 'Customer').toString(),
      rating: _readInt(data['rating'], fallback: 5).clamp(1, 5),
      comment: (data['comment'] ?? '').toString(),
      createdAt: _readTimestamp(data['createdAt']),
    );
  }
}

class ShopPromotion {
  const ShopPromotion({
    required this.id,
    required this.shopId,
    required this.type,
    required this.title,
    this.code = '',
    this.discountPercent = 0,
    this.imageUrl,
    this.description = '',
    this.isActive = true,
    this.expiresAt,
    required this.createdAt,
  });

  final String id;
  final String shopId;

  /// `'coupon'`, `'banner'`, `'announcement'`, `'story'`, or `'boost'`.
  final String type;
  final String title;
  final String code;
  final int discountPercent;
  final String? imageUrl;
  final String description;
  final bool isActive;
  final DateTime? expiresAt;
  final DateTime createdAt;

  factory ShopPromotion.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawExp = data['expiresAt'];
    return ShopPromotion(
      id: doc.id,
      shopId: (data['shopId'] ?? '').toString(),
      type: (data['type'] ?? 'announcement').toString(),
      title: (data['title'] ?? '').toString(),
      code: (data['code'] ?? '').toString(),
      discountPercent: _readInt(data['discountPercent']),
      imageUrl: data['imageUrl']?.toString(),
      description: (data['description'] ?? '').toString(),
      isActive: data['isActive'] != false,
      expiresAt: rawExp is Timestamp ? rawExp.toDate() : null,
      createdAt: _readTimestamp(data['createdAt']),
    );
  }
}

class ShopPost {
  const ShopPost({
    required this.id,
    required this.shopId,
    required this.authorUid,
    required this.shopName,
    this.shopLogoUrl,
    required this.caption,
    this.imageUrl,
    required this.createdAt,
  });

  final String id;
  final String shopId;
  final String authorUid;
  final String shopName;
  final String? shopLogoUrl;
  final String caption;
  final String? imageUrl;
  final DateTime createdAt;

  factory ShopPost.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return ShopPost(
      id: doc.id,
      shopId: (data['shopId'] ?? '').toString(),
      authorUid: (data['authorUid'] ?? '').toString(),
      shopName: (data['shopName'] ?? 'Shop').toString(),
      shopLogoUrl: data['shopLogoUrl']?.toString(),
      caption: (data['caption'] ?? '').toString(),
      imageUrl: data['imageUrl']?.toString(),
      createdAt: _readTimestamp(data['createdAt']),
    );
  }
}

class ShopOrderHistoryEntry {
  const ShopOrderHistoryEntry({
    required this.status,
    required this.byUid,
    required this.at,
  });

  final String status;
  final String byUid;
  final DateTime at;

  factory ShopOrderHistoryEntry.fromMap(Map<String, dynamic> map) {
    return ShopOrderHistoryEntry(
      status: (map['status'] ?? '').toString(),
      byUid: (map['byUid'] ?? '').toString(),
      at: _readTimestamp(map['at']),
    );
  }

  Map<String, dynamic> toMap() => {
        'status': status,
        'byUid': byUid,
        'at': Timestamp.fromDate(at),
      };
}

class ShopOrder {
  const ShopOrder({
    required this.id,
    required this.shopId,
    required this.sellerUid,
    required this.buyerUid,
    required this.buyerName,
    required this.productId,
    required this.productTitle,
    this.variantName = '',
    this.quantity = 1,
    required this.unitPriceUsd,
    required this.totalUsd,
    required this.status,
    this.note = '',
    this.history = const <ShopOrderHistoryEntry>[],
    required this.createdAt,
  });

  final String id;
  final String shopId;
  final String sellerUid;
  final String buyerUid;
  final String buyerName;
  final String productId;
  final String productTitle;
  final String variantName;
  final int quantity;
  final double unitPriceUsd;
  final double totalUsd;
  final String status;
  final String note;
  final List<ShopOrderHistoryEntry> history;
  final DateTime createdAt;

  factory ShopOrder.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawHistory = data['history'];
    final history = <ShopOrderHistoryEntry>[];
    if (rawHistory is Iterable) {
      for (final h in rawHistory) {
        if (h is Map) {
          history.add(
            ShopOrderHistoryEntry.fromMap(Map<String, dynamic>.from(h)),
          );
        }
      }
    }
    return ShopOrder(
      id: doc.id,
      shopId: (data['shopId'] ?? '').toString(),
      sellerUid: (data['sellerUid'] ?? '').toString(),
      buyerUid: (data['buyerUid'] ?? '').toString(),
      buyerName: (data['buyerName'] ?? 'Buyer').toString(),
      productId: (data['productId'] ?? '').toString(),
      productTitle: (data['productTitle'] ?? 'Product').toString(),
      variantName: (data['variantName'] ?? '').toString(),
      quantity: _readInt(data['quantity'], fallback: 1),
      unitPriceUsd: _readDouble(data['unitPriceUsd']) ?? 0.0,
      totalUsd: _readDouble(data['totalUsd']) ?? 0.0,
      status: (data['status'] ?? 'requested').toString(),
      note: (data['note'] ?? '').toString(),
      history: history,
      createdAt: _readTimestamp(data['createdAt']),
    );
  }
}

class ShopActivityEntry {
  const ShopActivityEntry({
    required this.id,
    required this.shopId,
    required this.actorUid,
    required this.action,
    required this.summary,
    required this.createdAt,
  });

  final String id;
  final String shopId;
  final String actorUid;
  final String action;
  final String summary;
  final DateTime createdAt;

  factory ShopActivityEntry.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return ShopActivityEntry(
      id: doc.id,
      shopId: (data['shopId'] ?? '').toString(),
      actorUid: (data['actorUid'] ?? '').toString(),
      action: (data['action'] ?? '').toString(),
      summary: (data['summary'] ?? '').toString(),
      createdAt: _readTimestamp(data['createdAt']),
    );
  }
}

class ShopDailyAnalytics {
  const ShopDailyAnalytics({
    required this.date,
    this.views = 0,
    this.clicks = 0,
    this.orders = 0,
    this.revenueUsd = 0.0,
    this.newFollowers = 0,
  });

  final String date;
  final int views;
  final int clicks;
  final int orders;
  final double revenueUsd;
  final int newFollowers;

  factory ShopDailyAnalytics.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return ShopDailyAnalytics(
      date: (data['date'] ?? doc.id).toString(),
      views: _readInt(data['views']),
      clicks: _readInt(data['clicks']),
      orders: _readInt(data['orders']),
      revenueUsd: _readDouble(data['revenueUsd']) ?? 0.0,
      newFollowers: _readInt(data['newFollowers']),
    );
  }
}
