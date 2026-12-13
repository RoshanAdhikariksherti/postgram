import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/live/widgets/live_tiktok_effects.dart';

/// TikTok / Bigo Live style effect picker with horizontal category tabs
Future<LiveTikTokEffect?> showTikTokLiveEffectPicker(
  BuildContext context, {
  required LiveTikTokEffect selected,
  Function(LiveTikTokEffect)? onEffectChanged,
  Function(String)? onCategoryChanged,
}) {
  final palette = context.palette;
  return showModalBottomSheet<LiveTikTokEffect>(
    context: context,
    backgroundColor: palette.elevated,
    showDragHandle: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) => _TikTokEffectPickerSheet(
      selected: selected,
      onEffectChanged: onEffectChanged,
      onCategoryChanged: onCategoryChanged,
    ),
  );
}

class _TikTokEffectPickerSheet extends StatefulWidget {
  final LiveTikTokEffect selected;
  final Function(LiveTikTokEffect)? onEffectChanged;
  final Function(String)? onCategoryChanged;

  const _TikTokEffectPickerSheet({
    required this.selected,
    this.onEffectChanged,
    this.onCategoryChanged,
  });

  @override
  State<_TikTokEffectPickerSheet> createState() => _TikTokEffectPickerSheetState();
}

class _TikTokEffectPickerSheetState extends State<_TikTokEffectPickerSheet>
    with SingleTickerProviderStateMixin {
  late int _selectedCategoryIndex;
  late PageController _pageController;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _selectedCategoryIndex = LiveTikTokEffect.categories
        .indexOf(widget.selected.category);
    if (_selectedCategoryIndex == -1) _selectedCategoryIndex = 0;
    _pageController = PageController(initialPage: _selectedCategoryIndex);
    _tabController = TabController(
      length: LiveTikTokEffect.categories.length,
      vsync: this,
      initialIndex: _selectedCategoryIndex,
    );
    _tabController.addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (!_tabController.indexIsChanging) {
      setState(() {
        _selectedCategoryIndex = _tabController.index;
      });
      widget.onCategoryChanged?.call(
        LiveTikTokEffect.categories[_selectedCategoryIndex],
      );
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final screenH = MediaQuery.sizeOf(context).height;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    // Responsive: fill 85% of available space but never exceed what fits
    final maxHeight = (screenH * 0.85 - bottomInset).clamp(400.0, 680.0);

    return SafeArea(
      child: SizedBox(
        height: maxHeight,
        child: Column(
          mainAxisSize: MainAxisSize.max,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Live Effects',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: widget.selected.categoryColor.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          widget.selected.categoryIcon,
                          color: widget.selected.categoryColor,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          widget.selected.category,
                          style: TextStyle(
                            color: widget.selected.categoryColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Category Tabs
            Container(
              height: 48,
              margin: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: palette.border),
              ),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.center,
                dividerColor: Colors.transparent,
                indicator: BoxDecoration(
                  color: palette.brand,
                  borderRadius: BorderRadius.circular(20),
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                labelColor: Colors.white,
                unselectedLabelColor: palette.textSecondary,
                labelStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                tabs: LiveTikTokEffect.categories.map((category) {
                  final effects = LiveTikTokEffect.getByCategory(category);
                  final color = effects.first.categoryColor;
                  final icon = effects.first.categoryIcon;
                  return Tab(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, size: 16),
                          const SizedBox(width: 6),
                          Text(category),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 12),

            // Effects Grid — scrollable within each page
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: LiveTikTokEffect.categories.length,
                onPageChanged: (index) {
                  _tabController.animateTo(index);
                },
                physics: const PageScrollPhysics(),
                itemBuilder: (context, pageIndex) {
                  final category = LiveTikTokEffect.categories[pageIndex];
                  final effects = LiveTikTokEffect.getByCategory(category);
                  final categoryColor = effects.first.categoryColor;

                  return _EffectsGridView(
                    effects: effects,
                    selected: widget.selected,
                    categoryColor: categoryColor,
                    onEffectSelected: (effect) {
                      widget.onEffectChanged?.call(effect);
                      Navigator.of(context).pop(effect);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EffectsGridView extends StatelessWidget {
  final List<LiveTikTokEffect> effects;
  final LiveTikTokEffect selected;
  final Color categoryColor;
  final Function(LiveTikTokEffect) onEffectSelected;

  const _EffectsGridView({
    required this.effects,
    required this.selected,
    required this.categoryColor,
    required this.onEffectSelected,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final width = MediaQuery.sizeOf(context).width;
    final crossAxisCount = width < 400 ? 3 : 4;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GridView.builder(
        padding: const EdgeInsets.only(bottom: 16, top: 4),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.85,
        ),
        itemCount: effects.length,
        itemBuilder: (context, index) {
          final effect = effects[index];
          final isSelected = effect == selected;

          return _EffectCard(
            effect: effect,
            isSelected: isSelected,
            categoryColor: categoryColor,
            onTap: () => onEffectSelected(effect),
          );
        },
      ),
    );
  }
}

class _EffectCard extends StatefulWidget {
  final LiveTikTokEffect effect;
  final bool isSelected;
  final Color categoryColor;
  final VoidCallback onTap;

  const _EffectCard({
    required this.effect,
    required this.isSelected,
    required this.categoryColor,
    required this.onTap,
  });

  @override
  State<_EffectCard> createState() => _EffectCardState();
}

class _EffectCardState extends State<_EffectCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTapDown(_) {
    _controller.forward();
    setState(() => _isPressed = true);
  }

  void _onTapUp(_) {
    _controller.reverse();
    setState(() => _isPressed = false);
  }

  void _onTapCancel() {
    _controller.reverse();
    setState(() => _isPressed = false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isSelected = widget.isSelected;

    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _scaleAnimation,
        builder: (context, child) => Transform.scale(
          scale: _scaleAnimation.value,
          child: child,
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: isSelected
                ? widget.categoryColor.withValues(alpha: 0.15)
                : palette.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isSelected
                  ? widget.categoryColor
                  : palette.border,
              width: isSelected ? 2 : 1,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: widget.categoryColor.withValues(alpha: 0.3),
                      blurRadius: 16,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: widget.onTap,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Effect icon with animated background
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: isSelected
                            ? LinearGradient(
                                colors: [
                                  widget.categoryColor.withValues(alpha: 0.3),
                                  widget.categoryColor.withValues(alpha: 0.1),
                                ],
                              )
                            : null,
                        color: isSelected
                            ? null
                            : widget.categoryColor.withValues(alpha: 0.12),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: widget.categoryColor.withValues(alpha: 0.4),
                                  blurRadius: 20,
                                  spreadRadius: 2,
                                ),
                              ]
                            : null,
                      ),
                      child: Icon(
                        widget.effect.icon,
                        color: widget.categoryColor,
                        size: 28,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Effect label
                    Text(
                      widget.effect.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 4),

                    // Category badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: widget.categoryColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        widget.effect.category,
                        style: TextStyle(
                          color: widget.categoryColor,
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                    // Selected indicator
                    if (isSelected) ...[
                      const SizedBox(height: 6),
                      Container(
                        width: 24,
                        height: 4,
                        decoration: BoxDecoration(
                          color: widget.categoryColor,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact effect picker for quick access (horizontal scroll)
class TikTokQuickEffectPicker extends StatelessWidget {
  final LiveTikTokEffect selected;
  final Function(LiveTikTokEffect) onEffectSelected;
  final List<LiveTikTokEffect>? favorites;

  const TikTokQuickEffectPicker({
    super.key,
    required this.selected,
    required this.onEffectSelected,
    this.favorites,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final favEffects = favorites ?? _getDefaultFavorites();

    return SizedBox(
      height: 88,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: favEffects.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final effect = favEffects[index];
          final isSelected = effect == selected;
          final color = effect.categoryColor;

          return GestureDetector(
            onTap: () => onEffectSelected(effect),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 72,
              decoration: BoxDecoration(
                color: isSelected
                    ? color.withValues(alpha: 0.2)
                    : palette.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected ? color : palette.border,
                  width: isSelected ? 2 : 1,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: color.withValues(alpha: 0.3),
                          blurRadius: 12,
                        ),
                      ]
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color.withValues(alpha: isSelected ? 0.25 : 0.15),
                    ),
                    child: Icon(effect.icon, color: color, size: 20),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    effect.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (isSelected)
                    Container(
                      margin: const EdgeInsets.only(top: 3),
                      width: 16,
                      height: 3,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(1.5),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  List<LiveTikTokEffect> _getDefaultFavorites() {
    return [
      LiveTikTokEffect.floatingHearts,
      LiveTikTokEffect.gifts,
      LiveTikTokEffect.emojiRain,
      LiveTikTokEffect.beauty,
      LiveTikTokEffect.arFilters,
      LiveTikTokEffect.glow,
      LiveTikTokEffect.neon,
      LiveTikTokEffect.confetti,
      LiveTikTokEffect.fireworks,
      LiveTikTokEffect.crown,
    ];
  }
}

/// Effect preview card for showing what an effect looks like
class EffectPreviewCard extends StatelessWidget {
  final LiveTikTokEffect effect;
  final VoidCallback? onTap;
  final bool showDescription;

  const EffectPreviewCard({
    super.key,
    required this.effect,
    this.onTap,
    this.showDescription = true,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = effect.categoryColor;

    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          width: 120,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      color.withValues(alpha: 0.3),
                      color.withValues(alpha: 0.1),
                    ],
                  ),
                ),
                child: Icon(effect.icon, color: color, size: 28),
              ),
              const SizedBox(height: 10),
              Text(
                effect.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (showDescription) ...[
                const SizedBox(height: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    effect.category,
                    style: TextStyle(
                      color: color,
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
