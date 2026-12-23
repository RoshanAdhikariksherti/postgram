import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/effects/depth_surface.dart';
import 'package:postgram/core/effects/feedback_effects.dart';
import 'package:postgram/core/effects/skeleton_shimmer.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/messaging/repositories/chat_repository.dart';
import 'package:postgram/features/shop/providers/shop_providers.dart';

class ShopBuyerOrdersScreen extends ConsumerWidget {
  const ShopBuyerOrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final ordersAsync = ref.watch(myShopOrdersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('My Shop Orders')),
      body: ordersAsync.when(
        loading: () => ListView.separated(
          padding: const EdgeInsets.all(14),
          itemCount: 4,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, __) => const SkeletonShimmer(
            width: double.infinity,
            height: 112,
            borderRadius: 16,
          ),
        ),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Could not load orders: $e'),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => ref.invalidate(myShopOrdersProvider),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (orders) {
          if (orders.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.receipt_long_outlined,
                        size: 56, color: palette.textMuted),
                    const SizedBox(height: 12),
                    Text('No shop orders yet',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text(
                      'Orders you place from Postgram Shops will appear here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: palette.textSecondary),
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () => context.go('/shops'),
                      child: const Text('Explore Shops'),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: orders.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final o = orders[i];
              final statusColor = switch (o.status) {
                'accepted' => Colors.blue,
                'completed' => Colors.green,
                'declined' || 'cancelled' => Colors.red,
                _ => Colors.orange,
              };
              return DepthCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${o.quantity}× ${o.productTitle}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          '\$${o.totalUsd.toStringAsFixed(2)}',
                          style: TextStyle(
                            color: palette.brand,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            o.status.toUpperCase(),
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (o.variantName.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text('Option: ${o.variantName}',
                              style: TextStyle(
                                  fontSize: 12, color: palette.textSecondary)),
                        ],
                      ],
                    ),
                    if (o.note.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text('Note: ${o.note}',
                          style: TextStyle(
                              fontSize: 12,
                              color: palette.textSecondary,
                              fontStyle: FontStyle.italic)),
                    ],
                    if (o.history.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text(
                          'Status Timeline (${o.history.length})',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        children: [
                          for (final h in o.history)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading:
                                  const Icon(Icons.check_circle_outline, size: 16),
                              title: Text(h.status.toUpperCase(),
                                  style: const TextStyle(fontSize: 12)),
                              trailing: Text(
                                '${h.at.year}-${h.at.month.toString().padLeft(2, '0')}-${h.at.day.toString().padLeft(2, '0')}',
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (o.status == 'requested')
                          OutlinedButton(
                            onPressed: () async {
                              await ref
                                  .read(shopOrderRepositoryProvider)
                                  .updateOrderStatus(o, 'cancelled');
                              if (!context.mounted) return;
                              AnimatedToast.show(context,
                                  message: 'Order cancelled',
                                  tone: ToastTone.success);
                            },
                            child: const Text('Cancel'),
                          ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final uid = ref.read(shopCurrentUidProvider);
                            final convId = await ref
                                .read(chatRepositoryProvider)
                                .ensureDirectConversation(
                                  firstUid: uid,
                                  secondUid: o.sellerUid,
                                );
                            if (!context.mounted) return;
                            context.push('/messaging/chat/$convId',
                                extra: {'targetUid': o.sellerUid});
                          },
                          icon: const Icon(Icons.chat_bubble_outline, size: 16),
                          label: const Text('Chat Seller'),
                        ),
                        TextButton(
                          onPressed: () => context.push('/shops/${o.shopId}'),
                          child: const Text('Visit Shop'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
