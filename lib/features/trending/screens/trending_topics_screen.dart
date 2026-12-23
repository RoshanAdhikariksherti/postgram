import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:postgram/core/design_system/borders.dart';

import 'package:postgram/core/design_system/typography.dart';
import 'package:postgram/core/design_system/components/buttons.dart';
import 'package:postgram/core/design_system/shadows.dart';
import 'package:postgram/features/trending/models/trending_topic_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/trending/controllers/trending_topic_controller.dart';
import 'package:postgram/core/design_system/icons.dart';

/// ============================================================================
/// TRENDING TOPICS SCREEN
/// ============================================================================
///
/// Screen for displaying trending topics with category tabs.
/// Users can browse trending topics and view details.
///
/// ============================================================================

class TrendingTopicsScreen extends ConsumerStatefulWidget {
  const TrendingTopicsScreen({super.key});

  @override
  ConsumerState<TrendingTopicsScreen> createState() =>
      _TrendingTopicsScreenState();
}

class _TrendingTopicsScreenState extends ConsumerState<TrendingTopicsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    // Load initial data
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(trendingTopicControllerProvider.notifier)
          .loadTopics(TrendingCategory.forYou);
    });

    // Setup scroll listener for load more
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 100) {
      ref.read(trendingTopicControllerProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(trendingTopicControllerProvider);
    final controller = ref.read(trendingTopicControllerProvider.notifier);

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.card,
        foregroundColor: context.palette.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(PostgramIcons.back),
          onPressed: () => context.pop(),
        ),
        title: AppBarTitleWithLogo(child: Text(
          'Trending Topics',
          style: PostgramTypography.heading3Style(context).copyWith(
            fontWeight: PostgramTypography.weightBold,
            color: context.palette.textPrimary,
          ),
        )),
        actions: [
          IconButton(
            icon: Icon(
              PostgramIcons.search,
              color: context.palette.textPrimary,
              size: PostgramIcons.md,
            ),
            onPressed: () => _showSearchBar(context, state, controller),
          ),
        ],
      ),
      body: Column(
        children: [
          // Category Tabs
          _buildCategoryTabs(context, state, controller),

          // Topics List
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => controller.refresh(),
              color: context.palette.brand,
              child: _buildTopicsList(context, state, controller),
            ),
          ),

          // Footer
          _buildFooter(context, state, controller),
        ],
      ),
    );
  }

  /// Build category tabs
  Widget _buildCategoryTabs(
    BuildContext context,
    TrendingTopicState state,
    TrendingTopicController controller,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.screenPaddingHorizontal,
        vertical: PostgramSpacing.space2,
      ),
      decoration: BoxDecoration(
        color: context.palette.card,
        border: Border(
          bottom: BorderSide(
            color: context.palette.border,
            width: 1.0,
          ),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: TrendingCategory.values.map((category) {
            final isSelected = state.selectedCategory == category;
            return Padding(
              padding: const EdgeInsets.only(right: PostgramSpacing.space2),
              child: PostgramButton(
                text: category.displayName,
                onPressed: () => controller.selectCategory(category),
                variant: isSelected
                    ? PostgramButtonVariant.primary
                    : PostgramButtonVariant.text,
                size: PostgramButtonSize.small,
                backgroundColor: isSelected
                    ? context.palette.brand
                    : context.palette.surface,
                foregroundColor:
                    isSelected ? Colors.white : context.palette.textPrimary,
                padding: const EdgeInsets.symmetric(
                  horizontal: PostgramSpacing.space3,
                  vertical: PostgramSpacing.space2,
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  /// Build topics list
  Widget _buildTopicsList(
    BuildContext context,
    TrendingTopicState state,
    TrendingTopicController controller,
  ) {
    if (state.topicList.isLoading && state.topicList.topics.isEmpty) {
      return Center(
        child: CircularProgressIndicator(
          valueColor:
              AlwaysStoppedAnimation<Color>(context.palette.brand),
        ),
      );
    }

    if (state.filteredTopics.isEmpty && !state.topicList.isLoading) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.trending_up_rounded,
              size: PostgramSpacing.space12,
              color: context.palette.textMuted,
            ),
            const SizedBox(height: PostgramSpacing.space3),
            Text(
              'No trending topics found',
              style: PostgramTypography.heading4Style(context).copyWith(
                color: context.palette.textSecondary,
              ),
            ),
          ],
        ),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.screenPaddingHorizontal,
        vertical: PostgramSpacing.space2,
      ),
      itemCount: state.filteredTopics.length + (state.hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == state.filteredTopics.length) {
          // Loading-more indicator (only rendered while [hasMore] is true)
          return Center(
            child: Padding(
              padding: EdgeInsets.all(PostgramSpacing.space4),
              child: CircularProgressIndicator(
                valueColor:
                    AlwaysStoppedAnimation<Color>(context.palette.brand),
              ),
            ),
          );
        }

        final topic = state.filteredTopics[index];
        return _buildTopicItem(context, topic, state, controller);
      },
    );
  }

  /// Build topic item
  Widget _buildTopicItem(
    BuildContext context,
    TrendingTopic topic,
    TrendingTopicState state,
    TrendingTopicController controller,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: PostgramSpacing.space2),
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: context.palette.card,
        borderRadius: PostgramBorders.cardRadius,
        boxShadow: PostgramShadows.small,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Rank
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: PostgramSpacing.space2,
              vertical: PostgramSpacing.space1,
            ),
            decoration: BoxDecoration(
              color: context.palette.brand.withValues(alpha: 0.1),
              borderRadius: PostgramBorders.standardRadius,
            ),
            child: Text(
              topic.displayRank,
              style: PostgramTypography.labelStyle(context).copyWith(
                color: context.palette.brand,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: PostgramSpacing.space3),

          // Icon/Image
          Container(
            width: PostgramSpacing.space10,
            height: PostgramSpacing.space10,
            decoration: BoxDecoration(
              color: context.palette.surface,
              borderRadius: PostgramBorders.standardRadius,
              image: topic.imageUrl != null
                  ? DecorationImage(
                      image: NetworkImage(topic.imageUrl!),
                      fit: BoxFit.cover,
                    )
                  : null,
            ),
            child: topic.imageUrl == null
                ? Icon(
                    TrendingTopic.getPlaceholderIcon(topic.name),
                    size: PostgramIcons.lg,
                    color: context.palette.brand,
                  )
                : null,
          ),
          const SizedBox(width: PostgramSpacing.space3),

          // Topic info
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  topic.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PostgramTypography.heading4Style(context).copyWith(
                    fontWeight: PostgramTypography.weightBold,
                    color: context.palette.textPrimary,
                  ),
                ),
                const SizedBox(height: PostgramSpacing.space1),
                Text(
                  topic.hashtagsDisplay,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PostgramTypography.captionSmallStyle(context).copyWith(
                    color: context.palette.textMuted,
                  ),
                ),
                const SizedBox(height: PostgramSpacing.space1),
                Text(
                  topic.shortDescription,
                  style: PostgramTypography.captionSmallStyle(context).copyWith(
                    color: context.palette.textSecondary,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          // Trend indicator — Flexible so a long "Rising Fast" label can
          // ellipsize instead of forcing the row wider than the screen.
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: PostgramSpacing.space2,
                vertical: PostgramSpacing.space1,
              ),
              decoration: BoxDecoration(
                color: topic.direction.color.withValues(alpha: 0.1),
                borderRadius: PostgramBorders.pillRadius,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    topic.direction.icon,
                    size: PostgramIcons.xs,
                    color: topic.direction.color,
                  ),
                  const SizedBox(width: PostgramSpacing.space1),
                  Flexible(
                    child: Text(
                      topic.direction.indicator,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PostgramTypography.captionSmallStyle(context).copyWith(
                        color: topic.direction.color,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(width: PostgramSpacing.space2),

          // View Topic button
          PostgramButton(
            text: 'View Topic',
            onPressed: () => _viewTopic(context, topic),
            variant: PostgramButtonVariant.outlined,
            size: PostgramButtonSize.small,
            foregroundColor: context.palette.brand,
            borderColor: context.palette.brand,
            padding: const EdgeInsets.symmetric(
              horizontal: PostgramSpacing.space3,
              vertical: PostgramSpacing.space1,
            ),
          ),
        ],
      ),
    );
  }

  /// Build footer
  Widget _buildFooter(
    BuildContext context,
    TrendingTopicState state,
    TrendingTopicController controller,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.screenPaddingHorizontal,
        vertical: PostgramSpacing.space3,
      ),
      decoration: BoxDecoration(
        color: context.palette.card,
        border: Border(
          top: BorderSide(
            color: context.palette.border,
            width: 1.0,
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Icon(
                  Icons.trending_up_rounded,
                  size: PostgramIcons.sm,
                  color: context.palette.brand,
                ),
                const SizedBox(width: PostgramSpacing.space1),
                Flexible(
                  child: Text(
                    'Trends update in real time',
                    overflow: TextOverflow.ellipsis,
                    style: PostgramTypography.captionSmallStyle(context).copyWith(
                      color: context.palette.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: PostgramSpacing.space2),
                Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.palette.textMuted,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: PostgramSpacing.space2),
                Flexible(
                  child: Text(
                    'Last updated ${controller.lastUpdated != null ? DateFormat('h:mm a').format(controller.lastUpdated!) : 'just now'}',
                    overflow: TextOverflow.ellipsis,
                    style: PostgramTypography.captionSmallStyle(context).copyWith(
                      color: context.palette.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          PostgramTextButton(
            text: 'See More',
            onPressed: () => controller.loadMore(),
            style: PostgramTypography.labelSmallStyle(context).copyWith(
              color: context.palette.brand,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  /// Show search bar
  void _showSearchBar(
    BuildContext context,
    TrendingTopicState state,
    TrendingTopicController controller,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(PostgramSpacing.space4),
        decoration: BoxDecoration(
          color: context.palette.card,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(PostgramBorders.cardRadius.topLeft.x),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: PostgramSpacing.space8,
              height: 4,
              decoration: BoxDecoration(
                color: context.palette.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: PostgramSpacing.space4),
            TextField(
              controller: _searchController,
              onChanged: controller.search,
              decoration: InputDecoration(
                prefixIcon: Icon(
                  PostgramIcons.search,
                  color: context.palette.textMuted,
                ),
                hintText: 'Search topics...',
                hintStyle: PostgramTypography.bodyStyle(context).copyWith(
                  color: context.palette.textMuted,
                ),
                filled: true,
                fillColor: context.palette.surface,
                border: const OutlineInputBorder(
                  borderRadius: PostgramBorders.cardRadius,
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: PostgramSpacing.space4,
                  vertical: PostgramSpacing.space3,
                ),
              ),
            ),
            const SizedBox(height: PostgramSpacing.space4),
          ],
        ),
      ),
    );
  }

  /// View topic
  void _viewTopic(BuildContext context, TrendingTopic topic) {
    context.push('/hashtag/${Uri.encodeComponent(topic.name)}');
  }
}
