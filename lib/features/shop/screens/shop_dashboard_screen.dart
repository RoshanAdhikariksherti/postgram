import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/effects/depth_surface.dart';
import 'package:postgram/core/effects/feedback_effects.dart';
import 'package:postgram/core/effects/skeleton_shimmer.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:postgram/features/messaging/repositories/chat_repository.dart';
import 'package:postgram/features/shop/models/shop_models.dart';
import 'package:postgram/features/shop/providers/shop_providers.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

class ShopDashboardScreen extends ConsumerStatefulWidget {
  const ShopDashboardScreen({super.key, required this.shopId});

  final String shopId;

  @override
  ConsumerState<ShopDashboardScreen> createState() =>
      _ShopDashboardScreenState();
}

class _ShopDashboardScreenState extends ConsumerState<ShopDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 7, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shopAsync = ref.watch(shopDetailProvider(widget.shopId));
    return shopAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Shop Dashboard')),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: SkeletonShimmer(
              width: double.infinity, height: 180, borderRadius: 16),
        ),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('Shop Dashboard')),
        body: Center(child: Text('Error: $e')),
      ),
      data: (shop) {
        if (shop == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Shop Dashboard')),
            body: const Center(child: Text('Shop not found.')),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: Text('${shop.name} • Dashboard'),
            actions: [
              IconButton(
                tooltip: 'View Public Shop',
                icon: const Icon(Icons.open_in_new_rounded),
                onPressed: () => context.push('/shops/${shop.id}'),
              ),
            ],
            bottom: TabBar(
              controller: _tabs,
              isScrollable: true,
              tabs: const [
                Tab(text: 'Overview'),
                Tab(text: 'Products'),
                Tab(text: 'Categories'),
                Tab(text: 'Orders'),
                Tab(text: 'Promotions'),
                Tab(text: 'Staff'),
                Tab(text: 'Settings'),
              ],
            ),
          ),
          body: TabBarView(
            controller: _tabs,
            children: [
              _OverviewTab(shop: shop),
              _ProductsManageTab(shop: shop),
              _CategoriesManageTab(shop: shop),
              _OrdersManageTab(shop: shop),
              _PromotionsManageTab(shop: shop),
              _StaffManageTab(shop: shop),
              _SettingsControlTab(shop: shop),
            ],
          ),
        );
      },
    );
  }
}

// ── 1. Overview / Analytics / Low Stock / Activity ──────────────────────────

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab({required this.shop});
  final Shop shop;

  Future<void> _postUpdate(BuildContext context, WidgetRef ref) async {
    final captionCtrl = TextEditingController();
    Uint8List? imageBytes;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Post Shop Update'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: captionCtrl,
                maxLines: 3,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Announcement or new drop...',
                  border: OutlineInputBorder(),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await ImagePicker().pickImage(
                    source: ImageSource.gallery,
                    imageQuality: 85,
                  );
                  if (picked == null) return;
                  final bytes = await picked.readAsBytes();
                  setLocal(() => imageBytes = bytes);
                },
                icon: const Icon(Icons.image_outlined),
                label: Text(imageBytes == null ? 'Attach Image' : 'Image Selected'),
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
              child: const Text('Publish'),
            ),
          ],
        ),
      ),
    );
    final caption = captionCtrl.text.trim();
    captionCtrl.dispose();
    if (ok != true || caption.isEmpty || !context.mounted) return;
    try {
      await ref.read(shopProductRepositoryProvider).createShopPost(
            shop: shop,
            caption: caption,
            imageBytes: imageBytes,
          );
      if (!context.mounted) return;
      AnimatedToast.show(context,
          message: 'Shop update published!', tone: ToastTone.success);
    } catch (e) {
      if (!context.mounted) return;
      AnimatedToast.show(context, message: e.toString(), tone: ToastTone.error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final products = ref
            .watch(
              shopProductsProvider((shopId: shop.id, publishedOnly: false)),
            )
            .valueOrNull ??
        const <ShopProduct>[];
    final lowStock = products.where((p) => p.isLowStock || p.isOutOfStock).toList();
    final orders =
        ref.watch(shopOrdersProvider(shop.id)).valueOrNull ?? const <ShopOrder>[];
    final pendingOrders = orders.where((o) => o.status == 'requested').length;
    final revenue = orders
        .where((o) => o.status == 'completed')
        .fold<double>(0.0, (sum, o) => sum + o.totalUsd);
    final analytics =
        ref.watch(shopDailyAnalyticsProvider(shop.id)).valueOrNull ??
            const <ShopDailyAnalytics>[];
    final activity =
        ref.watch(shopActivityLogProvider(shop.id)).valueOrNull ??
            const <ShopActivityEntry>[];

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _KpiCard(label: 'Followers', value: '${shop.followerCount}'),
            _KpiCard(label: 'Products', value: '${shop.productCount}'),
            _KpiCard(label: 'Views', value: '${shop.viewCount}'),
            _KpiCard(label: 'Pending Orders', value: '$pendingOrders'),
            _KpiCard(
              label: 'Completed Rev.',
              value: '\$${revenue.toStringAsFixed(0)}',
            ),
            _KpiCard(
              label: 'Rating',
              value: shop.ratingCount > 0
                  ? shop.ratingAvg.toStringAsFixed(1)
                  : '-',
            ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: () => _postUpdate(context, ref),
          icon: const Icon(Icons.campaign_outlined),
          label: const Text('Post Shop Update / Announcement'),
        ),
        if (lowStock.isNotEmpty) ...[
          const SizedBox(height: 16),
          DepthCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        color: Colors.orange, size: 20),
                    const SizedBox(width: 6),
                    Text(
                      'Low / Out of Stock Alerts (${lowStock.length})',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final p in lowStock.take(5))
                  Text(
                    '• ${p.title}: ${p.stock} left',
                    style: TextStyle(color: palette.textSecondary),
                  ),
              ],
            ),
          ),
        ],
        if (analytics.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Recent Daily Analytics',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          for (final d in analytics.take(7))
            ListTile(
              dense: true,
              title: Text(d.date),
              subtitle: Text(
                  '${d.views} views • ${d.clicks} clicks • ${d.newFollowers} new followers'),
              trailing: Text('\$${d.revenueUsd.toStringAsFixed(0)}'),
            ),
        ],
        const SizedBox(height: 16),
        Text('Activity Log',
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        if (activity.isEmpty)
          Text('No activity recorded yet.',
              style: TextStyle(color: palette.textSecondary))
        else
          for (final a in activity.take(15))
            ListTile(
              dense: true,
              leading: const Icon(Icons.history_rounded, size: 18),
              title: Text(a.summary),
              subtitle: Text(a.action),
            ),
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final width = (MediaQuery.of(context).size.width - 48) / 3;
    return SizedBox(
      width: width.clamp(100, 220),
      child: DepthCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: context.palette.brand,
                  ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                color: context.palette.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 2. Product Management ───────────────────────────────────────────────────

class _ProductsManageTab extends ConsumerStatefulWidget {
  const _ProductsManageTab({required this.shop});
  final Shop shop;

  @override
  ConsumerState<_ProductsManageTab> createState() => _ProductsManageTabState();
}

class _ProductsManageTabState extends ConsumerState<_ProductsManageTab> {
  String _statusFilter = 'all';

  Future<void> _openEditor({ShopProduct? existing}) async {
    final cats =
        ref.read(shopCategoriesProvider(widget.shop.id)).valueOrNull ?? [];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ProductEditorSheet(
        shop: widget.shop,
        categories: cats,
        existing: existing,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final productsAsync = ref.watch(
      shopProductsProvider((shopId: widget.shop.id, publishedOnly: false)),
    );

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.add),
        label: const Text('Add Product'),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              children: [
                for (final st in ['all', 'published', 'draft', 'archived']) ...[
                  ChoiceChip(
                    label: Text(st.toUpperCase()),
                    selected: _statusFilter == st,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _statusFilter = st),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Expanded(
            child: productsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (raw) {
                final items = _statusFilter == 'all'
                    ? raw
                    : raw.where((p) => p.status == _statusFilter).toList();
                if (items.isEmpty) {
                  return const Center(child: Text('No products yet.'));
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 90),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final p = items[i];
                    return DepthCard(
                      padding: const EdgeInsets.all(10),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(p.title,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          '\$${p.effectivePriceUsd.toStringAsFixed(2)} • Stock: ${p.stock} • ${p.status.toUpperCase()}',
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) async {
                            final repo =
                                ref.read(shopProductRepositoryProvider);
                            if (v == 'edit') {
                              await _openEditor(existing: p);
                            } else if (v == 'publish' ||
                                v == 'draft' ||
                                v == 'archived') {
                              await repo.setProductStatus(
                                p,
                                v == 'publish' ? 'published' : v,
                              );
                            } else if (v == 'delete') {
                              await repo.deleteProduct(p);
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                                value: 'edit', child: Text('Edit')),
                            const PopupMenuItem(
                                value: 'publish', child: Text('Publish')),
                            const PopupMenuItem(
                                value: 'draft', child: Text('Move to Draft')),
                            const PopupMenuItem(
                                value: 'archived', child: Text('Archive')),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Delete',
                                  style: TextStyle(color: palette.negative)),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductEditorSheet extends ConsumerStatefulWidget {
  const _ProductEditorSheet({
    required this.shop,
    required this.categories,
    this.existing,
  });

  final Shop shop;
  final List<ShopCategory> categories;
  final ShopProduct? existing;

  @override
  ConsumerState<_ProductEditorSheet> createState() =>
      _ProductEditorSheetState();
}

class _ProductEditorSheetState extends ConsumerState<_ProductEditorSheet> {
  late final TextEditingController _title;
  late final TextEditingController _desc;
  late final TextEditingController _price;
  late final TextEditingController _discount;
  late final TextEditingController _stock;
  late final TextEditingController _sku;
  late final TextEditingController _tags;
  late String _globalCat;
  String? _shopCatId;
  String _status = 'published';
  bool _featured = false;
  final List<Uint8List> _newImages = [];
  Uint8List? _newVideoBytes;
  bool _removeVideo = false;
  late final List<ProductVariant> _variants;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _title = TextEditingController(text: e?.title ?? '');
    _desc = TextEditingController(text: e?.description ?? '');
    _price = TextEditingController(
      text: e != null ? e.priceUsd.toStringAsFixed(2) : '',
    );
    _discount = TextEditingController(
      text: e?.discountPriceUsd != null
          ? e!.discountPriceUsd!.toStringAsFixed(2)
          : '',
    );
    _stock = TextEditingController(text: '${e?.stock ?? 10}');
    _sku = TextEditingController(text: e?.sku ?? '');
    _tags = TextEditingController(text: e?.tags.join(', ') ?? '');
    final rawGlobal = e?.globalCategory ?? widget.shop.category;
    _globalCat = kShopGlobalCategories.contains(rawGlobal)
        ? rawGlobal
        : kShopGlobalCategories.first;
    _shopCatId = e?.shopCategoryId;
    _status = e?.status ?? 'published';
    _featured = e?.isFeatured ?? false;
    _variants = List<ProductVariant>.from(e?.variants ?? const []);
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _price.dispose();
    _discount.dispose();
    _stock.dispose();
    _sku.dispose();
    _tags.dispose();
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
      mediaLabel: 'product image',
    )) {
      return;
    }
    final bytes = await picked.readAsBytes();
    if (mounted) setState(() => _newImages.add(bytes));
  }

  Future<void> _pickVideo() async {
    final picked = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (picked == null || !mounted) return;
    if (rejectOversizedMedia(
      context,
      picked,
      maxBytes: MediaSizeLimits.postMaxVideoBytes,
      mediaLabel: 'product video',
    )) {
      return;
    }
    final bytes = await picked.readAsBytes();
    if (mounted) {
      setState(() {
        _newVideoBytes = bytes;
        _removeVideo = false;
      });
    }
  }

  bool get _hasVideoAttached {
    if (_removeVideo) return false;
    if (_newVideoBytes != null) return true;
    final existing = widget.existing?.videoUrl;
    return existing != null && existing.trim().isNotEmpty;
  }

  Future<void> _addVariantDialog() async {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController(text: _price.text.trim());
    final stockCtrl = TextEditingController(text: '5');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Product Variant'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Option Name (e.g. Size M, Red)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: priceCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Price (USD)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: stockCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Stock',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Add')),
        ],
      ),
    );
    final name = nameCtrl.text.trim();
    final price = double.tryParse(priceCtrl.text.trim()) ?? 0.0;
    final stock = int.tryParse(stockCtrl.text.trim()) ?? 0;
    nameCtrl.dispose();
    priceCtrl.dispose();
    stockCtrl.dispose();
    if (ok != true || name.isEmpty || !mounted) return;
    setState(() {
      _variants.add(ProductVariant(name: name, priceUsd: price, stock: stock));
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final price = double.tryParse(_price.text.trim()) ?? -1;
    final discount = double.tryParse(_discount.text.trim());
    final stock = int.tryParse(_stock.text.trim()) ?? 0;
    if (_title.text.trim().isEmpty || price < 0) {
      AnimatedToast.show(context,
          message: 'Enter a valid title and price.', tone: ToastTone.error);
      return;
    }
    setState(() => _saving = true);
    final tags = _tags.text
        .split(',')
        .map((t) => t.trim().replaceFirst('#', ''))
        .where((t) => t.isNotEmpty)
        .toList();
    try {
      final repo = ref.read(shopProductRepositoryProvider);
      if (widget.existing == null) {
        await repo.createProduct(
          shop: widget.shop,
          title: _title.text,
          description: _desc.text,
          priceUsd: price,
          discountPriceUsd: discount,
          stock: stock,
          sku: _sku.text,
          shopCategoryId: _shopCatId,
          globalCategory: _globalCat,
          tags: tags,
          variants: _variants,
          status: _status,
          isFeatured: _featured,
          imageBytesList: _newImages,
          videoBytes: _newVideoBytes,
        );
      } else {
        await repo.updateProduct(
          existing: widget.existing!,
          title: _title.text,
          description: _desc.text,
          priceUsd: price,
          discountPriceUsd: discount,
          stock: stock,
          sku: _sku.text,
          shopCategoryId: _shopCatId,
          globalCategory: _globalCat,
          tags: tags,
          variants: _variants,
          status: _status,
          isFeatured: _featured,
          newImageBytes: _newImages,
          videoBytes: _newVideoBytes,
          removeVideo: _removeVideo,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      AnimatedToast.show(context,
          message: widget.existing == null
              ? 'Product added!'
              : 'Product updated!',
          tone: ToastTone.success);
    } catch (e) {
      if (!mounted) return;
      AnimatedToast.show(context, message: e.toString(), tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.existing == null ? 'Add Product' : 'Edit Product',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _title,
            maxLength: 140,
            decoration: const InputDecoration(
              labelText: 'Title',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _desc,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Description',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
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
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _discount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Sale Price',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _stock,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Stock Qty',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _sku,
                  decoration: const InputDecoration(
                    labelText: 'SKU (optional)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _globalCat,
            decoration: const InputDecoration(
              labelText: 'Global Category',
              border: OutlineInputBorder(),
            ),
            items: kShopGlobalCategories
                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _globalCat = v);
            },
          ),
          if (widget.categories.isNotEmpty) ...[
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              initialValue: _shopCatId,
              decoration: const InputDecoration(
                labelText: 'Shop Shelf / Category',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem(value: null, child: Text('None')),
                ...widget.categories.map(
                  (c) => DropdownMenuItem(value: c.id, child: Text(c.name)),
                ),
              ],
              onChanged: (v) => setState(() => _shopCatId = v),
            ),
          ],
          const SizedBox(height: 8),
          TextField(
            controller: _tags,
            decoration: const InputDecoration(
              labelText: 'Tags (comma separated)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _status,
                  decoration: const InputDecoration(
                    labelText: 'Status',
                    border: OutlineInputBorder(),
                  ),
                  items: const ['published', 'draft', 'archived']
                      .map((s) =>
                          DropdownMenuItem(value: s, child: Text(s.toUpperCase())))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _status = v);
                  },
                ),
              ),
              const SizedBox(width: 10),
              FilterChip(
                label: const Text('Featured'),
                selected: _featured,
                onSelected: (v) => setState(() => _featured = v),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < _variants.length; i++)
                InputChip(
                  label: Text(
                    '${_variants[i].name} · \$${_variants[i].priceUsd.toStringAsFixed(2)} (${_variants[i].stock})',
                  ),
                  onDeleted: () => setState(() => _variants.removeAt(i)),
                ),
              ActionChip(
                avatar: const Icon(Icons.add, size: 16),
                label: const Text('Add Variant'),
                onPressed: _addVariantDialog,
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _pickImage,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: Text(_newImages.isEmpty
                ? 'Add Product Image'
                : 'Add More (${_newImages.length} selected)'),
          ),
          const SizedBox(height: 10),
          // Optional product video — surfaces in the shop profile "Videos" tab.
          OutlinedButton.icon(
            onPressed: _saving ? null : _pickVideo,
            icon: const Icon(Icons.videocam_outlined),
            label: Text(_hasVideoAttached
                ? 'Change Product Video'
                : 'Add Product Video'),
          ),
          if (_newVideoBytes != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Icon(Icons.movie_creation_outlined,
                      size: 16, color: context.palette.brand),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'New video ready (${(_newVideoBytes!.length / 1048576).toStringAsFixed(1)} MB) — uploads on save',
                      style: TextStyle(
                          fontSize: 12, color: context.palette.textSecondary),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Remove new video',
                    icon: const Icon(Icons.close_rounded, size: 16),
                    onPressed: () => setState(() => _newVideoBytes = null),
                  ),
                ],
              ),
            )
          else if (_hasVideoAttached)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Icon(Icons.check_circle_rounded,
                      size: 16, color: context.palette.positive),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      'A video is attached to this product',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _removeVideo = true;
                      _newVideoBytes = null;
                    }),
                    child: const Text('Remove'),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save Product'),
          ),
        ],
      ),
    );
  }
}

// ── 3. Category Management ──────────────────────────────────────────────────

class _CategoriesManageTab extends ConsumerWidget {
  const _CategoriesManageTab({required this.shop});
  final Shop shop;

  Future<void> _addCategory(BuildContext context, WidgetRef ref, int count) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Shop Category'),
        content: TextField(
          controller: ctrl,
          maxLength: 60,
          decoration: const InputDecoration(
            labelText: 'Category name',
            hintText: 'e.g. Summer Drops',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Create')),
        ],
      ),
    );
    final name = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || name.isEmpty) return;
    await ref.read(shopProductRepositoryProvider).createCategory(
          shopId: shop.id,
          name: name,
          sortOrder: count,
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catsAsync = ref.watch(shopCategoriesProvider(shop.id));
    return catsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (cats) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _addCategory(context, ref, cats.length),
          icon: const Icon(Icons.add),
          label: const Text('Add Category'),
        ),
        body: cats.isEmpty
            ? const Center(child: Text('No custom categories yet.'))
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
                itemCount: cats.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final c = cats[i];
                  return DepthCard(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(c.name,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${c.productCount} products'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: c.isActive,
                            onChanged: (v) => ref
                                .read(shopProductRepositoryProvider)
                                .updateCategory(categoryId: c.id, isActive: v),
                          ),
                          IconButton(
                            icon: Icon(Icons.delete_outline,
                                color: context.palette.negative),
                            onPressed: () => ref
                                .read(shopProductRepositoryProvider)
                                .deleteCategory(c.id),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

// ── 4. Orders / Inquiries ───────────────────────────────────────────────────

class _OrdersManageTab extends ConsumerWidget {
  const _OrdersManageTab({required this.shop});
  final Shop shop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersAsync = ref.watch(shopOrdersProvider(shop.id));
    return ordersAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (orders) {
        if (orders.isEmpty) {
          return const Center(child: Text('No shop orders yet.'));
        }
        return ListView.separated(
          padding: const EdgeInsets.all(14),
          itemCount: orders.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            final o = orders[i];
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
                          color: context.palette.brand,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  Text('Buyer: ${o.buyerName} • ${o.status.toUpperCase()}'),
                  if (o.note.isNotEmpty)
                    Text('Note: ${o.note}',
                        style: TextStyle(
                            color: context.palette.textSecondary,
                            fontStyle: FontStyle.italic)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (o.status == 'requested') ...[
                        FilledButton(
                          onPressed: () => ref
                              .read(shopOrderRepositoryProvider)
                              .updateOrderStatus(o, 'accepted'),
                          child: const Text('Accept'),
                        ),
                        OutlinedButton(
                          onPressed: () => ref
                              .read(shopOrderRepositoryProvider)
                              .updateOrderStatus(o, 'declined'),
                          child: const Text('Decline'),
                        ),
                      ],
                      if (o.status == 'accepted')
                        FilledButton(
                          onPressed: () => ref
                              .read(shopOrderRepositoryProvider)
                              .updateOrderStatus(o, 'completed'),
                          child: const Text('Mark Completed'),
                        ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final uid = ref.read(shopCurrentUidProvider);
                          final convId = await ref
                              .read(chatRepositoryProvider)
                              .ensureDirectConversation(
                                firstUid: uid,
                                secondUid: o.buyerUid,
                              );
                          if (!context.mounted) return;
                          context.push('/messaging/chat/$convId',
                              extra: {'targetUid': o.buyerUid});
                        },
                        icon: const Icon(Icons.chat_bubble_outline, size: 16),
                        label: const Text('Chat'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ── 5. Promotions / Offers / QR / Verification ──────────────────────────────

class _PromotionsManageTab extends ConsumerWidget {
  const _PromotionsManageTab({required this.shop});
  final Shop shop;

  Future<void> _addPromo(BuildContext context, WidgetRef ref) async {
    final titleCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final pctCtrl = TextEditingController(text: '10');
    var type = 'coupon';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Create Promotion'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(
                    labelText: 'Type', border: OutlineInputBorder()),
                items: const ['coupon', 'banner', 'announcement', 'story']
                    .map((t) =>
                        DropdownMenuItem(value: t, child: Text(t.toUpperCase())))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setLocal(() => type = v);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                    labelText: 'Title', border: OutlineInputBorder()),
              ),
              if (type == 'coupon') ...[
                const SizedBox(height: 8),
                TextField(
                  controller: codeCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Coupon Code', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: pctCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Discount %', border: OutlineInputBorder()),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Create')),
          ],
        ),
      ),
    );
    final title = titleCtrl.text.trim();
    final code = codeCtrl.text.trim();
    final pct = int.tryParse(pctCtrl.text.trim()) ?? 0;
    titleCtrl.dispose();
    codeCtrl.dispose();
    pctCtrl.dispose();
    if (ok != true || title.isEmpty) return;
    await ref.read(shopOrderRepositoryProvider).createPromotion(
          shopId: shop.id,
          type: type,
          title: title,
          code: code,
          discountPercent: pct,
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final promos = ref
            .watch(shopPromotionsProvider((shopId: shop.id, activeOnly: false)))
            .valueOrNull ??
        const <ShopPromotion>[];
    final shopUrl = 'https://postgram.app/shops/${shop.handle}';

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        DepthCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: QrImageView(data: shopUrl, size: 76),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Shareable Shop Link & QR',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(shopUrl, style: const TextStyle(fontSize: 12)),
                    const SizedBox(height: 6),
                    FilledButton.tonalIcon(
                      onPressed: () => SharePlus.instance.share(
                        ShareParams(
                          text: 'Visit ${shop.name} on Postgram: $shopUrl',
                        ),
                      ),
                      icon: const Icon(Icons.share_rounded, size: 16),
                      label: const Text('Share'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          tileColor: context.palette.surface,
          leading: const Icon(Icons.verified_outlined),
          title: Text(shop.isVerified
              ? 'Shop is Verified'
              : (shop.verificationRequested
                  ? 'Verification Requested'
                  : 'Request Verified Badge')),
          trailing: shop.isVerified || shop.verificationRequested
              ? null
              : FilledButton(
                  onPressed: () => ref
                      .read(shopRepositoryProvider)
                      .requestVerification(shop),
                  child: const Text('Request'),
                ),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          title: const Text('Boost Shop Visibility'),
          subtitle:
              const Text('Increases priority weight in Nearby & Trending'),
          value: shop.isBoosted,
          onChanged: (v) => ref
              .read(shopRepositoryProvider)
              .updateShop(shop: shop, isBoosted: v),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () => _addPromo(context, ref),
          icon: const Icon(Icons.local_offer_outlined),
          label: const Text('Create Offer / Coupon / Banner'),
        ),
        const SizedBox(height: 12),
        for (final pr in promos)
          ListTile(
            title: Text(pr.title),
            subtitle: Text(
              '${pr.type.toUpperCase()}${pr.code.isNotEmpty ? ' • Code: ${pr.code} (${pr.discountPercent}% off)' : ''}',
            ),
            trailing: IconButton(
              icon: Icon(Icons.delete_outline, color: context.palette.negative),
              onPressed: () => ref
                  .read(shopOrderRepositoryProvider)
                  .deletePromotion(pr.id),
            ),
          ),
      ],
    );
  }
}

// ── 6. Staff / Roles ────────────────────────────────────────────────────────

class _StaffManageTab extends ConsumerWidget {
  const _StaffManageTab({required this.shop});
  final Shop shop;

  Future<void> _invite(BuildContext context, WidgetRef ref) async {
    final uidCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    var role = 'editor';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Add Shop Staff'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: uidCtrl,
                decoration: const InputDecoration(
                    labelText: 'User ID (UID)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                    labelText: 'Display Name', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: role,
                decoration: const InputDecoration(
                    labelText: 'Role', border: OutlineInputBorder()),
                items: const ['manager', 'editor']
                    .map((r) =>
                        DropdownMenuItem(value: r, child: Text(r.toUpperCase())))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setLocal(() => role = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Add')),
          ],
        ),
      ),
    );
    final uid = uidCtrl.text.trim();
    final name = nameCtrl.text.trim();
    uidCtrl.dispose();
    nameCtrl.dispose();
    if (ok != true || uid.isEmpty) return;
    await ref.read(shopOrderRepositoryProvider).addOrUpdateStaff(
          shopId: shop.id,
          userId: uid,
          displayName: name,
          role: role,
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staffAsync = ref.watch(shopStaffProvider(shop.id));
    return staffAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (staff) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _invite(context, ref),
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const Text('Add Staff'),
        ),
        body: ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
          itemCount: staff.length,
          itemBuilder: (_, i) {
            final m = staff[i];
            return ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(m.displayName),
              subtitle: Text('${m.role.toUpperCase()} • ${m.userId}'),
              trailing: m.role == 'owner'
                  ? null
                  : IconButton(
                      icon: Icon(Icons.remove_circle_outline,
                          color: context.palette.negative),
                      onPressed: () => ref
                          .read(shopOrderRepositoryProvider)
                          .removeStaff(shop.id, m.userId),
                    ),
            );
          },
        ),
      ),
    );
  }
}

// ── 7. Monitoring & Lifecycle Control ───────────────────────────────────────

class _SettingsControlTab extends ConsumerWidget {
  const _SettingsControlTab({required this.shop});
  final Shop shop;

  Future<void> _editProfile(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController(text: shop.name);
    final descCtrl = TextEditingController(text: shop.description);
    final addrCtrl = TextEditingController(text: shop.address);
    final hoursCtrl = TextEditingController(text: shop.openingHours);
    final phoneCtrl = TextEditingController(text: shop.contactPhone);
    final emailCtrl = TextEditingController(text: shop.contactEmail);
    final webCtrl = TextEditingController(text: shop.website);
    final policyCtrl = TextEditingController(text: shop.policies);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Shop Profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Shop Name', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                      labelText: 'Description', border: OutlineInputBorder())),
              if (shop.isPhysical) ...[
                const SizedBox(height: 8),
                TextField(
                    controller: addrCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Address', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(
                    controller: hoursCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Opening Hours',
                        border: OutlineInputBorder())),
              ],
              const SizedBox(height: 8),
              TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Phone', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(
                  controller: emailCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Email', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(
                  controller: webCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Website', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(
                  controller: policyCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                      labelText: 'Policies', border: OutlineInputBorder())),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Save')),
        ],
      ),
    );
    final name = nameCtrl.text.trim();
    final desc = descCtrl.text.trim();
    final addr = addrCtrl.text.trim();
    final hours = hoursCtrl.text.trim();
    final phone = phoneCtrl.text.trim();
    final email = emailCtrl.text.trim();
    final web = webCtrl.text.trim();
    final policy = policyCtrl.text.trim();
    nameCtrl.dispose();
    descCtrl.dispose();
    addrCtrl.dispose();
    hoursCtrl.dispose();
    phoneCtrl.dispose();
    emailCtrl.dispose();
    webCtrl.dispose();
    policyCtrl.dispose();
    if (ok != true || name.length < 2 || !context.mounted) return;
    await ref.read(shopRepositoryProvider).updateShop(
          shop: shop,
          name: name,
          description: desc,
          address: addr,
          openingHours: hours,
          contactPhone: phone,
          contactEmail: email,
          website: web,
          policies: policy,
        );
    if (!context.mounted) return;
    AnimatedToast.show(context,
        message: 'Shop profile updated!', tone: ToastTone.success);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        ListTile(
          leading: const Icon(Icons.edit_outlined),
          title: const Text('Edit Shop Profile'),
          subtitle: const Text('Name, description, hours, contact & policies'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _editProfile(context, ref),
        ),
        const Divider(),
        ListTile(
          title: const Text('Current Status'),
          subtitle: Text(shop.status.toUpperCase()),
          leading: const Icon(Icons.info_outline_rounded),
        ),
        const Divider(),
        ListTile(
          leading: Icon(shop.isClosed
              ? Icons.play_circle_outline_rounded
              : Icons.pause_circle_outline_rounded),
          title: Text(shop.isClosed ? 'Reopen Shop' : 'Temporarily Close Shop'),
          subtitle: Text(shop.isClosed
              ? 'Make your shop open for orders again.'
              : 'Visitors will see a temporarily closed notice.'),
          onTap: () => ref
              .read(shopRepositoryProvider)
              .setShopStatus(shop, shop.isClosed ? 'active' : 'closed'),
        ),
        ListTile(
          leading: const Icon(Icons.visibility_off_outlined),
          title: const Text('Deactivate Shop'),
          subtitle: const Text('Hide this shop from public discovery feeds.'),
          onTap: () => ref
              .read(shopRepositoryProvider)
              .setShopStatus(shop, 'deactivated'),
        ),
        const Divider(),
        ListTile(
          leading: Icon(Icons.delete_forever_rounded, color: palette.negative),
          title: Text('Delete Shop Permanently',
              style: TextStyle(color: palette.negative)),
          subtitle: const Text('Releases @handle and deletes shop record.'),
          onTap: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Delete Shop?'),
                content: Text(
                    'Permanently delete "${shop.name}" (@${shop.handle})? This cannot be undone.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: palette.negative),
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: const Text('Delete'),
                  ),
                ],
              ),
            );
            if (ok != true || !context.mounted) return;
            await ref.read(shopRepositoryProvider).deleteShop(shop);
            if (!context.mounted) return;
            ref.read(activeShopIdProvider.notifier).state = null;
            context.go('/shops');
          },
        ),
      ],
    );
  }
}
