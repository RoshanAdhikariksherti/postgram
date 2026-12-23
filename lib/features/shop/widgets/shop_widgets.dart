import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/effects/depth_surface.dart';
import 'package:postgram/core/effects/feedback_effects.dart';
import 'package:postgram/core/effects/progressive_image.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/shop/models/shop_models.dart';
import 'package:postgram/features/shop/providers/shop_providers.dart';
import 'package:postgram/features/shop/services/geo_service.dart';

/// Shared Market ↔ Shop switcher strip placed at the top of both sections.
class MarketShopSwitcherBanner extends StatelessWidget {
  const MarketShopSwitcherBanner({super.key, required this.isShopActive});

  final bool isShopActive;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: _SwitchTab(
                icon: Icons.sell_outlined,
                label: 'Market (Personal)',
                selected: !isShopActive,
                onTap: () {
                  if (isShopActive) context.go('/market');
                },
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _SwitchTab(
                icon: Icons.store_mall_directory_outlined,
                label: 'Shops (Brands)',
                selected: isShopActive,
                onTap: () {
                  if (!isShopActive) context.go('/shops');
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwitchTab extends StatelessWidget {
  const _SwitchTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? palette.brand : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : palette.textSecondary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : palette.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ShopAvatar extends StatelessWidget {
  const ShopAvatar({super.key, required this.shop, this.size = 48});

  final Shop shop;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (shop.logoUrl != null && shop.logoUrl!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.28),
        child: ProgressiveImage(
          url: shop.logoUrl!,
          width: size,
          height: size,
          borderRadius: size * 0.28,
          cdnWidth: 200,
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.brandSoft,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Icon(
        shop.isPhysical ? Icons.storefront_rounded : Icons.language_rounded,
        color: palette.brand,
        size: size * 0.5,
      ),
    );
  }
}

class ShopCard extends StatelessWidget {
  const ShopCard({super.key, required this.shop, required this.onTap});

  final Shop shop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SizedBox(
      width: 210,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: DepthCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ShopAvatar(shop: shop, size: 42),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                shop.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            if (shop.isVerified) ...[
                              const SizedBox(width: 4),
                              Icon(Icons.verified_rounded,
                                  size: 14, color: palette.brand),
                            ],
                          ],
                        ),
                        Text(
                          '@${shop.handle}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(color: palette.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _MiniPill(
                    label: shop.isPhysical ? 'Physical' : 'Digital',
                    color: shop.isPhysical ? Colors.teal : palette.brand,
                  ),
                  _MiniPill(label: shop.category, color: palette.textSecondary),
                  if (shop.isClosed)
                    _MiniPill(label: 'CLOSED', color: palette.negative),
                ],
              ),
              const Spacer(),
              Row(
                children: [
                  Icon(Icons.people_outline_rounded,
                      size: 14, color: palette.textMuted),
                  const SizedBox(width: 4),
                  Text(
                    '${shop.followerCount}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  if (shop.ratingCount > 0) ...[
                    const SizedBox(width: 10),
                    const Icon(Icons.star_rounded,
                        size: 14, color: Colors.amber),
                    const SizedBox(width: 2),
                    Text(
                      shop.ratingAvg.toStringAsFixed(1),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                  const Spacer(),
                  if (shop.distanceKm != null)
                    Text(
                      GeoService.formatDistance(shop.distanceKm!),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: palette.brand,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ShopProductCard extends StatelessWidget {
  const ShopProductCard({
    super.key,
    required this.product,
    required this.onTap,
  });

  final ShopProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: DepthCard(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                if (product.coverImageUrl != null)
                  ProgressiveImage(
                    url: product.coverImageUrl!,
                    width: 86,
                    height: 86,
                    borderRadius: 12,
                    cdnWidth: 320,
                  )
                else
                  Container(
                    width: 86,
                    height: 86,
                    decoration: BoxDecoration(
                      color: palette.brandSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.shopping_bag_outlined,
                        color: palette.brand, size: 30),
                  ),
                if (product.hasDiscount)
                  Positioned(
                    top: 4,
                    left: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: palette.negative,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'SALE',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${product.shopName} • ${product.globalCategory}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .labelSmall
                        ?.copyWith(color: palette.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  if (product.description.isNotEmpty)
                    Text(
                      product.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: palette.textSecondary),
                    ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        '\$${product.effectivePriceUsd.toStringAsFixed(2)}',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: palette.brand,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      if (product.hasDiscount) ...[
                        const SizedBox(width: 6),
                        Text(
                          '\$${product.priceUsd.toStringAsFixed(2)}',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: palette.textMuted,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                        ),
                      ],
                      const Spacer(),
                      if (product.distanceKm != null)
                        Text(
                          GeoService.formatDistance(product.distanceKm!),
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: palette.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                        )
                      else if (product.isOutOfStock)
                        _MiniPill(label: 'Out of stock', color: palette.negative)
                      else if (product.isLowStock)
                        const _MiniPill(label: 'Low stock', color: Colors.orange),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniPill extends StatelessWidget {
  const _MiniPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

/// Multi-shop identity switcher modal sheet (Personal User <-> Owned Shops).
Future<void> showMultiShopSwitcher(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => const _MultiShopSwitcherSheet(),
  );
}

class _MultiShopSwitcherSheet extends ConsumerWidget {
  const _MultiShopSwitcherSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final activeId = ref.watch(activeShopIdProvider);
    final shopsAsync = ref.watch(myShopsProvider);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Switch Identity',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              leading: CircleAvatar(
                backgroundColor: palette.brandSoft,
                child: Icon(Icons.person_outline_rounded, color: palette.brand),
              ),
              title: const Text('Personal Account'),
              subtitle: const Text('Browse, buy & post personal Market items'),
              trailing: activeId == null
                  ? Icon(Icons.check_circle_rounded, color: palette.brand)
                  : null,
              onTap: () {
                ref.read(activeShopIdProvider.notifier).state = null;
                Navigator.of(context).pop();
              },
            ),
            const Divider(height: 16),
            shopsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.all(12),
                child: Text('Could not load shops: $e'),
              ),
              data: (shops) {
                if (shops.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'You haven\'t created a shop yet.',
                      style: TextStyle(color: palette.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final shop in shops)
                      ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        leading: ShopAvatar(shop: shop, size: 40),
                        title: Text(shop.name),
                        subtitle: Text(
                          '@${shop.handle} • ${shop.isPhysical ? 'Physical' : 'Digital'} • ${shop.status.toUpperCase()}',
                        ),
                        trailing: IconButton(
                          tooltip: 'Open Dashboard',
                          icon: const Icon(Icons.dashboard_outlined),
                          onPressed: () {
                            ref.read(activeShopIdProvider.notifier).state =
                                shop.id;
                            Navigator.of(context).pop();
                            context.push('/shops/${shop.id}/dashboard');
                          },
                        ),
                        onTap: () {
                          ref.read(activeShopIdProvider.notifier).state =
                              shop.id;
                          Navigator.of(context).pop();
                          context.push('/shops/${shop.id}');
                        },
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                context.push('/shops/create');
              },
              icon: const Icon(Icons.add_business_rounded),
              label: const Text('Create New Shop'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable Report modal writing to the shared Firestore `reports` queue.
Future<void> showShopReportDialog(
  BuildContext context,
  WidgetRef ref, {
  required String targetType,
  required String targetId,
  required String label,
}) async {
  const reasons = [
    'Scam or fraud',
    'Prohibited product',
    'Impersonation',
    'Misleading info',
    'Inappropriate content',
    'Other',
  ];
  var selected = reasons.first;
  final detailsCtrl = TextEditingController();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: Text('Report $label'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              initialValue: selected,
              decoration: const InputDecoration(
                labelText: 'Reason',
                border: OutlineInputBorder(),
              ),
              items: reasons
                  .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setLocal(() => selected = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: detailsCtrl,
              maxLines: 2,
              maxLength: 300,
              decoration: const InputDecoration(
                labelText: 'Details (optional)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Submit Report'),
          ),
        ],
      ),
    ),
  );
  final details = detailsCtrl.text.trim();
  detailsCtrl.dispose();
  if (confirmed != true || !context.mounted) return;
  try {
    await ref.read(shopRepositoryProvider).reportTarget(
          targetType: targetType,
          targetId: targetId,
          reason: selected,
          details: details,
        );
    if (!context.mounted) return;
    AnimatedToast.show(
      context,
      message: 'Report submitted for moderation review',
      tone: ToastTone.success,
    );
  } catch (e) {
    if (!context.mounted) return;
    AnimatedToast.show(context, message: e.toString(), tone: ToastTone.error);
  }
}
