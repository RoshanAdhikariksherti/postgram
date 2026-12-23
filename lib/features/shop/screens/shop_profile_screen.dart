import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';
import 'package:postgram/core/effects/depth_surface.dart';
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
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Compact follower / product counters — 128400 -> "128.4K".
String _compactCount(int value) {
  if (value < 1000) return '$value';
  if (value < 1000000) {
    final k = value / 1000;
    final text = k >= 100 ? k.toStringAsFixed(0) : k.toStringAsFixed(1);
    return '${text.replaceAll(RegExp(r'\.0$'), '')}K';
  }
  final m = value / 1000000;
  final text = m >= 100 ? m.toStringAsFixed(0) : m.toStringAsFixed(1);
  return '${text.replaceAll(RegExp(r'\.0$'), '')}M';
}

class ShopProfileScreen extends ConsumerStatefulWidget {
  const ShopProfileScreen({super.key, required this.shopId});

  final String shopId;

  @override
  ConsumerState<ShopProfileScreen> createState() => _ShopProfileScreenState();
}

class _ShopProfileScreenState extends ConsumerState<ShopProfileScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  String? _selectedShopCategoryId;
  bool _recordedView = false;

  static const double _bannerHeight = 240;
  static const double _avatarSize = 84;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _openMessage(Shop shop) async {
    final uid = ref.read(shopCurrentUidProvider);
    if (uid.isEmpty) {
      AnimatedToast.show(context,
          message: 'Sign in to message this shop.', tone: ToastTone.error);
      return;
    }
    if (shop.ownerUid == uid) return;
    try {
      final convId = await ref
          .read(chatRepositoryProvider)
          .ensureDirectConversation(firstUid: uid, secondUid: shop.ownerUid);
      if (!mounted) return;
      context.push('/messaging/chat/$convId',
          extra: {'targetUid': shop.ownerUid});
    } catch (e) {
      if (!mounted) return;
      AnimatedToast.show(context,
          message: 'Could not open chat: $e', tone: ToastTone.error);
    }
  }

  void _showQrSheet(Shop shop) {
    final url = 'https://postgram.app/shops/${shop.handle}';
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(shop.name,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
              Text('@${shop.handle}',
                  style: TextStyle(color: context.palette.textSecondary)),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: QrImageView(data: url, size: 180),
              ),
              const SizedBox(height: 12),
              Text(url, style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => SharePlus.instance.share(
                  ShareParams(text: 'Check out ${shop.name} on Postgram: $url'),
                ),
                icon: const Icon(Icons.share_rounded),
                label: const Text('Share Shop Link'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMoreMenu(Shop shop, {required bool isOwner}) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.qr_code_2_rounded),
              title: const Text('QR code & share'),
              onTap: () {
                Navigator.of(ctx).pop();
                _showQrSheet(shop);
              },
            ),
            if (isOwner)
              ListTile(
                leading: const Icon(Icons.dashboard_outlined),
                title: const Text('Shop dashboard'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  context.push('/shops/${shop.id}/dashboard');
                },
              )
            else ...[
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Report shop'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await showShopReportDialog(
                    context,
                    ref,
                    targetType: 'shop',
                    targetId: shop.id,
                    label: shop.name,
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.block_rounded),
                title: const Text('Block shop'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await ref
                      .read(shopRepositoryProvider)
                      .blockShop(shop.id, block: true);
                  if (!mounted) return;
                  AnimatedToast.show(context,
                      message: 'Shop blocked from your feed',
                      tone: ToastTone.success);
                },
              ),
            ],
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddReview(Shop shop) async {
    var rating = 5;
    final commentCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Review ${shop.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final star = i + 1;
                  return IconButton(
                    icon: Icon(
                      star <= rating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: Colors.amber,
                      size: 30,
                    ),
                    onPressed: () => setLocal(() => rating = star),
                  );
                }),
              ),
              TextField(
                controller: commentCtrl,
                maxLines: 3,
                maxLength: 400,
                decoration: const InputDecoration(
                  labelText: 'Your review',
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
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
    final comment = commentCtrl.text.trim();
    commentCtrl.dispose();
    if (ok != true || !mounted) return;
    try {
      await ref
          .read(shopOrderRepositoryProvider)
          .addReview(shop: shop, rating: rating, comment: comment);
      if (!mounted) return;
      AnimatedToast.show(context,
          message: 'Review posted!', tone: ToastTone.success);
    } catch (e) {
      if (!mounted) return;
      AnimatedToast.show(context, message: e.toString(), tone: ToastTone.error);
    }
  }

  void _goBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/shops');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final uid = ref.watch(shopCurrentUidProvider);
    final shopAsync = ref.watch(shopDetailProvider(widget.shopId));
    final followingAsync = ref.watch(shopIsFollowingProvider(widget.shopId));

    return shopAsync.when(
      loading: () => const Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              SkeletonShimmer(
                  width: double.infinity, height: _bannerHeight, borderRadius: 0),
              SizedBox(height: 16),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: SkeletonShimmer(width: 220, height: 26, borderRadius: 8),
              ),
              SizedBox(height: 12),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: SkeletonShimmer(width: double.infinity, height: 60, borderRadius: 12),
              ),
            ],
          ),
        ),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('Shop')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Could not load shop: $e'),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () =>
                    ref.invalidate(shopDetailProvider(widget.shopId)),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      data: (shop) {
        if (shop == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Shop')),
            body: const Center(child: Text('This shop no longer exists.')),
          );
        }
        if (!_recordedView && shop.ownerUid != uid) {
          _recordedView = true;
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => ref.read(shopRepositoryProvider).recordShopView(shop.id),
          );
        }
        final isOwner = uid.isNotEmpty && shop.ownerUid == uid;
        final isFollowing = followingAsync.valueOrNull ?? false;
        final safeTop = MediaQuery.of(context).padding.top;

        return Scaffold(
          body: NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Banner with overlaid back / more buttons ──
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        SizedBox(
                          height: _bannerHeight,
                          child: shop.coverUrl != null &&
                                  shop.coverUrl!.isNotEmpty
                              ? ProgressiveImage(
                                  url: shop.coverUrl!,
                                  width: double.infinity,
                                  height: _bannerHeight,
                                  borderRadius: 0,
                                  cdnWidth: 1080,
                                )
                              : Container(
                                  color: palette.brandSoft,
                                  child: Center(
                                    child: Icon(
                                      shop.isPhysical
                                          ? Icons.storefront_rounded
                                          : Icons.language_rounded,
                                      size: 64,
                                      color: palette.brand
                                          .withValues(alpha: 0.6),
                                    ),
                                  ),
                                ),
                        ),
                        // Legibility gradient over the banner.
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.black.withValues(alpha: 0.34),
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: 0.18),
                                  ],
                                  stops: const [0.0, 0.5, 1.0],
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Floating back + more buttons.
                        Positioned(
                          top: safeTop + 8,
                          left: 12,
                          right: 12,
                          child: Row(
                            children: [
                              _CircleIconButton(
                                icon: Icons.arrow_back_rounded,
                                onTap: _goBack,
                              ),
                              const Spacer(),
                              if (shop.isBoosted)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: _PillBadge(
                                    label: 'Promoted',
                                    color: palette.brand,
                                  ),
                                ),
                              _CircleIconButton(
                                icon: Icons.more_horiz_rounded,
                                onTap: () =>
                                    _showMoreMenu(shop, isOwner: isOwner),
                              ),
                            ],
                          ),
                        ),
                        // Avatar overlapping the banner's bottom edge.
                        Positioned(
                          left: 16,
                          bottom: -_avatarSize * 0.42,
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: palette.background,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.12),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: _ShopLogo(shop: shop, size: _avatarSize),
                          ),
                        ),
                      ],
                    ),
                    if (shop.isClosed || shop.isSuspended)
                      Container(
                        width: double.infinity,
                        color: palette.negative.withValues(alpha: 0.14),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        child: Text(
                          shop.isSuspended
                              ? 'This shop is currently suspended by moderation.'
                              : 'This shop is temporarily closed.',
                          style: TextStyle(
                            color: palette.negative,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: _avatarSize * 0.42 + 8),
                          // Name + verification badge.
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  shop.name,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: palette.textPrimary,
                                      ),
                                ),
                              ),
                              if (shop.isVerified) ...[
                                const SizedBox(width: 5),
                                Icon(Icons.verified_rounded,
                                    size: 20, color: palette.brand),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          // Category tags line.
                          Text(
                            _shopTagLine(shop),
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 14),
                          // Stats + primary action row.
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              _StatColumn(
                                value: _compactCount(shop.followerCount),
                                label: 'Followers',
                              ),
                              _StatDivider(color: palette.border),
                              _StatColumn(
                                value: _compactCount(shop.productCount),
                                label: 'Products',
                              ),
                              if (shop.ratingCount > 0) ...[
                                _StatDivider(color: palette.border),
                                _StatColumn(
                                  value: shop.ratingAvg.toStringAsFixed(1),
                                  label: 'Rating',
                                  icon: Icons.star_rounded,
                                  iconColor: Colors.amber,
                                ),
                              ],
                              const Spacer(),
                              if (isOwner)
                                FilledButton.icon(
                                  onPressed: () =>
                                      context.push('/shops/${shop.id}/dashboard'),
                                  icon: const Icon(Icons.dashboard_rounded,
                                      size: 18),
                                  label: const Text('Manage'),
                                  style: FilledButton.styleFrom(
                                    shape: const StadiumBorder(),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 20, vertical: 12),
                                  ),
                                )
                              else
                                _FollowPill(
                                  isFollowing: isFollowing,
                                  onPressed: () => ref
                                      .read(shopRepositoryProvider)
                                      .toggleFollow(shop, follow: !isFollowing),
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          if (shop.description.isNotEmpty) ...[
                            Text(shop.description,
                                style: TextStyle(
                                    color: palette.textPrimary, height: 1.35)),
                            const SizedBox(height: 10),
                          ],
                          if (!isOwner)
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _openMessage(shop),
                                    icon: const Icon(
                                        Icons.chat_bubble_outline_rounded,
                                        size: 18),
                                    label: const Text('Message'),
                                    style: OutlinedButton.styleFrom(
                                      shape: const StadiumBorder(),
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 12),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _showQrSheet(shop),
                                    icon: const Icon(Icons.qr_code_2_rounded,
                                        size: 18),
                                    label: const Text('Share'),
                                    style: OutlinedButton.styleFrom(
                                      shape: const StadiumBorder(),
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 12),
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
              SliverPersistentHeader(
                pinned: true,
                delegate: _IconTabBarDelegate(
                  controller: _tabController,
                  tabs: const [
                    _IconTabData(Icons.grid_view_rounded, 'Products'),
                    _IconTabData(Icons.storefront_rounded, 'Posts'),
                    _IconTabData(Icons.play_circle_outline_rounded, 'Videos'),
                    _IconTabData(Icons.star_rounded, 'Reviews'),
                    _IconTabData(Icons.info_outline_rounded, 'About'),
                  ],
                ),
              ),
            ],
            body: TabBarView(
              controller: _tabController,
              children: [
                _ProductsTab(
                  shopId: shop.id,
                  selectedCategoryId: _selectedShopCategoryId,
                  onSelectCategory: (id) =>
                      setState(() => _selectedShopCategoryId = id),
                ),
                _PostsTab(shop: shop, isOwner: isOwner),
                _VideosTab(shopId: shop.id),
                _ReviewsTab(
                  shop: shop,
                  isOwner: isOwner,
                  onWriteReview: () => _showAddReview(shop),
                ),
                _AboutTab(shop: shop),
              ],
            ),
          ),
        );
      },
    );
  }

  String _shopTagLine(Shop shop) {
    final parts = <String>[
      shop.category,
      shop.isPhysical ? 'Local' : 'Worldwide',
      if (shop.isVerified) 'Trusted',
      '@${shop.handle}',
    ];
    return parts.join('  •  ');
  }
}

/// Circular translucent icon button used to float over the banner.
class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.92),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 22, color: const Color(0xFF1A1A1A)),
        ),
      ),
    );
  }
}

class _PillBadge extends StatelessWidget {
  const _PillBadge({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Circular shop logo (image or icon fallback) used in the overlapping avatar.
class _ShopLogo extends StatelessWidget {
  const _ShopLogo({required this.shop, required this.size});
  final Shop shop;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (shop.logoUrl != null && shop.logoUrl!.isNotEmpty) {
      return ClipOval(
        child: ProgressiveImage(
          url: shop.logoUrl!,
          width: size,
          height: size,
          borderRadius: size,
          cdnWidth: 240,
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.brandSoft,
        shape: BoxShape.circle,
      ),
      child: Icon(
        shop.isPhysical ? Icons.storefront_rounded : Icons.language_rounded,
        color: palette.brand,
        size: size * 0.46,
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({
    required this.value,
    required this.label,
    this.icon,
    this.iconColor,
  });

  final String value;
  final String label;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: iconColor ?? palette.textPrimary),
              const SizedBox(width: 3),
            ],
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: palette.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: palette.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 30,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      color: color,
    );
  }
}

class _FollowPill extends StatelessWidget {
  const _FollowPill({required this.isFollowing, required this.onPressed});
  final bool isFollowing;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (isFollowing) {
      return OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.check_rounded, size: 18),
        label: const Text('Following'),
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.brand,
          side: BorderSide(color: palette.brand.withValues(alpha: 0.6)),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        ),
      );
    }
    return FilledButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.add_rounded, size: 18),
      label: const Text('Follow'),
      style: FilledButton.styleFrom(
        backgroundColor: palette.brand,
        foregroundColor: Colors.white,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
      ),
    );
  }
}

class _IconTabData {
  const _IconTabData(this.icon, this.label);
  final IconData icon;
  final String label;
}

class _IconTabBarDelegate extends SliverPersistentHeaderDelegate {
  _IconTabBarDelegate({required this.controller, required this.tabs});

  final TabController controller;
  final List<_IconTabData> tabs;

  static const double _height = 56;

  @override
  double get minExtent => _height;
  @override
  double get maxExtent => _height;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    final palette = context.palette;
    return Material(
      color: palette.background,
      child: Container(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: palette.border)),
        ),
        child: TabBar(
          controller: controller,
          tabs: [
            for (final t in tabs)
              Tab(
                height: _height,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(t.icon, size: 22),
                    const SizedBox(height: 3),
                    Text(
                      t.label,
                      style: const TextStyle(
                          fontSize: 10.5, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
          ],
          labelColor: palette.brand,
          unselectedLabelColor: palette.textMuted,
          indicatorColor: palette.brand,
          indicatorWeight: 3,
          dividerColor: Colors.transparent,
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _IconTabBarDelegate oldDelegate) =>
      oldDelegate.controller != controller;
}

class _ProductsTab extends ConsumerWidget {
  const _ProductsTab({
    required this.shopId,
    required this.selectedCategoryId,
    required this.onSelectCategory,
  });

  final String shopId;
  final String? selectedCategoryId;
  final ValueChanged<String?> onSelectCategory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final cats = ref.watch(shopCategoriesProvider(shopId)).valueOrNull ?? [];
    final productsAsync = ref.watch(
      shopProductsProvider((shopId: shopId, publishedOnly: true)),
    );

    return productsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error loading products: $e')),
      data: (allProducts) {
        final products = selectedCategoryId == null
            ? allProducts
            : allProducts
                .where((p) => p.shopCategoryId == selectedCategoryId)
                .toList();

        return Column(
          children: [
            if (cats.isNotEmpty)
              SizedBox(
                height: 46,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: selectedCategoryId == null,
                      onSelected: (_) => onSelectCategory(null),
                    ),
                    for (final c in cats.where((c) => c.isActive)) ...[
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: Text(c.name),
                        selected: selectedCategoryId == c.id,
                        onSelected: (_) => onSelectCategory(c.id),
                      ),
                    ],
                  ],
                ),
              ),
            Expanded(
              child: products.isEmpty
                  ? Center(
                      child: Text(
                        'No products in this category yet.',
                        style: TextStyle(color: palette.textSecondary),
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 0.66,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                      itemCount: products.length,
                      itemBuilder: (_, i) {
                        final p = products[i];
                        return _ShopProductTile(
                          product: p,
                          onTap: () =>
                              context.push('/shops/$shopId/products/${p.id}'),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _ShopProductTile extends ConsumerWidget {
  const _ShopProductTile({required this.product, required this.onTap});

  final ShopProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final wishlist = ref.watch(shopWishlistProvider);
    final saved = wishlist.contains(product.id);
    final cover = product.coverImageUrl;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: cover != null
                      ? ProgressiveImage(
                          url: cover,
                          width: double.infinity,
                          height: double.infinity,
                          borderRadius: 14,
                          cdnWidth: 480,
                        )
                      : Container(
                          color: palette.brandSoft,
                          alignment: Alignment.center,
                          child: Icon(Icons.shopping_bag_outlined,
                              color: palette.brand, size: 34),
                        ),
                ),
                if (product.hasDiscount)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: palette.negative,
                        borderRadius: BorderRadius.circular(7),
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
                  child: Material(
                    color: Colors.white.withValues(alpha: 0.9),
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () =>
                          ref.read(shopWishlistProvider.notifier).toggle(product.id),
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Icon(
                          saved
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 18,
                          color: saved ? palette.negative : palette.textMuted,
                        ),
                      ),
                    ),
                  ),
                ),
                if (product.isOutOfStock)
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: ColoredBox(
                        color: Colors.black.withValues(alpha: 0.42),
                        child: const Center(
                          child: Text(
                            'Out of stock',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            product.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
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
              if (product.hasDiscount) ...[
                const SizedBox(width: 5),
                Text(
                  '\$${product.priceUsd.toStringAsFixed(2)}',
                  style: TextStyle(
                    color: palette.textMuted,
                    decoration: TextDecoration.lineThrough,
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _VideosTab extends ConsumerWidget {
  const _VideosTab({required this.shopId});

  final String shopId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final productsAsync = ref.watch(
      shopProductsProvider((shopId: shopId, publishedOnly: true)),
    );

    return productsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error loading videos: $e')),
      data: (allProducts) {
        final videos = allProducts
            .where((p) => (p.videoUrl ?? '').trim().isNotEmpty)
            .toList();

        if (videos.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.videocam_off_rounded,
                      size: 40, color: palette.textMuted),
                  const SizedBox(height: 10),
                  Text(
                    'No product videos yet.',
                    style: TextStyle(color: palette.textSecondary),
                  ),
                ],
              ),
            ),
          );
        }

        return GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.66,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: videos.length,
          itemBuilder: (_, i) {
            final p = videos[i];
            return _ShopVideoTile(
              product: p,
              onTap: () => _openProductVideo(context, p),
            );
          },
        );
      },
    );
  }

  void _openProductVideo(BuildContext context, ShopProduct product) {
    final url = (product.videoUrl ?? '').trim();
    if (url.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _ProductVideoViewer(
          videoUrl: url,
          title: product.title,
          priceUsd: product.effectivePriceUsd,
          shopName: product.shopName,
        ),
      ),
    );
  }
}

class _ShopVideoTile extends StatelessWidget {
  const _ShopVideoTile({required this.product, required this.onTap});

  final ShopProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final cover = product.coverImageUrl;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: cover != null
                      ? ProgressiveImage(
                          url: cover,
                          width: double.infinity,
                          height: double.infinity,
                          borderRadius: 14,
                          cdnWidth: 480,
                        )
                      : Container(
                          color: palette.brandSoft,
                          alignment: Alignment.center,
                          child: Icon(Icons.play_circle_outline_rounded,
                              color: palette.brand, size: 34),
                        ),
                ),
                // Dark scrim + play glyph so it reads as a video.
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.45),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.42),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.play_arrow_rounded,
                        color: Colors.white, size: 26),
                  ),
                ),
                Positioned(
                  bottom: 6,
                  right: 8,
                  child: Text(
                    '\$${product.effectivePriceUsd.toStringAsFixed(2)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            product.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: palette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-screen player for a single product video.
class _ProductVideoViewer extends StatefulWidget {
  const _ProductVideoViewer({
    required this.videoUrl,
    required this.title,
    required this.priceUsd,
    required this.shopName,
  });

  final String videoUrl;
  final String title;
  final double priceUsd;
  final String shopName;

  @override
  State<_ProductVideoViewer> createState() => _ProductVideoViewerState();
}

class _ProductVideoViewerState extends State<_ProductVideoViewer> {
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
    // Deliver the Cloudinary 720p derivative when available for a faster start.
    final url = MediaStorageService.optimizedVideoUrl(widget.videoUrl);
    try {
      final controller = VideoPlayerController.networkUrl(Uri.parse(url));
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      controller.setLooping(true);
      controller.addListener(_onTick);
      setState(() {
        _controller = controller;
        _initializing = false;
      });
      await controller.play();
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

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Center(
            child: _initializing
                ? const CircularProgressIndicator(color: Colors.white)
                : _error != null || controller == null
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          _error ?? 'No video.',
                          style: const TextStyle(color: Colors.white70),
                          textAlign: TextAlign.center,
                        ),
                      )
                    : _buildVideo(controller),
          ),
          // Top bar.
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${widget.shopName} • \$${widget.priceUsd.toStringAsFixed(2)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Bottom controls.
          if (controller != null && _error == null)
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Text(
                            _formatDuration(controller.value.position),
                            style: const TextStyle(
                                color: Colors.white, fontSize: 12),
                          ),
                          Expanded(
                            child: Slider(
                              value: controller.value.duration.inMilliseconds > 0
                                  ? controller.value.position.inMilliseconds
                                      .toDouble()
                                      .clamp(
                                          0.0,
                                          controller.value.duration
                                              .inMilliseconds
                                              .toDouble())
                                  : 0,
                              max: controller.value.duration.inMilliseconds
                                  .toDouble(),
                              onChanged: (v) => controller.seekTo(
                                  Duration(milliseconds: v.round())),
                            ),
                          ),
                          Text(
                            _formatDuration(controller.value.duration),
                            style: const TextStyle(
                                color: Colors.white, fontSize: 12),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            onPressed: _togglePlay,
                            iconSize: 34,
                            color: Colors.white,
                            icon: Icon(controller.value.isPlaying
                                ? Icons.pause_circle_filled_rounded
                                : Icons.play_circle_filled_rounded),
                          ),
                          const SizedBox(width: 12),
                          IconButton(
                            onPressed: _toggleMute,
                            color: Colors.white,
                            icon: Icon(_muted
                                ? Icons.volume_off_rounded
                                : Icons.volume_up_rounded),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildVideo(VideoPlayerController controller) {
    if (controller.value.aspectRatio <= 0) {
      return const SizedBox.shrink();
    }
    return GestureDetector(
      onTap: _togglePlay,
      child: Center(
        child: AspectRatio(
          aspectRatio: controller.value.aspectRatio,
          child: VideoPlayer(controller),
        ),
      ),
    );
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

class _PostsTab extends ConsumerWidget {
  const _PostsTab({required this.shop, required this.isOwner});

  final Shop shop;
  final bool isOwner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postsAsync = ref.watch(shopPostsProvider(shop.id));
    return postsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error loading updates: $e')),
      data: (posts) {
        if (posts.isEmpty) {
          return Center(
            child: Text(
              isOwner
                  ? 'Post announcements & drops from your dashboard.'
                  : 'No updates from this shop yet.',
              style: TextStyle(color: context.palette.textSecondary),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(14),
          itemCount: posts.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            final post = posts[i];
            return DepthCard(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(post.shopName,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(post.caption),
                  if (post.imageUrl != null && post.imageUrl!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ProgressiveImage(
                      url: post.imageUrl!,
                      width: double.infinity,
                      height: 180,
                      borderRadius: 12,
                      cdnWidth: 700,
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _ReviewsTab extends ConsumerWidget {
  const _ReviewsTab(
      {required this.shop, required this.isOwner, required this.onWriteReview});

  final Shop shop;
  final bool isOwner;
  final VoidCallback onWriteReview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewsAsync = ref.watch(shopReviewsProvider(shop.id));
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        if (!isOwner) ...[
          OutlinedButton.icon(
            onPressed: onWriteReview,
            icon: const Icon(Icons.rate_review_outlined),
            label: const Text('Write a Review'),
          ),
          const SizedBox(height: 12),
        ],
        reviewsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text('Could not load reviews: $e'),
          data: (reviews) {
            if (reviews.isEmpty) {
              return const Center(child: Text('No reviews yet. Be the first!'));
            }
            return Column(
              children: [
                for (final r in reviews) ...[
                  DepthCard(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(r.authorName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            const Spacer(),
                            Text('★' * r.rating,
                                style: const TextStyle(color: Colors.amber)),
                          ],
                        ),
                        if (r.comment.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(r.comment),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _AboutTab extends StatelessWidget {
  const _AboutTab({required this.shop});
  final Shop shop;

  static const _platformMeta = <String, _SocialMeta>{
    'instagram': _SocialMeta(Icons.photo_camera_rounded, 'Instagram',
        'https://instagram.com/'),
    'insta': _SocialMeta(Icons.photo_camera_rounded, 'Instagram',
        'https://instagram.com/'),
    'facebook':
        _SocialMeta(Icons.thumb_up_rounded, 'Facebook', 'https://facebook.com/'),
    'fb': _SocialMeta(Icons.thumb_up_rounded, 'Facebook', 'https://facebook.com/'),
    'tiktok':
        _SocialMeta(Icons.music_note_rounded, 'TikTok', 'https://tiktok.com/@'),
    'x': _SocialMeta(Icons.alternate_email_rounded, 'X', 'https://x.com/'),
    'twitter': _SocialMeta(
        Icons.alternate_email_rounded, 'X', 'https://x.com/'),
    'youtube': _SocialMeta(
        Icons.smart_display_rounded, 'YouTube', 'https://youtube.com/@'),
    'whatsapp':
        _SocialMeta(Icons.chat_bubble_rounded, 'WhatsApp', 'https://wa.me/'),
    'telegram': _SocialMeta(Icons.send_rounded, 'Telegram', 'https://t.me/'),
    'snapchat': _SocialMeta(
        Icons.camera_alt_rounded, 'Snapchat', 'https://snapchat.com/add/'),
  };

  static _SocialMeta _metaFor(String key) {
    final k = key.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    return _platformMeta[k] ??
        _SocialMeta(Icons.link_rounded, key, 'https://');
  }

  /// Turn a stored handle/URL into a launchable URL.
  static String _toUrl(String base, String value) {
    final v = value.trim();
    if (v.isEmpty) return '';
    if (v.startsWith('http://') || v.startsWith('https://')) return v;
    final handle = v.replaceFirst('@', '');
    if (base == 'https://') return 'https://$handle';
    return '$base${Uri.encodeComponent(handle)}';
  }

  Future<void> _launch(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (context.mounted) {
          AnimatedToast.show(context,
              message: 'Could not open link.', tone: ToastTone.error);
        }
      }
    } catch (_) {
      if (context.mounted) {
        AnimatedToast.show(context,
            message: 'Could not open link.', tone: ToastTone.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final socials = shop.socialLinks.entries
        .where((e) => e.value.trim().isNotEmpty)
        .toList();

    final rows = <Widget>[
      if (shop.isPhysical && shop.address.isNotEmpty)
        ListTile(
          leading: const Icon(Icons.location_on_outlined),
          title: const Text('Address'),
          subtitle: Text(shop.address),
        ),
      if (shop.isPhysical && shop.openingHours.isNotEmpty)
        ListTile(
          leading: const Icon(Icons.schedule_outlined),
          title: const Text('Opening Hours'),
          subtitle: Text(shop.openingHours),
        ),
      if (shop.contactPhone.isNotEmpty)
        ListTile(
          leading: const Icon(Icons.phone_outlined),
          title: const Text('Phone'),
          subtitle: Text(shop.contactPhone),
        ),
      if (shop.contactEmail.isNotEmpty)
        ListTile(
          leading: const Icon(Icons.email_outlined),
          title: const Text('Email'),
          subtitle: Text(shop.contactEmail),
        ),
      if (shop.website.trim().isNotEmpty)
        ListTile(
          leading: const Icon(Icons.language_outlined),
          title: const Text('Website'),
          subtitle: Text(shop.website),
          trailing: const Icon(Icons.open_in_new_rounded, size: 18),
          onTap: () => _launch(
              context, _toUrl('https://', shop.website.trim())),
        ),
      for (final e in socials)
        () {
          final meta = _metaFor(e.key);
          final url = _toUrl(meta.base, e.value);
          return ListTile(
            leading: Icon(meta.icon),
            title: Text(meta.label),
            subtitle: Text(e.value.replaceFirst('@', '')),
            trailing: const Icon(Icons.open_in_new_rounded, size: 18),
            onTap: () => _launch(context, url),
          );
        }(),
      if (shop.policies.isNotEmpty)
        ListTile(
          leading: const Icon(Icons.policy_outlined),
          title: const Text('Policies'),
          subtitle: Text(shop.policies),
        ),
    ];

    if (rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.info_outline_rounded, size: 40, color: palette.textMuted),
              const SizedBox(height: 10),
              Text(
                'This shop hasn\'t added contact or store details yet.',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 6),
      children: rows,
    );
  }
}

/// Presentation metadata for a shop social link row.
class _SocialMeta {
  const _SocialMeta(this.icon, this.label, this.base);
  final IconData icon;
  final String label;
  final String base;
}
