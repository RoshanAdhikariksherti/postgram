import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:postgram/core/effects/depth_surface.dart';
import 'package:postgram/core/effects/feedback_effects.dart';
import 'package:postgram/core/effects/press_scale.dart';
import 'package:postgram/core/effects/progressive_image.dart';
import 'package:postgram/core/effects/skeleton_shimmer.dart';
import 'package:postgram/core/effects/staggered_reveal.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:postgram/features/market/repositories/market_repository.dart';
import 'package:postgram/features/messaging/repositories/chat_repository.dart';
import 'package:postgram/features/shop/widgets/shop_widgets.dart';

class MarketScreen extends ConsumerStatefulWidget {
  const MarketScreen({super.key, this.initialMode});

  /// Optional mode to open on (e.g. `'Orders'` when reached from a market
  /// order notification tap). Falls back to Browse when null/invalid.
  final String? initialMode;

  @override
  ConsumerState<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends ConsumerState<MarketScreen> {
  static const _categories = ['All', 'Digital', 'Presets', 'Templates', 'Merch'];
  static const _modes = ['Browse', 'My Listings', 'Orders'];
  static const _orderFilters = ['All', 'Incoming', 'Sent'];
  static const _sortOptions = ['Newest', 'Price: Low', 'Price: High'];

  final _searchController = TextEditingController();
  String _selectedCategory = 'All';
  String _selectedMode = 'Browse';
  String _orderFilter = 'All';
  String _sortBy = 'Newest';
  String _query = '';

  int _itemsLimit = 40;

  @override
  void initState() {
    super.initState();
    final mode = widget.initialMode;
    if (mode != null && _modes.contains(mode)) {
      _selectedMode = mode;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _reportItem(MarketItem item) async {
    final reasons = ['Spam or scam', 'Prohibited item', 'Misleading price', 'Inappropriate content', 'Other'];
    String selected = reasons.first;
    final detailsController = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Report Listing'),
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
                controller: detailsController,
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
    final details = detailsController.text.trim();
    detailsController.dispose();
    if (submitted != true || !mounted) return;
    try {
      await ref.read(marketRepositoryProvider).reportListing(
            item: item,
            reason: selected,
            details: details,
          );
      if (!mounted) return;
      AnimatedToast.show(
        context,
        message: 'Listing reported for review',
        tone: ToastTone.success,
      );
    } catch (e) {
      if (!mounted) return;
      AnimatedToast.show(
        context,
        message: e.toString(),
        tone: ToastTone.error,
      );
    }
  }

  Future<void> _openCreateListing({MarketItem? existing}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _CreateListingSheet(
        existing: existing,
        onSubmit: ({
          required String title,
          required String description,
          required double priceUsd,
          required String category,
          Uint8List? imageBytes,
        }) async {
          final repo = ref.read(marketRepositoryProvider);
          if (existing == null) {
            await repo.createListing(
              title: title,
              description: description,
              priceUsd: priceUsd,
              category: category,
              imageBytes: imageBytes,
            );
          } else {
            await repo.updateListing(
              existing: existing,
              title: title,
              description: description,
              priceUsd: priceUsd,
              category: category,
              imageBytes: imageBytes,
            );
          }
          if (mounted) {
            AnimatedToast.show(
              context,
              message: existing == null
                  ? 'Listing published to Marketplace'
                  : 'Listing updated',
              tone: ToastTone.success,
            );
          }
        },
      ),
    );
  }

  Future<void> _toggleSold(MarketItem item) async {
    try {
      final next = !item.isSold;
      await ref.read(marketRepositoryProvider).toggleSoldStatus(item, next);
      if (!mounted) return;
      AnimatedToast.show(
        context,
        message: next ? 'Marked as Sold' : 'Marked as Available',
        tone: ToastTone.success,
      );
    } catch (e) {
      if (!mounted) return;
      AnimatedToast.show(
        context,
        message: e.toString(),
        tone: ToastTone.error,
      );
    }
  }

  Future<void> _deleteItem(MarketItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete listing?'),
        content: Text('Remove "${item.title}" from the Marketplace?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: context.palette.negative,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(marketRepositoryProvider).deleteListing(item);
      if (!mounted) return;
      AnimatedToast.show(
        context,
        message: 'Listing deleted',
        tone: ToastTone.success,
      );
    } catch (e) {
      if (!mounted) return;
      AnimatedToast.show(
        context,
        message: e.toString(),
        tone: ToastTone.error,
      );
    }
  }

  Future<void> _confirmAndOrderItem(MarketItem item) async {
    if (item.isSold) {
      AnimatedToast.show(
        context,
        message: 'This item has already been sold.',
        tone: ToastTone.error,
      );
      return;
    }
    final noteController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Order Request'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Request "${item.title}" from ${item.sellerName} for \$${item.priceUsd.toStringAsFixed(2)}?',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              maxLines: 2,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: 'Note for seller (optional)',
                hintText: 'Delivery details or question...',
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
            child: Text('Order \$${item.priceUsd.toStringAsFixed(2)}'),
          ),
        ],
      ),
    );
    final note = noteController.text.trim();
    noteController.dispose();
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(marketRepositoryProvider).placeOrder(item, note: note);
      if (!mounted) return;
      AnimatedToast.show(
        context,
        message: 'Order request sent for "${item.title}"',
        tone: ToastTone.success,
      );
    } catch (e) {
      if (!mounted) return;
      AnimatedToast.show(
        context,
        message: e.toString(),
        tone: ToastTone.error,
      );
    }
  }

  Future<void> _updateOrderStatus(MarketOrder order, String newStatus) async {
    try {
      await ref
          .read(marketRepositoryProvider)
          .updateOrderStatus(order, newStatus);
      if (!mounted) return;
      AnimatedToast.show(
        context,
        message: 'Order marked as ${newStatus.toUpperCase()}',
        tone: ToastTone.success,
      );
    } catch (e) {
      if (!mounted) return;
      AnimatedToast.show(
        context,
        message: e.toString(),
        tone: ToastTone.error,
      );
    }
  }

  Future<void> _openDirectChat(String targetUid) async {
    final currentUid = ref.read(marketCurrentUidProvider);
    if (currentUid.isEmpty) {
      AnimatedToast.show(
        context,
        message: 'Sign in to send a message.',
        tone: ToastTone.error,
      );
      return;
    }
    if (targetUid.isEmpty || targetUid == currentUid) return;
    try {
      final convId = await ref
          .read(chatRepositoryProvider)
          .ensureDirectConversation(
            firstUid: currentUid,
            secondUid: targetUid,
          );
      if (!mounted) return;
      context.push(
        '/messaging/chat/$convId',
        extra: {'targetUid': targetUid},
      );
    } catch (e) {
      if (!mounted) return;
      AnimatedToast.show(
        context,
        message: 'Could not open chat: $e',
        tone: ToastTone.error,
      );
    }
  }

  void _openItemDetail(MarketItem item, bool isOwner) {
    final palette = context.palette;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (item.imageUrl != null && item.imageUrl!.isNotEmpty) ...[
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: ProgressiveImage(
                          url: item.imageUrl!,
                          width: double.infinity,
                          height: 200,
                          borderRadius: 16,
                          cdnWidth: 800,
                        ),
                      ),
                    ),
                    if (item.isSold)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: _SoldBadge(palette: palette),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.title,
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '\$${item.priceUsd.toStringAsFixed(2)}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: palette.brand,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'by ${item.sellerName} • ${item.category}',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: palette.textSecondary),
                    ),
                  ),
                  if (item.isSold &&
                      (item.imageUrl == null || item.imageUrl!.isEmpty))
                    _SoldBadge(palette: palette),
                ],
              ),
              if (item.description.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  item.description,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: 18),
              if (isOwner) ...[
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _toggleSold(item);
                  },
                  icon: Icon(
                    item.isSold
                        ? Icons.replay_rounded
                        : Icons.check_circle_outline_rounded,
                    size: 18,
                  ),
                  label: Text(
                    item.isSold ? 'Mark as Available' : 'Mark as Sold',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _openCreateListing(existing: item);
                        },
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _deleteItem(item);
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.negative,
                        ),
                        icon:
                            const Icon(Icons.delete_outline_rounded, size: 18),
                        label: const Text('Delete'),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () {
                        SharePlus.instance.share(
                          ShareParams(
                            text:
                                '${item.title} (\$${item.priceUsd.toStringAsFixed(2)}) by ${item.sellerName} on Postgram Market',
                          ),
                        );
                      },
                      icon: const Icon(Icons.share_outlined, size: 18),
                      label: const Text('Share'),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _reportItem(item);
                      },
                      icon: Icon(Icons.flag_outlined,
                          size: 18, color: palette.negative),
                      label: Text(
                        'Report',
                        style: TextStyle(color: palette.negative),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _openDirectChat(item.sellerUid);
                        },
                        icon: const Icon(Icons.chat_bubble_outline_rounded,
                            size: 18),
                        label: const Text('Message'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: item.isSold
                            ? null
                            : () {
                                Navigator.of(ctx).pop();
                                _confirmAndOrderItem(item);
                              },
                        child: Text(
                          item.isSold
                              ? 'Sold Out'
                              : 'Buy · \$${item.priceUsd.toStringAsFixed(2)}',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<MarketItem> _filterAndSortItems(List<MarketItem> items, String uid) {
    final q = _query.trim().toLowerCase();
    final filtered = items.where((item) {
      if (_selectedMode == 'My Listings' && item.sellerUid != uid) {
        return false;
      }
      if (q.isNotEmpty) {
        final matchTitle = item.title.toLowerCase().contains(q);
        final matchDesc = item.description.toLowerCase().contains(q);
        final matchSeller = item.sellerName.toLowerCase().contains(q);
        if (!matchTitle && !matchDesc && !matchSeller) return false;
      }
      return true;
    }).toList();

    switch (_sortBy) {
      case 'Price: Low':
        filtered.sort((a, b) => a.priceUsd.compareTo(b.priceUsd));
      case 'Price: High':
        filtered.sort((a, b) => b.priceUsd.compareTo(a.priceUsd));
      default:
        filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final currentUid = ref.watch(marketCurrentUidProvider);
    final itemsAsync = ref.watch(
      marketItemsLimitedProvider(
        (category: _selectedCategory, limit: _itemsLimit),
      ),
    );
    final ordersAsync = ref.watch(marketOrdersProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Back',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: const AppBarTitleWithLogo(child: Text('Market')),
        actions: [
          PressScale(
            child: TextButton.icon(
              onPressed: () => _openCreateListing(),
              icon: const Icon(Icons.add_business_outlined, size: 18),
              label: const Text('Sell'),
            ),
          ),
          const SizedBox(width: DesignTokens.space2),
        ],
      ),
      body: Column(
        children: [
          const MarketShopSwitcherBanner(isShopActive: false),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
            child: Row(
              children: [
                for (final mode in _modes) ...[
                  Expanded(
                    child: ChoiceChip(
                      label: Center(
                        child: Text(
                          mode,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      selected: _selectedMode == mode,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _selectedMode = mode),
                    ),
                  ),
                  if (mode != _modes.last) const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          if (_selectedMode == 'Orders')
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
              child: Row(
                children: [
                  for (final f in _orderFilters) ...[
                    ChoiceChip(
                      label: Text(f),
                      selected: _orderFilter == f,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _orderFilter = f),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 4),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'Search presets, templates, merch...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                              )
                            : null,
                        isDense: true,
                        filled: true,
                        fillColor: palette.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: palette.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: palette.border),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<String>(
                    tooltip: 'Sort listings',
                    initialValue: _sortBy,
                    onSelected: (value) => setState(() => _sortBy = value),
                    icon: const Icon(Icons.sort_rounded),
                    itemBuilder: (_) => _sortOptions
                        .map(
                          (opt) => PopupMenuItem<String>(
                            value: opt,
                            child: Text(opt),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 46,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final cat = _categories[index];
                  return ChoiceChip(
                    label: Text(cat),
                    selected: _selectedCategory == cat,
                    onSelected: (_) => setState(() {
                      _selectedCategory = cat;
                      _itemsLimit = 40;
                    }),
                  );
                },
              ),
            ),
          ],
          Expanded(
            child: _selectedMode == 'Orders'
                ? _buildOrdersList(ordersAsync, palette)
                : _buildItemsList(itemsAsync, palette, currentUid),
          ),
        ],
      ),
    );
  }

  Widget _buildOrdersList(
    AsyncValue<List<MarketOrder>> ordersAsync,
    Palette palette,
  ) {
    return ordersAsync.when(
      loading: () => ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: 4,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, __) => const SkeletonShimmer(
          width: double.infinity,
          height: 118,
          borderRadius: 16,
        ),
      ),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_outlined,
                size: 48,
                color: palette.textMuted,
              ),
              const SizedBox(height: 12),
              Text(
                'Could not load orders',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                '$error',
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: palette.textSecondary),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () => ref.invalidate(marketOrdersProvider),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      data: (rawOrders) {
        final orders = rawOrders.where((o) {
          if (_orderFilter == 'Incoming') return o.isIncoming;
          if (_orderFilter == 'Sent') return !o.isIncoming;
          return true;
        }).toList();

        if (orders.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 56,
                    color: palette.textMuted,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No marketplace orders yet',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Order requests you send or receive will appear here.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: palette.textSecondary),
                  ),
                ],
              ),
            ),
          );
        }
        return RefreshIndicator(
          color: palette.brand,
          onRefresh: () async {
            ref.invalidate(marketOrdersProvider);
            await ref.read(marketOrdersProvider.future);
          },
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final order = orders[index];
              final otherUid =
                  order.isIncoming ? order.buyerUid : order.sellerUid;
              final counterpartyLabel = order.isIncoming
                  ? 'From ${order.buyerName}'
                  : 'Seller: ${order.sellerName}';

              return DepthCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: palette.brandSoft,
                          child: Icon(
                            order.isIncoming
                                ? Icons.call_received_rounded
                                : Icons.shopping_bag_outlined,
                            color: palette.brand,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                order.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                counterpartyLabel,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: palette.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '\$${order.priceUsd.toStringAsFixed(2)}',
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    color: palette.brand,
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _OrderStatusBadge(status: order.status),
                        const Spacer(),
                        Text(
                          order.isIncoming ? 'Incoming' : 'Sent',
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(color: palette.textMuted),
                        ),
                      ],
                    ),
                    if (order.note.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Note: ${order.note}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: palette.textSecondary,
                              fontStyle: FontStyle.italic,
                            ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (order.isIncoming && order.status == 'requested') ...[
                          FilledButton(
                            onPressed: () =>
                                _updateOrderStatus(order, 'accepted'),
                            child: const Text('Accept'),
                          ),
                          OutlinedButton(
                            onPressed: () =>
                                _updateOrderStatus(order, 'declined'),
                            child: const Text('Decline'),
                          ),
                        ],
                        if (order.isIncoming && order.status == 'accepted')
                          FilledButton(
                            onPressed: () =>
                                _updateOrderStatus(order, 'completed'),
                            child: const Text('Mark Completed'),
                          ),
                        if (!order.isIncoming && order.status == 'requested')
                          OutlinedButton(
                            onPressed: () =>
                                _updateOrderStatus(order, 'cancelled'),
                            child: const Text('Cancel Order'),
                          ),
                        OutlinedButton.icon(
                          onPressed: () => _openDirectChat(otherUid),
                          icon: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 16,
                          ),
                          label: const Text('Message'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildItemsList(
    AsyncValue<List<MarketItem>> itemsAsync,
    Palette palette,
    String currentUid,
  ) {
    return itemsAsync.when(
      loading: () => ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: 4,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => const SkeletonShimmer(
          width: double.infinity,
          height: 112,
          borderRadius: 16,
        ),
      ),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_outlined,
                size: 48,
                color: palette.textMuted,
              ),
              const SizedBox(height: 12),
              Text(
                'Could not load marketplace items',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                '$error',
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: palette.textSecondary),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () => ref.invalidate(
                  marketItemsLimitedProvider(
                    (category: _selectedCategory, limit: _itemsLimit),
                  ),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      data: (rawItems) {
        final items = _filterAndSortItems(rawItems, currentUid);
        if (items.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.storefront_outlined,
                    size: 60,
                    color: palette.textMuted,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _query.isNotEmpty
                        ? 'No listings match "$_query"'
                        : (_selectedMode == 'My Listings'
                            ? 'You have no listings yet'
                            : 'No listings in $_selectedCategory yet'),
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Be the first creator to list a product or preset.',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: palette.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => _openCreateListing(),
                    icon: const Icon(Icons.add),
                    label: const Text('Create Listing'),
                  ),
                ],
              ),
            ),
          );
        }

        final canLoadMore = rawItems.length >= _itemsLimit;
        return RefreshIndicator(
          color: palette.brand,
          onRefresh: () async {
            final key = (category: _selectedCategory, limit: _itemsLimit);
            ref.invalidate(marketItemsLimitedProvider(key));
            await ref.read(marketItemsLimitedProvider(key).future);
          },
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: items.length + (canLoadMore ? 1 : 0),
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              if (canLoadMore && index == items.length) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Center(
                    child: OutlinedButton.icon(
                      onPressed: () => setState(() => _itemsLimit += 40),
                      icon: const Icon(Icons.expand_more_rounded),
                      label: const Text('Load more listings'),
                    ),
                  ),
                );
              }
              final item = items[index];
              final isOwner =
                  currentUid.isNotEmpty && item.sellerUid == currentUid;
              return StaggeredReveal(
                index: index,
                child: Opacity(
                  opacity: item.isSold ? 0.72 : 1.0,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _openItemDetail(item, isOwner),
                    child: DepthCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Stack(
                            children: [
                              if (item.imageUrl != null &&
                                  item.imageUrl!.isNotEmpty)
                                ProgressiveImage(
                                  url: item.imageUrl!,
                                  width: 84,
                                  height: 84,
                                  borderRadius: 12,
                                  cdnWidth: 320,
                                )
                              else
                                Container(
                                  width: 84,
                                  height: 84,
                                  decoration: BoxDecoration(
                                    color: palette.brandSoft,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.storefront_rounded,
                                    color: palette.brand,
                                    size: 32,
                                  ),
                                ),
                              if (item.isSold)
                                Positioned(
                                  left: 4,
                                  top: 4,
                                  child: _SoldBadge(palette: palette),
                                ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'by ${item.sellerName} • ${item.category}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(color: palette.textSecondary),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  item.description,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: palette.textSecondary),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Text(
                                      '\$${item.priceUsd.toStringAsFixed(2)}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            color: palette.brand,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const Spacer(),
                                    if (isOwner) ...[
                                      IconButton(
                                        tooltip: item.isSold
                                            ? 'Mark available'
                                            : 'Mark sold',
                                        icon: Icon(
                                          item.isSold
                                              ? Icons.replay_rounded
                                              : Icons
                                                  .check_circle_outline_rounded,
                                          size: 19,
                                        ),
                                        onPressed: () => _toggleSold(item),
                                      ),
                                      IconButton(
                                        tooltip: 'Edit listing',
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 19,
                                        ),
                                        onPressed: () =>
                                            _openCreateListing(existing: item),
                                      ),
                                      IconButton(
                                        tooltip: 'Delete listing',
                                        icon: Icon(
                                          Icons.delete_outline_rounded,
                                          size: 19,
                                          color: palette.negative,
                                        ),
                                        onPressed: () => _deleteItem(item),
                                      ),
                                    ] else
                                      PressScale(
                                        child: FilledButton.tonal(
                                          onPressed: item.isSold
                                              ? null
                                              : () =>
                                                  _confirmAndOrderItem(item),
                                          child: Text(
                                            item.isSold ? 'Sold' : 'Buy',
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _SoldBadge extends StatelessWidget {
  const _SoldBadge({required this.palette});

  final Palette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: palette.negative,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Text(
        'SOLD',
        style: TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _OrderStatusBadge extends StatelessWidget {
  const _OrderStatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'accepted' => Colors.blue,
      'completed' => Colors.green,
      'declined' || 'cancelled' => Colors.red,
      _ => Colors.orange,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _CreateListingSheet extends StatefulWidget {
  const _CreateListingSheet({required this.onSubmit, this.existing});

  final MarketItem? existing;
  final Future<void> Function({
    required String title,
    required String description,
    required double priceUsd,
    required String category,
    Uint8List? imageBytes,
  }) onSubmit;

  @override
  State<_CreateListingSheet> createState() => _CreateListingSheetState();
}

class _CreateListingSheetState extends State<_CreateListingSheet> {
  late final TextEditingController _title;
  late final TextEditingController _desc;
  late final TextEditingController _price;
  late String _category;
  Uint8List? _imageBytes;
  bool _submitting = false;
  String? _error;

  static const _allowedCategories = ['Digital', 'Presets', 'Templates', 'Merch'];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _title = TextEditingController(text: e?.title ?? '');
    _desc = TextEditingController(text: e?.description ?? '');
    _price = TextEditingController(
      text: e != null ? e.priceUsd.toStringAsFixed(2) : '9.99',
    );
    final rawCat = e?.category ?? 'Digital';
    _category = _allowedCategories.contains(rawCat) ? rawCat : 'Digital';
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    if (rejectOversizedMedia(
      context,
      picked,
      maxBytes: MediaSizeLimits.postMaxImageBytes,
      mediaLabel: 'product photo',
    )) {
      return;
    }
    final bytes = await picked.readAsBytes();
    if (mounted) setState(() => _imageBytes = bytes);
  }

  Future<void> _save() async {
    if (_submitting) return;
    final title = _title.text.trim();
    final desc = _desc.text.trim();
    final price = double.tryParse(_price.text.trim()) ?? -1;
    if (title.isEmpty) {
      setState(() => _error = 'Please enter a listing title.');
      return;
    }
    if (price < 0) {
      setState(() => _error = 'Please enter a valid price (0 or higher).');
      return;
    }
    setState(() {
      _error = null;
      _submitting = true;
    });
    try {
      await widget.onSubmit(
        title: title,
        description: desc,
        priceUsd: price,
        category: _category,
        imageBytes: _imageBytes,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final isEditing = widget.existing != null;
    final existingUrl = widget.existing?.imageUrl;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isEditing ? 'Edit Marketplace Listing' : 'New Marketplace Listing',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(color: context.palette.negative, fontSize: 12.5),
            ),
          ],
          const SizedBox(height: 12),
          if (_imageBytes != null ||
              (existingUrl != null && existingUrl.isNotEmpty)) ...[
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: _imageBytes != null
                        ? Image.memory(_imageBytes!, fit: BoxFit.cover)
                        : ProgressiveImage(
                            url: existingUrl!,
                            width: double.infinity,
                            height: 200,
                            borderRadius: 12,
                            cdnWidth: 800,
                          ),
                  ),
                ),
                if (_imageBytes != null)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: IconButton.filled(
                      onPressed: () => setState(() => _imageBytes = null),
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          TextField(
            controller: _title,
            maxLength: 120,
            decoration: const InputDecoration(
              labelText: 'Title',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _desc,
            maxLines: 3,
            maxLength: 2000,
            decoration: const InputDecoration(
              labelText: 'Description',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _price,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Price (USD)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                  ),
                  items: const ['Digital', 'Presets', 'Templates', 'Merch']
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _category = v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _pickImage,
            icon: const Icon(Icons.image_outlined),
            label: Text(
              _imageBytes == null
                  ? (isEditing ? 'Replace Cover Image' : 'Add Cover Image')
                  : 'Change Cover Image',
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _submitting ? null : _save,
            child: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(isEditing ? 'Save Changes' : 'Publish Listing'),
          ),
        ],
      ),
    );
  }
}
