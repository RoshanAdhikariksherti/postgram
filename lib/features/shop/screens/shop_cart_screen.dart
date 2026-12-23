import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/effects/depth_surface.dart';
import 'package:postgram/core/effects/feedback_effects.dart';
import 'package:postgram/core/effects/progressive_image.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/shop/providers/shop_commerce_providers.dart';
import 'package:postgram/features/shop/providers/shop_providers.dart';

class ShopCartScreen extends ConsumerStatefulWidget {
  const ShopCartScreen({super.key});

  @override
  ConsumerState<ShopCartScreen> createState() => _ShopCartScreenState();
}

class _ShopCartScreenState extends ConsumerState<ShopCartScreen> {
  final _couponCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String? _appliedCode;
  int _discountPercent = 0;
  bool _checkingCoupon = false;
  bool _checkingOut = false;

  @override
  void dispose() {
    _couponCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _applyCoupon(List<CartItem> items) async {
    final code = _couponCtrl.text.trim().toUpperCase();
    if (code.isEmpty || items.isEmpty) return;
    setState(() => _checkingCoupon = true);
    try {
      final shopIds = items.map((e) => e.product.shopId).toSet();
      final foundPct = await ref
          .read(shopOrderRepositoryProvider)
          .validateCoupon(code: code, shopIds: shopIds);
      if (!mounted) return;
      if (foundPct > 0) {
        setState(() {
          _appliedCode = code;
          _discountPercent = foundPct;
        });
        AnimatedToast.show(context,
            message: 'Coupon $code applied ($foundPct% off)!',
            tone: ToastTone.success);
      } else {
        setState(() {
          _appliedCode = null;
          _discountPercent = 0;
        });
        AnimatedToast.show(context,
            message: 'Invalid or expired coupon code.',
            tone: ToastTone.error);
      }
    } catch (e) {
      if (!mounted) return;
      AnimatedToast.show(context,
          message: 'Could not verify coupon: $e', tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _checkingCoupon = false);
    }
  }

  Future<void> _checkout(List<CartItem> items) async {
    if (_checkingOut || items.isEmpty) return;
    final uid = ref.read(shopCurrentUidProvider);
    if (uid.isEmpty) {
      AnimatedToast.show(context,
          message: 'Sign in to place your order.', tone: ToastTone.error);
      return;
    }
    setState(() => _checkingOut = true);
    try {
      final repo = ref.read(shopOrderRepositoryProvider);
      final baseNote = _noteCtrl.text.trim();
      final noteWithCoupon = _appliedCode != null
          ? '$baseNote [Coupon: $_appliedCode (-$_discountPercent%)]'.trim()
          : baseNote;
      for (final item in items) {
        await repo.placeOrder(
          product: item.product,
          variant: item.variant,
          quantity: item.quantity,
          note: noteWithCoupon,
          discountPercent: _discountPercent,
        );
      }
      ref.read(shopCartProvider.notifier).clear();
      if (!mounted) return;
      AnimatedToast.show(
        context,
        message: 'Checkout complete! ${items.length} order(s) sent.',
        tone: ToastTone.success,
      );
      context.push('/shops/orders');
    } catch (e) {
      if (!mounted) return;
      AnimatedToast.show(context, message: e.toString(), tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _checkingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final items = ref.watch(shopCartProvider);
    final subtotal = ref.watch(shopCartSubtotalProvider);
    final discountAmt = subtotal * (_discountPercent / 100.0);
    final grandTotal = (subtotal - discountAmt).clamp(0.0, double.infinity);

    return Scaffold(
      appBar: AppBar(
        title: Text('Cart (${ref.watch(shopCartCountProvider)})'),
        actions: [
          if (items.isNotEmpty)
            TextButton(
              onPressed: () => ref.read(shopCartProvider.notifier).clear(),
              child: const Text('Clear'),
            ),
        ],
      ),
      body: items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.shopping_cart_outlined,
                        size: 64, color: palette.textMuted),
                    const SizedBox(height: 12),
                    Text('Your cart is empty',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text(
                      'Add products from Postgram Shops to checkout in one go.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: palette.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => context.go('/shops'),
                      icon: const Icon(Icons.storefront_rounded),
                      label: const Text('Browse Shops'),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(14),
                    children: [
                      for (final item in items) ...[
                        DepthCard(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              if (item.product.coverImageUrl != null)
                                ProgressiveImage(
                                  url: item.product.coverImageUrl!,
                                  width: 68,
                                  height: 68,
                                  borderRadius: 10,
                                  cdnWidth: 240,
                                )
                              else
                                Container(
                                  width: 68,
                                  height: 68,
                                  decoration: BoxDecoration(
                                    color: palette.brandSoft,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(Icons.shopping_bag_outlined,
                                      color: palette.brand),
                                ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.product.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700),
                                    ),
                                    Text(
                                      '${item.product.shopName}${item.variant != null ? ' • ${item.variant!.name}' : ''}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: palette.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '\$${item.lineTotalUsd.toStringAsFixed(2)}',
                                      style: TextStyle(
                                        color: palette.brand,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                        Icons.remove_circle_outline,
                                        size: 20),
                                    onPressed: () => ref
                                        .read(shopCartProvider.notifier)
                                        .updateQty(
                                            item.key, item.quantity - 1),
                                  ),
                                  Text('${item.quantity}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700)),
                                  IconButton(
                                    icon: const Icon(
                                        Icons.add_circle_outline,
                                        size: 20),
                                    onPressed: () => ref
                                        .read(shopCartProvider.notifier)
                                        .updateQty(
                                            item.key, item.quantity + 1),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _couponCtrl,
                              textCapitalization: TextCapitalization.characters,
                              decoration: const InputDecoration(
                                labelText: 'Coupon Code',
                                hintText: 'e.g. SAVE10',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.tonal(
                            onPressed: _checkingCoupon
                                ? null
                                : () => _applyCoupon(items),
                            child:
                                Text(_checkingCoupon ? '...' : 'Apply'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _noteCtrl,
                        maxLines: 2,
                        maxLength: 180,
                        decoration: const InputDecoration(
                          labelText: 'Delivery / Order Note (optional)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    border: Border(top: BorderSide(color: palette.border)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Subtotal'),
                            Text('\$${subtotal.toStringAsFixed(2)}'),
                          ],
                        ),
                        if (_discountPercent > 0) ...[
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Discount ($_appliedCode -$_discountPercent%)',
                                  style: const TextStyle(color: Colors.green)),
                              Text('-\$${discountAmt.toStringAsFixed(2)}',
                                  style: const TextStyle(color: Colors.green)),
                            ],
                          ),
                        ],
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Total',
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w800)),
                            Text(
                              '\$${grandTotal.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: palette.brand,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed:
                                _checkingOut ? null : () => _checkout(items),
                            child: _checkingOut
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : Text(
                                    'Place Order · \$${grandTotal.toStringAsFixed(2)}',
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
