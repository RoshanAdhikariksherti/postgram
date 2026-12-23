import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/explore/models/explore_models.dart';
import 'package:postgram/features/explore/providers/explore_provider.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// HOME TRENDING SECTION
/// ============================================================================
///
/// Horizontally-scrollable trending topics rail shown inside the #Trending feed
/// tab. Mirrors the visual language of the
/// [ExploreScreen] chips but upgraded into wider cards with a rank badge,
/// post count, and a per-card category accent so users can scan momentum
/// without leaving the feed.
///
/// Data flows from `trendingTopicsProvider` (Firestore-backed), so changes in
/// the Explore repository surface here without duplication.
///
/// ============================================================================

class HomeTrendingSection extends ConsumerStatefulWidget {
  const HomeTrendingSection({
    super.key,
    this.showHeader = true,
    this.showSeeAll = true,
    this.shuffle = false,
  });

  /// When true, topics are shown in random order (reshuffled only when the
  /// fetched list changes, so the order stays steady while scrolling).
  final bool shuffle;

  /// When false, renders just the rail without the "Trending Topics" header.
  /// Useful when embedded inside a screen that already supplies its own title.
  final bool showHeader;

  /// When false, hides the "See all" affordance in the header.
  final bool showSeeAll;

  @override
  ConsumerState<HomeTrendingSection> createState() =>
      _HomeTrendingSectionState();
}

class _HomeTrendingSectionState extends ConsumerState<HomeTrendingSection> {
  List<TrendingTopic>? _source;
  List<TrendingTopic> _shuffled = const [];

  @override
  void initState() {
    super.initState();
    // Pre-warm the provider so the section is rarely empty on first paint.
    Future.microtask(() => ref.invalidate(trendingTopicsProvider));
  }

  List<TrendingTopic> _orderTopics(List<TrendingTopic> topics) {
    if (!widget.shuffle) return topics;
    if (!identical(topics, _source)) {
      _source = topics;
      _shuffled = List<TrendingTopic>.of(topics)..shuffle(Random());
    }
    return _shuffled;
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final topicsAsync = ref.watch(trendingTopicsProvider);

    return Container(
      color: palette.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.showHeader)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DesignTokens.space4,
                DesignTokens.space3,
                DesignTokens.space2,
                DesignTokens.space1,
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(DesignTokens.space1),
                    decoration: BoxDecoration(
                      color: context.palette.brand.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(
                        DesignTokens.radiusSm,
                      ),
                    ),
                    child: Icon(
                      Icons.trending_up_rounded,
                      size: 16,
                      color: context.palette.brand,
                    ),
                  ),
                  const SizedBox(width: DesignTokens.space2),
                  Text(
                    'Trending Topics',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  if (widget.showSeeAll)
                    TextButton(
                      onPressed: () => context.push('/trending'),
                      style: TextButton.styleFrom(
                        foregroundColor: context.palette.brand,
                        minimumSize: const Size(64, 48),
                      ),
                      child: const Text('See all'),
                    ),
                ],
              ),
            ),
          SizedBox(
            height: 130,
            child: topicsAsync.when(
              loading: () => const _TrendingSkeletonRow(),
              error: (_, __) => _TrendingError(
                onRetry: () => ref.invalidate(trendingTopicsProvider),
              ),
              data: (fetched) {
                final topics = _orderTopics(fetched);
                if (topics.isEmpty) {
                  return const _TrendingEmpty();
                }
                return ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: DesignTokens.space4,
                    vertical: DesignTokens.space2,
                  ),
                  itemCount: topics.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(width: DesignTokens.space2),
                  itemBuilder: (context, index) {
                    return _TrendingCard(topic: topics[index], rank: index + 1);
                  },
                );
              },
            ),
          ),
          Divider(height: 1, color: palette.border),
        ],
      ),
    );
  }
}

/// One trending topic card. Width is intentionally fixed so the rail scrolls
/// crisply on every screen size; on wide layouts the rail keeps a stable
/// card footprint and the page wraps any extra space with the divider.
class _TrendingCard extends StatelessWidget {
  const _TrendingCard({required this.topic, required this.rank});

  final TrendingTopic topic;
  final int rank;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final accent = _accentForRank(context, rank);
    final cleanTag = topic.hashtag.replaceFirst('#', '').trim();

    return SizedBox(
      width: 168,
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: cleanTag.isEmpty
              ? null
              : () => context.push('/topic/${Uri.encodeComponent(cleanTag)}'),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: palette.border, width: 1),
              borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
            ),
            child: Stack(
              children: [
                // Subtle category accent strip across the top edge.
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    height: 3,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          accent.withValues(alpha: 0.85),
                          accent.withValues(alpha: 0.25),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    DesignTokens.space3,
                    DesignTokens.space3,
                    DesignTokens.space3,
                    DesignTokens.space2,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    // Shrink-wrap and top-align instead of spaceBetween in a
                    // fixed-height box: the old max + spaceBetween forced the
                    // column to fill the rail, so a taller rendered block
                    // (large system font scale) overflowed on the bottom.
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: DesignTokens.space2,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(
                                DesignTokens.radiusFull,
                              ),
                            ),
                            child: Text(
                              '#$rank',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: accent,
                                fontWeight: FontWeight.w800,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          const SizedBox(width: DesignTokens.space1),
                          Icon(
                            Icons.local_fire_department_rounded,
                            size: 12,
                            color: accent,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      // Flexible so the text block takes only the leftover
                      // height and the description can ellipsize instead of
                      // pushing the card past the rail.
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              topic.hashtag,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: palette.textPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Flexible(
                              child: Text(
                                topic.description,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: palette.textMuted,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(
                                  Icons.mode_comment_outlined,
                                  size: 11,
                                  color: palette.textMuted,
                                ),
                                const SizedBox(width: 3),
                                Flexible(
                                  child: Text(
                                    '${_formatCount(topic.postCount)} posts',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: context.palette.brand,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 10.5,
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
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Picks a warm-to-cool accent by rank so the top of the rail feels
  /// energetic while tail entries stay calm.
  Color _accentForRank(BuildContext context, int rank) {
    switch (rank) {
      case 1:
        return const Color(0xFFFF6A1A); // Flame
      case 2:
        return const Color(0xFFE5484D); // Hot red
      case 3:
        return const Color(0xFFE8590C); // Amber
      default:
        return context.palette.brand;
    }
  }

  /// Compact 12.4K / 1.2M style formatter for post counts.
  static String _formatCount(int value) {
    if (value < 1000) return '$value';
    if (value < 1000000) {
      final k = value / 1000.0;
      return '${k.toStringAsFixed(k >= 10 ? 0 : 1)}K';
    }
    final m = value / 1000000.0;
    return '${m.toStringAsFixed(m >= 10 ? 0 : 1)}M';
  }
}

/// Three skeleton placeholders so the rail reserves its final height while
/// data is loading and avoids a layout jump.
class _TrendingSkeletonRow extends StatelessWidget {
  const _TrendingSkeletonRow();

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: DesignTokens.space4,
        vertical: DesignTokens.space2,
      ),
      itemCount: 4,
      separatorBuilder: (_, __) => const SizedBox(width: DesignTokens.space2),
      itemBuilder: (_, __) => Container(
        width: 168,
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
          border: Border.all(color: palette.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(DesignTokens.space3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 36,
                height: 12,
                decoration: BoxDecoration(
                  color: palette.border,
                  borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 110,
                    height: 14,
                    decoration: BoxDecoration(
                      color: palette.border,
                      borderRadius: BorderRadius.circular(
                        DesignTokens.radiusSm,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: 80,
                    height: 10,
                    decoration: BoxDecoration(
                      color: palette.border,
                      borderRadius: BorderRadius.circular(
                        DesignTokens.radiusSm,
                      ),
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

class _TrendingError extends StatelessWidget {
  const _TrendingError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Center(
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: DesignTokens.space2,
        children: [
          Icon(Icons.cloud_off_rounded, size: 16, color: palette.textMuted),
          Text(
            'Could not load trends',
            style: TextStyle(
              color: palette.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              foregroundColor: context.palette.brand,
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(
                horizontal: DesignTokens.space3,
              ),
            ),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _TrendingEmpty extends StatelessWidget {
  const _TrendingEmpty();

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.trending_flat_rounded, size: 18, color: palette.textMuted),
          const SizedBox(width: DesignTokens.space2),
          Text(
            'No trends right now — check back soon',
            style: TextStyle(
              color: palette.textMuted,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
