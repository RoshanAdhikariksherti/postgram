import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';
import 'package:postgram/core/effects/feedback_effects.dart';
import 'package:postgram/core/effects/progressive_image.dart';
import 'package:postgram/core/effects/skeleton_shimmer.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/messaging/repositories/chat_repository.dart';
import 'package:postgram/features/shop/models/shop_models.dart';
import 'package:postgram/features/shop/providers/shop_commerce_providers.dart';
import 'package:postgram/features/shop/providers/shop_providers.dart';
import 'package:postgram/features/shop/widgets/shop_widgets.dart';
import 'package:share_plus/share_plus.dart';

class ShopProductDetailScreen extends ConsumerStatefulWidget {
  const ShopProductDetailScreen({
    super.key,
    required this.shopId,
    required this.productId,
  });

  final String shopId;
  final String productId;

  @override
  ConsumerState<ShopProductDetailScreen> createState() =>
      _ShopProductDetailScreenState();
}

class _ShopProductDetailScreenState
    extends ConsumerState<ShopProductDetailScreen> {
  ProductVariant? _selectedVariant;
  int _qty = 1;
  bool _recordedView = false;

  Future<void> _order(ShopProduct product) async {
    final noteCtrl = TextEditingController();
    final unitPrice = _selectedVariant?.priceUsd ?? product.effectivePriceUsd;
    final total = unitPrice * _qty;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Order Request'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '$_qty× "${product.title}"${_selectedVariant != null ? ' (${_selectedVariant!.name})' : ''} — \$${total.toStringAsFixed(2)}',
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              maxLines: 2,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: 'Note for seller (optional)',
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
            child: Text('Order \$${total.toStringAsFixed(2)}'),
          ),
        ],
      ),
    );
    final note = noteCtrl.text.trim();
    noteCtrl.dispose();
    if (ok != true || !mounted) return;
    try {
      await ref.read(shopOrderRepositoryProvider).placeOrder(
            product: product,
            variant: _selectedVariant,
            quantity: _qty,
            note: note,
          );
      if (!mounted) return;
      AnimatedToast.show(context,
          message: 'Order request sent to ${product.shopName}',
          tone: ToastTone.success);
    } catch (e) {
      if (!mounted) return;
      AnimatedToast.show(context, message: e.toString(), tone: ToastTone.error);
    }
  }

  Future<void> _messageSeller(ShopProduct product) async {
    final uid = ref.read(shopCurrentUidProvider);
    if (uid.isEmpty || uid == product.ownerUid) return;
    try {
      final convId = await ref
          .read(chatRepositoryProvider)
          .ensureDirectConversation(
            firstUid: uid,
            secondUid: product.ownerUid,
          );
      if (!mounted) return;
      context.push('/messaging/chat/$convId',
          extra: {'targetUid': product.ownerUid});
    } catch (e) {
      if (!mounted) return;
      AnimatedToast.show(context,
          message: 'Could not open chat: $e', tone: ToastTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final uid = ref.watch(shopCurrentUidProvider);
    final productAsync = ref.watch(shopProductDetailProvider(widget.productId));

    return productAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Product')),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: SkeletonShimmer(
              width: double.infinity, height: 260, borderRadius: 16),
        ),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('Product')),
        body: Center(child: Text('Error loading product: $e')),
      ),
      data: (product) {
        if (product == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Product')),
            body: const Center(child: Text('Product not found.')),
          );
        }
        if (!_recordedView && product.ownerUid != uid) {
          _recordedView = true;
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => ref
                .read(shopProductRepositoryProvider)
                .recordProductView(product.id),
          );
        }

        final isOwner = uid.isNotEmpty && product.ownerUid == uid;
        final price = _selectedVariant?.priceUsd ?? product.effectivePriceUsd;
        final isSaved = ref.watch(shopWishlistProvider).contains(product.id);
        final cartCount = ref.watch(shopCartCountProvider);

        return Scaffold(
          appBar: AppBar(
            title: Text(product.title),
            actions: [
              IconButton(
                tooltip: isSaved ? 'Remove from wishlist' : 'Save to wishlist',
                icon: Icon(
                  isSaved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: isSaved ? palette.negative : null,
                ),
                onPressed: () =>
                    ref.read(shopWishlistProvider.notifier).toggle(product.id),
              ),
              IconButton(
                tooltip: 'Cart',
                icon: Badge(
                  isLabelVisible: cartCount > 0,
                  label: Text('$cartCount'),
                  child: const Icon(Icons.shopping_cart_outlined),
                ),
                onPressed: () => context.push('/shops/cart'),
              ),
              IconButton(
                tooltip: 'Share',
                icon: const Icon(Icons.share_outlined),
                onPressed: () => SharePlus.instance.share(
                  ShareParams(
                    text:
                        '${product.title} (\$${price.toStringAsFixed(2)}) at ${product.shopName} on Postgram',
                  ),
                ),
              ),
              if (!isOwner)
                IconButton(
                  tooltip: 'Report product',
                  icon: Icon(Icons.flag_outlined, color: palette.negative),
                  onPressed: () => showShopReportDialog(
                    context,
                    ref,
                    targetType: 'product',
                    targetId: product.id,
                    label: product.title,
                  ),
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if ((product.videoUrl ?? '').trim().isNotEmpty) ...[
                ShopProductVideoPlayer(
                    videoUrl: product.videoUrl!.trim()),
                const SizedBox(height: 16),
              ],
              if (product.imageUrls.isNotEmpty)
                SizedBox(
                  height: 240,
                  child: PageView.builder(
                    itemCount: product.imageUrls.length,
                    itemBuilder: (_, i) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: ProgressiveImage(
                        url: product.imageUrls[i],
                        width: double.infinity,
                        height: 240,
                        borderRadius: 16,
                        cdnWidth: 900,
                      ),
                    ),
                  ),
                )
              else
                Container(
                  height: 180,
                  decoration: BoxDecoration(
                    color: palette.brandSoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(Icons.shopping_bag_outlined,
                      size: 56, color: palette.brand),
                ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      product.title,
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '\$${price.toStringAsFixed(2)}',
                        style:
                            Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  color: palette.brand,
                                  fontWeight: FontWeight.w800,
                                ),
                      ),
                      if (product.hasDiscount && _selectedVariant == null)
                        Text(
                          '\$${product.priceUsd.toStringAsFixed(2)}',
                          style: TextStyle(
                            color: palette.textMuted,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              InkWell(
                onTap: () => context.push('/shops/${product.shopId}'),
                child: Text(
                  'Sold by ${product.shopName} (@${product.shopHandle}) • ${product.globalCategory}',
                  style: TextStyle(
                    color: palette.brand,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                product.isOutOfStock
                    ? 'Out of stock'
                    : (product.isLowStock
                        ? 'Only ${product.stock} left in stock'
                        : '${product.stock} in stock'),
                style: TextStyle(
                  color: product.isOutOfStock
                      ? palette.negative
                      : (product.isLowStock
                          ? Colors.orange
                          : palette.textSecondary),
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (product.variants.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('Options',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: product.variants
                      .map(
                        (v) => ChoiceChip(
                          label: Text(
                              '${v.name} (\$${v.priceUsd.toStringAsFixed(2)})'),
                          selected: _selectedVariant?.name == v.name,
                          onSelected: (_) =>
                              setState(() => _selectedVariant = v),
                        ),
                      )
                      .toList(),
                ),
              ],
              if (!isOwner && !product.isOutOfStock) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Text('Quantity:',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(width: 10),
                    IconButton(
                      onPressed: _qty > 1 ? () => setState(() => _qty--) : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text('$_qty',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                    IconButton(
                      onPressed: _qty < product.stock
                          ? () => setState(() => _qty++)
                          : null,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
              ],
              if (product.description.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(product.description),
              ],
              if (product.tags.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: product.tags
                      .map((t) => Chip(label: Text('#$t')))
                      .toList(),
                ),
              ],
              const SizedBox(height: 20),
              if (isOwner)
                FilledButton.icon(
                  onPressed: () =>
                      context.push('/shops/${product.shopId}/dashboard'),
                  icon: const Icon(Icons.dashboard_outlined),
                  label: const Text('Manage in Dashboard'),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: product.isOutOfStock
                                ? null
                                : () {
                                    ref.read(shopCartProvider.notifier).addItem(
                                          product,
                                          variant: _selectedVariant,
                                          qty: _qty,
                                        );
                                    AnimatedToast.show(
                                      context,
                                      message: 'Added to cart!',
                                      tone: ToastTone.success,
                                    );
                                  },
                            icon: const Icon(
                                Icons.add_shopping_cart_rounded,
                                size: 18),
                            label: const Text('Add to Cart'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: product.isOutOfStock
                                ? null
                                : () => _order(product),
                            child: Text(
                              product.isOutOfStock
                                  ? 'Out of Stock'
                                  : 'Buy · \$${(price * _qty).toStringAsFixed(2)}',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () => _messageSeller(product),
                      icon: const Icon(Icons.chat_bubble_outline_rounded,
                          size: 18),
                      label: const Text('Message / Inquire Seller'),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Inline product video player for the detail screen. Plays a product's
/// `videoUrl` (Cloudinary 720p derivative when available) with tap-to-play,
/// mute and a seek bar. Safe when the video fails to load.
class ShopProductVideoPlayer extends StatefulWidget {
  const ShopProductVideoPlayer({super.key, required this.videoUrl});

  final String videoUrl;

  @override
  State<ShopProductVideoPlayer> createState() => _ShopProductVideoPlayerState();
}

class _ShopProductVideoPlayerState extends State<ShopProductVideoPlayer> {
  VideoPlayerController? _controller;
  bool _initializing = true;
  String? _error;
  bool _muted = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final url = MediaStorageService.optimizedVideoUrl(widget.videoUrl);
    try {
      final controller = VideoPlayerController.networkUrl(Uri.parse(url));
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      controller.addListener(_onTick);
      setState(() {
        _controller = controller;
        _initializing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = 'Could not play this video.';
      });
    }
  }

  void _onTick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller?.removeListener(_onTick);
    _controller?.dispose();
    super.dispose();
  }

  void _togglePlay() {
    final c = _controller;
    if (c == null) return;
    setState(() {
      if (c.value.isPlaying) {
        c.pause();
      } else {
        c.play();
      }
    });
  }

  void _toggleMute() {
    final c = _controller;
    if (c == null) return;
    setState(() {
      _muted = !_muted;
      c.setVolume(_muted ? 0 : 1);
    });
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (_initializing) {
      return Container(
        height: 220,
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
      );
    }
    if (_error != null || _controller == null) {
      return Container(
        height: 160,
        decoration: BoxDecoration(
          color: palette.brandSoft,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              _error ?? 'No video.',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textSecondary),
            ),
          ),
        ),
      );
    }

    final controller = _controller!;
    final ratio = controller.value.aspectRatio;
    final aspect = ratio.isFinite && ratio > 0
        ? (ratio < 0.5 ? 0.5 : (ratio > 2.2 ? 2.2 : ratio))
        : 16 / 9;
    final total = controller.value.duration;
    final position = controller.value.position;

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ColoredBox(
        color: Colors.black,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: aspect,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  VideoPlayer(controller),
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _togglePlay,
                      child: AnimatedOpacity(
                        opacity: controller.value.isPlaying ? 0 : 1,
                        duration: const Duration(milliseconds: 180),
                        child: Container(
                          color: Colors.black38,
                          child: const Center(
                            child: Icon(Icons.play_arrow_rounded,
                                size: 56, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
              child: Row(
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: _togglePlay,
                    icon: Icon(
                      controller.value.isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      color: Colors.white,
                    ),
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3,
                        overlayShape:
                            const RoundSliderOverlayShape(overlayRadius: 12),
                        thumbShape:
                            const RoundSliderThumbShape(enabledThumbRadius: 7),
                      ),
                      child: Slider(
                        value: total.inMilliseconds == 0
                            ? 0
                            : (position.inMilliseconds
                                    .clamp(0, total.inMilliseconds))
                                .toDouble(),
                        max: total.inMilliseconds == 0
                            ? 1
                            : total.inMilliseconds.toDouble(),
                        onChanged: total.inMilliseconds == 0
                            ? null
                            : (v) => controller.seekTo(
                                Duration(milliseconds: v.round())),
                      ),
                    ),
                  ),
                  Text(
                    '${_fmt(position)} / ${_fmt(total)}',
                    style: const TextStyle(
                        color: Colors.white70, fontSize: 12),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: _toggleMute,
                    icon: Icon(
                      _muted
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded,
                      color: Colors.white,
                    ),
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
