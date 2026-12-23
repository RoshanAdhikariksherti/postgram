import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/features/shop/models/shop_models.dart';
import 'package:postgram/features/shop/providers/shop_commerce_providers.dart';
import 'package:postgram/features/shop/repositories/shop_repository.dart';
import 'package:postgram/features/shop/services/geo_service.dart';

void main() {
  group('GeoService', () {
    test('encodes deterministic geohash with requested precision', () {
      final hash7 = GeoService.encode(27.7172, 85.3240, precision: 7);
      final hash5 = GeoService.encode(27.7172, 85.3240, precision: 5);
      expect(hash7.length, 7);
      expect(hash5.length, 5);
      expect(hash7.startsWith(hash5), isTrue);
    });

    test('calculates Haversine distance accurately', () {
      final samePoint = GeoService.distanceKm(27.7172, 85.3240, 27.7172, 85.3240);
      expect(samePoint, closeTo(0.0, 0.001));

      // Kathmandu to Pokhara is ~143 km straight-line.
      final ktmToPkr = GeoService.distanceKm(27.7172, 85.3240, 28.2096, 83.9856);
      expect(ktmToPkr, greaterThan(130));
      expect(ktmToPkr, lessThan(160));
    });

    test('formats distances for display', () {
      expect(GeoService.formatDistance(0.45), '450 m');
      expect(GeoService.formatDistance(2.34), '2.3 km');
      expect(GeoService.formatDistance(18.7), '19 km');
    });

    test('prefixBounds returns lexicographic start/end range', () {
      final bounds = GeoService.prefixBounds(27.7172, 85.3240, 15.0);
      expect(bounds.start.length, 5);
      expect(bounds.end.startsWith(bounds.start), isTrue);
      expect(bounds.end.compareTo(bounds.start) > 0, isTrue);
    });
  });

  group('Shop models & helpers', () {
    test('normalizeHandle strips @, whitespace, and invalid chars', () {
      final repo = ShopRepository();
      expect(repo.normalizeHandle('  @Urban.Studio! '), 'urban.studio');
      expect(repo.normalizeHandle('My_Shop-2026'), 'my_shop-2026');
    });

    test('Shop status and type getters behave correctly', () {
      final shop = Shop(
        id: 's1',
        ownerUid: 'u1',
        name: 'Coffee Corner',
        handle: 'coffee.corner',
        type: 'physical',
        category: 'Food & Drink',
        status: 'closed',
        createdAt: DateTime(2026, 1, 1),
      );
      expect(shop.isPhysical, isTrue);
      expect(shop.isClosed, isTrue);
      expect(shop.isActive, isFalse);
      final reopened = shop.copyWith(status: 'active', distanceKm: 1.5);
      expect(reopened.isActive, isTrue);
      expect(reopened.distanceKm, 1.5);
    });

    test('ShopProduct pricing and stock helpers behave correctly', () {
      final prod = ShopProduct(
        id: 'p1',
        shopId: 's1',
        ownerUid: 'u1',
        shopName: 'Coffee Corner',
        shopHandle: 'coffee.corner',
        shopType: 'physical',
        globalCategory: 'Food & Drink',
        title: 'Roast Beans',
        priceUsd: 20.0,
        discountPriceUsd: 15.0,
        stock: 2,
        lowStockThreshold: 3,
        createdAt: DateTime(2026, 1, 1),
      );
      expect(prod.hasDiscount, isTrue);
      expect(prod.effectivePriceUsd, 15.0);
      expect(prod.isLowStock, isTrue);
      expect(prod.isOutOfStock, isFalse);

      final out = ShopProduct(
        id: 'p2',
        shopId: 's1',
        ownerUid: 'u1',
        shopName: 'Coffee Corner',
        shopHandle: 'coffee.corner',
        shopType: 'physical',
        globalCategory: 'Food & Drink',
        title: 'Sold Mug',
        priceUsd: 12.0,
        stock: 0,
        createdAt: DateTime(2026, 1, 1),
      );
      expect(out.isOutOfStock, isTrue);
      expect(out.isLowStock, isFalse);
      expect(out.effectivePriceUsd, 12.0);
    });

    test('ShopRankingConfig defaults are sensible', () {
      const cfg = ShopRankingConfig();
      expect(cfg.followedWeight, greaterThan(cfg.nearbyWeight));
      expect(cfg.nearbyWeight, greaterThan(cfg.trendingWeight));
      expect(cfg.radiusRingsKm, isNotEmpty);
      expect(cfg.pageSize, greaterThan(0));
    });
  });

  group('ShopCartNotifier', () {
    final prod = ShopProduct(
      id: 'p1',
      shopId: 's1',
      ownerUid: 'u1',
      shopName: 'Demo Shop',
      shopHandle: 'demo',
      shopType: 'digital',
      globalCategory: 'Digital',
      title: 'UI Kit',
      priceUsd: 25.0,
      discountPriceUsd: 20.0,
      stock: 5,
      createdAt: DateTime(2026, 1, 1),
    );

    test('adds, merges quantities, updates, and clears items', () {
      final cart = ShopCartNotifier((id) async => null);
      cart.addItem(prod, qty: 2);
      expect(cart.state.length, 1);
      expect(cart.state.first.quantity, 2);
      expect(cart.state.first.lineTotalUsd, 40.0);

      cart.addItem(prod, qty: 1);
      expect(cart.state.first.quantity, 3);

      const pro = ProductVariant(name: 'Pro License', priceUsd: 50.0, stock: 5);
      cart.addItem(prod, variant: pro, qty: 1);
      expect(cart.state.length, 2);
      expect(cart.state.last.lineTotalUsd, 50.0);

      cart.updateQty(cart.state.first.key, 0);
      expect(cart.state.length, 1);

      cart.clear();
      expect(cart.state, isEmpty);
    });
  });
}
