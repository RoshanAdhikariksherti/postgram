import 'dart:convert' show jsonDecode, jsonEncode;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/shop/models/shop_models.dart';
import 'package:postgram/features/shop/providers/shop_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Single item in the buyer's shopping cart (Shopify / Daraz style).
class CartItem {
  const CartItem({
    required this.product,
    this.variant,
    this.quantity = 1,
  });

  final ShopProduct product;
  final ProductVariant? variant;
  final int quantity;

  String get key => '${product.id}__${variant?.name ?? ''}';
  double get unitPriceUsd => variant?.priceUsd ?? product.effectivePriceUsd;
  double get lineTotalUsd => unitPriceUsd * quantity;

  CartItem copyWith({int? quantity}) => CartItem(
        product: product,
        variant: variant,
        quantity: quantity ?? this.quantity,
      );
}

/// Persistent shopping cart.
///
/// Items are stored as lightweight references (productId + variant + qty) in
/// SharedPreferences and rehydrated from Firestore on launch, so the cart
/// survives restarts and always reflects current price/stock. Deleted or
/// out-of-stock products are dropped automatically.
class ShopCartNotifier extends StateNotifier<List<CartItem>> {
  ShopCartNotifier(this._hydrateProduct) : super(const <CartItem>[]) {
    _load();
  }

  final Future<ShopProduct?> Function(String id) _hydrateProduct;
  static const _prefsKey = 'postgram_shop_cart_v1';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final restored = <CartItem>[];
      for (final entry in raw) {
        final map = _decode(entry);
        if (map == null) continue;
        final pid = map['productId']?.toString() ?? '';
        final variantName = map['variantName']?.toString() ?? '';
        final qty = (map['quantity'] as num?)?.toInt() ?? 1;
        if (pid.isEmpty) continue;
        final product = await _hydrateProduct(pid);
        if (product == null || product.isOutOfStock) continue;
        ProductVariant? variant;
        if (variantName.isNotEmpty) {
          for (final v in product.variants) {
            if (v.name == variantName) {
              variant = v;
              break;
            }
          }
        }
        restored.add(
          CartItem(
            product: product,
            variant: variant,
            quantity: qty.clamp(1, 99),
          ),
        );
      }
      if (restored.isNotEmpty) state = restored;
      // Prune persisted entries that no longer resolve.
      await _persist();
    } catch (_) {
      // Ignore storage errors (e.g. in tests).
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = state
          .map((e) => jsonEncode(<String, dynamic>{
                'productId': e.product.id,
                'variantName': e.variant?.name ?? '',
                'quantity': e.quantity,
              }))
          .toList();
      await prefs.setStringList(_prefsKey, encoded);
    } catch (_) {
      // Non-fatal persistence error.
    }
  }

  Map<String, dynamic>? _decode(String value) {
    try {
      final decoded = jsonDecode(value);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  void addItem(ShopProduct product, {ProductVariant? variant, int qty = 1}) {
    final key = '${product.id}__${variant?.name ?? ''}';
    final idx = state.indexWhere((e) => e.key == key);
    if (idx >= 0) {
      final existing = state[idx];
      final nextQty =
          (existing.quantity + qty).clamp(1, product.stock > 0 ? product.stock : 99);
      state = [
        for (var i = 0; i < state.length; i++)
          if (i == idx) existing.copyWith(quantity: nextQty) else state[i],
      ];
    } else {
      state = [
        ...state,
        CartItem(product: product, variant: variant, quantity: qty),
      ];
    }
    _persist();
  }

  void updateQty(String key, int qty) {
    if (qty <= 0) {
      removeItem(key);
      return;
    }
    state = [
      for (final item in state)
        if (item.key == key) item.copyWith(quantity: qty) else item,
    ];
    _persist();
  }

  void removeItem(String key) {
    state = state.where((e) => e.key != key).toList();
    _persist();
  }

  void clear() {
    state = const <CartItem>[];
    _persist();
  }
}

final shopCartProvider =
    StateNotifierProvider<ShopCartNotifier, List<CartItem>>((ref) {
  return ShopCartNotifier(ref.watch(shopProductRepositoryProvider).getProductById);
});

final shopCartCountProvider = Provider<int>((ref) {
  return ref.watch(shopCartProvider).fold(0, (sum, e) => sum + e.quantity);
});

final shopCartSubtotalProvider = Provider<double>((ref) {
  return ref.watch(shopCartProvider).fold(0.0, (sum, e) => sum + e.lineTotalUsd);
});

/// Persistent Wishlist / Saved product IDs backed by SharedPreferences.
class ShopWishlistNotifier extends StateNotifier<Set<String>> {
  ShopWishlistNotifier() : super(const <String>{}) {
    _load();
  }

  static const _prefsKey = 'postgram_shop_wishlist_ids';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_prefsKey) ?? const <String>[];
      state = list.toSet();
    } catch (_) {
      // Ignore storage errors in tests.
    }
  }

  Future<void> toggle(String productId) async {
    final next = Set<String>.from(state);
    if (!next.add(productId)) {
      next.remove(productId);
    }
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsKey, next.toList());
    } catch (_) {
      // Non-fatal persistence error.
    }
  }
}

final shopWishlistProvider =
    StateNotifierProvider<ShopWishlistNotifier, Set<String>>(
  (ref) => ShopWishlistNotifier(),
);
