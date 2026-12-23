import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/effects/feedback_effects.dart';
import 'package:postgram/core/effects/progressive_image.dart';
import 'package:postgram/core/effects/skeleton_shimmer.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/features/shop/models/shop_models.dart';
import 'package:postgram/features/shop/providers/shop_commerce_providers.dart';
import 'package:postgram/features/shop/providers/shop_providers.dart';
import 'package:postgram/features/shop/services/geo_service.dart';
import 'package:postgram/features/shop/widgets/shop_widgets.dart';

class ShopHomeScreen extends ConsumerStatefulWidget {
  const ShopHomeScreen({super.key});

  @override
  ConsumerState<ShopHomeScreen> createState() => _ShopHomeScreenState();
}

class _ShopHomeScreenState extends ConsumerState<ShopHomeScreen> {
  static const _tabs = ['Following', 'Nearby', 'Categories', 'Trending'];
  static const _radii = [5.0, 15.0, 50.0, 150.0];

  final _scrollController = ScrollController();
  final _searchController = TextEditingController();

  String _activeTab = 'Trending';
  String _selectedCategory = 'All';
  double _selectedRadiusKm = 15.0;
  String _query = '';
  bool _locationBannerDismissed = false;
  bool _gridView = true;
  bool _savedOnly = false;

  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  String? _error;

  final List<Shop> _shops = [];
  final List<ShopProduct> _products = [];
  final Set<String> _seenShopIds = {};
  final Set<String> _seenProductIds = {};
  DocumentSnapshot<Map<String, dynamic>>? _lastShopDoc;
  DocumentSnapshot<Map<String, dynamic>>? _lastProductDoc;
  int _seed = DateTime.now().millisecondsSinceEpoch;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load(reset: true));
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_loading || _loadingMore || !_hasMore) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent * 0.8) {
      _load(reset: false);
    }
  }

  Future<void> _load({required bool reset}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
        _shops.clear();
        _products.clear();
        _seenShopIds.clear();
        _seenProductIds.clear();
        _lastShopDoc = null;
        _lastProductDoc = null;
        _seed = DateTime.now().millisecondsSinceEpoch;
      });
    } else {
      setState(() => _loadingMore = true);
    }

    try {
      final uid = ref.read(shopCurrentUidProvider);
      final location = ref.read(userGeoLocationProvider);
      final page = await ref.read(shopFeedRepositoryProvider).fetchRankedFeed(
            currentUid: uid,
            tab: _activeTab,
            category: _activeTab == 'Categories' ? _selectedCategory : null,
            userLocation: location,
            maxRadiusKm: _activeTab == 'Nearby' ? _selectedRadiusKm : null,
            seenShopIds: _seenShopIds,
            seenProductIds: _seenProductIds,
            lastShopDoc: reset ? null : _lastShopDoc,
            lastProductDoc: reset ? null : _lastProductDoc,
            seed: _seed,
          );
      if (!mounted) return;
      setState(() {
        for (final s in page.shops) {
          _seenShopIds.add(s.id);
          _shops.add(s);
        }
        for (final p in page.products) {
          _seenProductIds.add(p.id);
          _products.add(p);
        }
        _lastShopDoc = page.lastShopDoc;
        _lastProductDoc = page.lastProductDoc;
        _hasMore = page.hasMore;
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  Future<void> _promptManualLocation() async {
    final latCtrl = TextEditingController();
    final lngCtrl = TextEditingController();
    final labelCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set Location for Nearby'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: labelCtrl,
              decoration: const InputDecoration(
                labelText: 'City / Area',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: latCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true, signed: true),
                    decoration: const InputDecoration(
                      labelText: 'Latitude',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: lngCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true, signed: true),
                    decoration: const InputDecoration(
                      labelText: 'Longitude',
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
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    final lat = double.tryParse(latCtrl.text.trim());
    final lng = double.tryParse(lngCtrl.text.trim());
    final label = labelCtrl.text.trim();
    latCtrl.dispose();
    lngCtrl.dispose();
    labelCtrl.dispose();
    if (ok != true || lat == null || lng == null || !mounted) return;
    ref.read(userGeoLocationProvider.notifier).state =
        UserGeoLocation(lat: lat, lng: lng, label: label);
    AnimatedToast.show(
      context,
      message: 'Location set to ${label.isEmpty ? "custom coordinates" : label}',
      tone: ToastTone.success,
    );
    _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final userLoc = ref.watch(userGeoLocationProvider);
    final q = _query.trim().toLowerCase();

    final visibleShops = q.isEmpty
        ? _shops
        : _shops
            .where((s) =>
                s.name.toLowerCase().contains(q) ||
                s.handle.toLowerCase().contains(q) ||
                s.category.toLowerCase().contains(q))
            .toList();
    final wishlist = ref.watch(shopWishlistProvider);
    final cartCount = ref.watch(shopCartCountProvider);
    final visibleProducts = _products.where((p) {
      if (_savedOnly && !wishlist.contains(p.id)) return false;
      if (q.isEmpty) return true;
      return p.title.toLowerCase().contains(q) ||
          p.description.toLowerCase().contains(q) ||
          p.shopName.toLowerCase().contains(q) ||
          p.globalCategory.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const AppBarTitleWithLogo(child: Text('Shops')),
        actions: [
          IconButton(
            tooltip: 'My Orders',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => context.push('/shops/orders'),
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
            tooltip: 'Switch Identity / My Shops',
            icon: const Icon(Icons.swap_horiz_rounded),
            onPressed: () => showMultiShopSwitcher(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          const MarketShopSwitcherBanner(isShopActive: true),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
            child: TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search shops, @handles, products...',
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
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              itemCount: _tabs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final tab = _tabs[i];
                return ChoiceChip(
                  label: Text(tab),
                  selected: _activeTab == tab,
                  showCheckmark: false,
                  onSelected: (_) {
                    if (_activeTab == tab) return;
                    setState(() => _activeTab = tab);
                    _load(reset: true);
                  },
                );
              },
            ),
          ),
          if (_activeTab == 'Categories')
            SizedBox(
              height: 42,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                itemCount: kShopGlobalCategories.length + 1,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final cat =
                      i == 0 ? 'All' : kShopGlobalCategories[i - 1];
                  return ChoiceChip(
                    label: Text(cat),
                    selected: _selectedCategory == cat,
                    onSelected: (_) {
                      setState(() => _selectedCategory = cat);
                      _load(reset: true);
                    },
                  );
                },
              ),
            ),
          if (_activeTab == 'Nearby') ...[
            if (userLoc == null && !_locationBannerDismissed)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: palette.brandSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.location_on_outlined,
                          color: palette.brand, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Set your location to discover nearest shops.',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                      TextButton(
                        onPressed: _promptManualLocation,
                        child: const Text('Set'),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 16),
                        onPressed: () =>
                            setState(() => _locationBannerDismissed = true),
                      ),
                    ],
                  ),
                ),
              )
            else if (userLoc != null)
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  itemCount: _radii.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final r = _radii[i];
                    return ChoiceChip(
                      label: Text('Within ${r.round()} km'),
                      selected: _selectedRadiusKm == r,
                      onSelected: (_) {
                        setState(() => _selectedRadiusKm = r);
                        _load(reset: true);
                      },
                    );
                  },
                ),
              ),
          ],
          Expanded(
            child: _buildBody(visibleShops, visibleProducts, palette),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    List<Shop> shops,
    List<ShopProduct> products,
    Palette palette,
  ) {
    if (_loading) {
      return ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: 5,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => const SkeletonShimmer(
          width: double.infinity,
          height: 108,
          borderRadius: 16,
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_outlined,
                  size: 48, color: palette.textMuted),
              const SizedBox(height: 10),
              Text(
                'Could not load shops',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () => _load(reset: true),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (shops.isEmpty && products.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.store_mall_directory_outlined,
                  size: 56, color: palette.textMuted),
              const SizedBox(height: 12),
              Text(
                _activeTab == 'Following'
                    ? 'No followed shops yet'
                    : 'No shops or products found',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                _activeTab == 'Following'
                    ? 'Follow digital or physical shops to see their latest drops first.'
                    : 'Be the first to launch your own branded shop on Postgram.',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => context.push('/shops/create'),
                icon: const Icon(Icons.add_business_rounded),
                label: const Text('Create a Shop'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: palette.brand,
      onRefresh: () => _load(reset: true),
      child: ListView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
        children: [
          if (shops.isNotEmpty) ...[
            Text(
              _activeTab == 'Nearby' ? 'Shops Near You' : 'Featured Shops',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 132,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: shops.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final shop = shops[i];
                  return ShopCard(
                    shop: shop,
                    onTap: () => context.push('/shops/${shop.id}'),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (products.isNotEmpty) ...[
            Row(
              children: [
                Text(
                  _savedOnly ? 'Saved Products' : 'Products',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                FilterChip(
                  label: const Text('Saved'),
                  avatar: Icon(
                    _savedOnly ? Icons.favorite_rounded : Icons.favorite_border,
                    size: 16,
                  ),
                  selected: _savedOnly,
                  onSelected: (v) => setState(() => _savedOnly = v),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: _gridView ? 'List view' : 'Grid view',
                  icon: Icon(
                    _gridView
                        ? Icons.view_list_rounded
                        : Icons.grid_view_rounded,
                  ),
                  onPressed: () => setState(() => _gridView = !_gridView),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_gridView)
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.72,
                ),
                itemCount: products.length,
                itemBuilder: (_, i) {
                  final p = products[i];
                  return _ProductGridTile(
                    product: p,
                    onTap: () =>
                        context.push('/shops/${p.shopId}/products/${p.id}'),
                  );
                },
              )
            else
              for (final p in products) ...[
                ShopProductCard(
                  product: p,
                  onTap: () =>
                      context.push('/shops/${p.shopId}/products/${p.id}'),
                ),
                const SizedBox(height: 10),
              ],
          ],
          if (_loadingMore)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: SkeletonShimmer(
                width: double.infinity,
                height: 92,
                borderRadius: 16,
              ),
            ),
        ],
      ),
    );
  }
}

class _ProductGridTile extends ConsumerWidget {
  const _ProductGridTile({required this.product, required this.onTap});

  final ShopProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final saved = ref.watch(shopWishlistProvider).contains(product.id);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: palette.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (product.coverImageUrl != null)
                    ProgressiveImage(
                      url: product.coverImageUrl!,
                      width: double.infinity,
                      height: double.infinity,
                      borderRadius: 0,
                      cdnWidth: 400,
                    )
                  else
                    Container(
                      color: palette.brandSoft,
                      child: Icon(Icons.shopping_bag_outlined,
                          color: palette.brand, size: 32),
                    ),
                  if (product.hasDiscount)
                    Positioned(
                      top: 6,
                      left: 6,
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
                  Positioned(
                    top: 2,
                    right: 2,
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        saved
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 18,
                        color: saved ? palette.negative : Colors.white,
                      ),
                      onPressed: () => ref
                          .read(shopWishlistProvider.notifier)
                          .toggle(product.id),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  Text(
                    product.shopName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(fontSize: 11, color: palette.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        '\$${product.effectivePriceUsd.toStringAsFixed(2)}',
                        style: TextStyle(
                          color: palette.brand,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: product.isOutOfStock
                            ? null
                            : () {
                                ref
                                    .read(shopCartProvider.notifier)
                                    .addItem(product);
                                AnimatedToast.show(context,
                                    message: 'Added to cart',
                                    tone: ToastTone.success);
                              },
                        child: Icon(Icons.add_shopping_cart_rounded,
                            size: 18, color: palette.brand),
                      ),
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
