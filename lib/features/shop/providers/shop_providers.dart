import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/shop/models/shop_models.dart';
import 'package:postgram/features/shop/repositories/shop_feed_repository.dart';
import 'package:postgram/features/shop/repositories/shop_order_repository.dart';
import 'package:postgram/features/shop/repositories/shop_product_repository.dart';
import 'package:postgram/features/shop/repositories/shop_repository.dart';
import 'package:postgram/features/shop/services/geo_service.dart';

final _shopAuthUserProvider = StreamProvider<User?>((ref) {
  try {
    return FirebaseAuth.instance.authStateChanges();
  } catch (_) {
    return const Stream<User?>.empty();
  }
});

final shopCurrentUidProvider = Provider<String>((ref) {
  final asyncUser = ref.watch(_shopAuthUserProvider);
  final uid = asyncUser.valueOrNull?.uid;
  if (uid != null) return uid;
  try {
    return FirebaseAuth.instance.currentUser?.uid ?? '';
  } catch (_) {
    return '';
  }
});

/// Optional user geolocation for Nearby ranking & distance badges.
final userGeoLocationProvider = StateProvider<UserGeoLocation?>((ref) => null);

/// Currently selected acting Shop ID (`null` means acting as Personal User).
final activeShopIdProvider = StateProvider<String?>((ref) => null);

final shopRankingConfigProvider = Provider<ShopRankingConfig>(
  (ref) => const ShopRankingConfig(),
);

final shopRepositoryProvider = Provider<ShopRepository>(
  (ref) => ShopRepository(),
);

final shopProductRepositoryProvider = Provider<ShopProductRepository>(
  (ref) => ShopProductRepository(),
);

final shopFeedRepositoryProvider = Provider<ShopFeedRepository>(
  (ref) => ShopFeedRepository(config: ref.watch(shopRankingConfigProvider)),
);

final shopOrderRepositoryProvider = Provider<ShopOrderRepository>(
  (ref) => ShopOrderRepository(),
);

final myShopsProvider = StreamProvider.autoDispose<List<Shop>>((ref) {
  final uid = ref.watch(shopCurrentUidProvider);
  return ref.watch(shopRepositoryProvider).streamMyShops(uid: uid);
});

final shopDetailProvider = StreamProvider.autoDispose.family<Shop?, String>(
  (ref, shopId) => ref.watch(shopRepositoryProvider).streamShop(shopId),
);

final shopIsFollowingProvider = StreamProvider.autoDispose.family<bool, String>(
  (ref, shopId) => ref.watch(shopRepositoryProvider).streamIsFollowing(shopId),
);

final shopCategoriesProvider =
    StreamProvider.autoDispose.family<List<ShopCategory>, String>(
  (ref, shopId) =>
      ref.watch(shopProductRepositoryProvider).streamCategories(shopId),
);

final shopProductsProvider = StreamProvider.autoDispose
    .family<List<ShopProduct>, ({String shopId, bool publishedOnly})>(
  (ref, args) => ref
      .watch(shopProductRepositoryProvider)
      .streamShopProducts(args.shopId, publishedOnly: args.publishedOnly),
);

final shopProductDetailProvider =
    StreamProvider.autoDispose.family<ShopProduct?, String>(
  (ref, productId) =>
      ref.watch(shopProductRepositoryProvider).streamProduct(productId),
);

final shopPostsProvider =
    StreamProvider.autoDispose.family<List<ShopPost>, String>(
  (ref, shopId) =>
      ref.watch(shopProductRepositoryProvider).streamShopPosts(shopId),
);

final shopOrdersProvider =
    StreamProvider.autoDispose.family<List<ShopOrder>, String>(
  (ref, shopId) =>
      ref.watch(shopOrderRepositoryProvider).streamShopOrders(shopId),
);

final myShopOrdersProvider =
    StreamProvider.autoDispose<List<ShopOrder>>((ref) {
  return ref.watch(shopOrderRepositoryProvider).streamBuyerOrders();
});

final shopReviewsProvider =
    StreamProvider.autoDispose.family<List<ShopReview>, String>(
  (ref, shopId) => ref.watch(shopOrderRepositoryProvider).streamReviews(shopId),
);

final shopPromotionsProvider = StreamProvider.autoDispose
    .family<List<ShopPromotion>, ({String shopId, bool activeOnly})>(
  (ref, args) => ref
      .watch(shopOrderRepositoryProvider)
      .streamPromotions(args.shopId, activeOnly: args.activeOnly),
);

final shopStaffProvider =
    StreamProvider.autoDispose.family<List<ShopStaffMember>, String>(
  (ref, shopId) => ref.watch(shopOrderRepositoryProvider).streamStaff(shopId),
);

final shopDailyAnalyticsProvider =
    StreamProvider.autoDispose.family<List<ShopDailyAnalytics>, String>(
  (ref, shopId) =>
      ref.watch(shopOrderRepositoryProvider).streamDailyAnalytics(shopId),
);

final shopActivityLogProvider =
    StreamProvider.autoDispose.family<List<ShopActivityEntry>, String>(
  (ref, shopId) =>
      ref.watch(shopOrderRepositoryProvider).streamActivityLog(shopId),
);
