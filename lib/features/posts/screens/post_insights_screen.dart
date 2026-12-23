import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/shared/utils/share_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/design_system/typography.dart';

import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/features/posts/repositories/post_repository.dart';
import 'package:postgram/features/posts/models/post_insights_model.dart';
import 'package:postgram/features/creator/repositories/creator_repository.dart';

/// Live post document so insights counters refresh in real time.
final _insightPostProvider = StreamProvider.family<PostModel?, String>(
  (ref, id) => ref.watch(postRepositoryProvider).watchPost(id),
);

// Insights time range to day-window mapping (matches [InsightsTimeRange]).
const Map<InsightsTimeRange, int> _rangeDays = {
  InsightsTimeRange.last24Hours: 1,
  InsightsTimeRange.last7Days: 7,
  InsightsTimeRange.last30Days: 30,
  InsightsTimeRange.last90Days: 90,
};

class PostInsightsScreen extends ConsumerStatefulWidget {
  final String postId;
  final PostModel? post;

  const PostInsightsScreen({
    super.key,
    required this.postId,
    this.post,
  });

  @override
  ConsumerState<PostInsightsScreen> createState() => _PostInsightsScreenState();
}

class _PostInsightsScreenState extends ConsumerState<PostInsightsScreen> {
  InsightsTimeRange _selectedRange = InsightsTimeRange.last7Days;

  // Real insights derived from the post's stored aggregate counters.
  PostModel? _post;
  CreatorDashboardMetrics? _dash;
  late PostInsightsModel _insights;

  @override
  void initState() {
    super.initState();
    _post = widget.post;
    _insights = _buildInsights(_post, null);
    if (_post == null && widget.postId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadPost());
    }
  }

  Future<void> _loadPost() async {
    final post =
        await ref.read(postRepositoryProvider).getSharedPost(widget.postId);
    if (mounted && post != null) {
      setState(() {
        _post = post;
        _insights = _buildInsights(post, _dash);
      });
    }
  }

  String _formatDate(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  /// Real per-day reach series for the selected range, taken from the account
  /// dashboard's `reachByDay` (90 days, oldest first) and sliced to the window.
  /// Scaled to this post's [total] so the chart reflects the post's magnitude
  /// while keeping the genuine day-to-day distribution shape.
  List<int> _seriesFor(int total) {
    final window = _dailyWindow();
    if (window.isEmpty || total <= 0) {
      // No real trend data yet (dashboard still loading or post is brand new):
      // render a flat baseline instead of a fabricated curve.
      return List<int>.filled(7, total > 0 ? total : 0);
    }
    final sum = window.fold<int>(0, (a, b) => a + b);
    if (sum <= 0) return List<int>.filled(window.length, 0);
    return window.map((v) => (v / sum * total).round()).toList();
  }

  List<int> _dailyWindow() {
    final reach = _dash?.reachByDay;
    if (reach == null || reach.isEmpty) return const [];
    final days = _rangeDays[_selectedRange] ?? reach.length;
    final take = days.clamp(1, reach.length);
    return reach.sublist(reach.length - take);
  }

  PostInsightsModel _buildInsights(PostModel? post, CreatorDashboardMetrics? dash) {
    final views = post?.viewsCount ?? 0;
    final likes = post?.likesCount ?? 0;
    final comments = post?.commentsCount ?? 0;
    final reposts = post?.repostsCount ?? 0;
    final saves = post?.saveCount ?? 0;
    final engagement = likes + comments + reposts;
    final engagementRate = views > 0 ? (engagement / views) * 100 : 0.0;

    // Performance vs the account average engagement rate (real dashboard data).
    double performanceVsAverage = 0.0;
    String performanceCategory = 'Based on real post activity';
    final accountRate = dash?.engagementRate ?? 0.0;
    if (accountRate > 0 && views > 0) {
      performanceVsAverage = ((engagementRate - accountRate) / accountRate) * 100;
      performanceCategory = performanceVsAverage >= 25
          ? 'Excellent'
          : performanceVsAverage >= 0
              ? 'Good'
              : performanceVsAverage >= -25
                  ? 'Average'
                  : 'Below Average';
    }

    return PostInsightsModel(
      postId: widget.postId,
      authorUid: post?.authorUid ?? '',
      totalViews: views,
      reach: views,
      likes: likes,
      comments: comments,
      reposts: reposts,
      // This app treats a repost as a share and a save as a bookmark, both of
      // which are real per-post counters on the post document.
      shares: reposts,
      bookmarks: saves,
      saves: saves,
      engagementRate: engagementRate,
      performanceVsAverage: performanceVsAverage,
      performanceCategory: performanceCategory,
      createdAt: post?.createdAt ?? DateTime.now(),
    );
  }

  void _selectTimeRange(InsightsTimeRange range) {
    setState(() {
      _selectedRange = range;
      _insights = _buildInsights(_post, _dash);
    });
  }

  String _getRangeLabel() {
    switch (_selectedRange) {
      case InsightsTimeRange.last24Hours:
        return 'Last 24 Hours';
      case InsightsTimeRange.last7Days:
        return 'Last 7 Days';
      case InsightsTimeRange.last30Days:
        return 'Last 30 Days';
      case InsightsTimeRange.last90Days:
        return 'Last 90 Days';
      case InsightsTimeRange.allTime:
        return 'All Time';
      default:
        return 'Last 7 Days';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final backgroundColor =
        isDarkMode ? context.palette.background : context.palette.background;
    final surfaceColor =
        isDarkMode ? context.palette.surface : context.palette.card;
    final textColor = isDarkMode
        ? context.palette.textPrimary
        : context.palette.textPrimary;
    final subtitleColor = isDarkMode
        ? context.palette.textSecondary
        : context.palette.textSecondary;

    // Live post + real account dashboard (reach trend, average engagement).
    final livePost = ref.watch(_insightPostProvider(widget.postId)).valueOrNull;
    if (livePost != null) _post = livePost;
    _dash = ref.watch(creatorDashboardProvider).valueOrNull;
    _insights = _buildInsights(_post, _dash);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: backgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: AppBarTitleWithLogo(child: Text('Post Insights',
            style: PostgramTypography.heading3Style(context, color: textColor))),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(Icons.help_outline_rounded, color: textColor),
            onPressed: () => showInfoSheet(
              context,
              title: 'How insights work',
              message:
                  'Views, engagement and saves are counted from real Firestore activity on this post, and the reach trend comes from your live account analytics. Numbers refresh automatically.',
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Post Preview
            _buildPostPreview(
                context, isDarkMode, surfaceColor, textColor, subtitleColor),

            // Time Range Selector
            _buildTimeRangeSelector(
                context, isDarkMode, surfaceColor, textColor),

            // Metrics Grid
            _buildMetricsGrid(
                context, isDarkMode, surfaceColor, textColor, subtitleColor),

            // Engagement Section
            _buildEngagementSection(
                context, isDarkMode, surfaceColor, textColor, subtitleColor),

            // Performance Summary
            _buildPerformanceSummary(
                context, isDarkMode, surfaceColor, textColor, subtitleColor),
          ],
        ),
      ),
    );
  }

  Widget _buildPostPreview(BuildContext context, bool isDarkMode,
      Color surfaceColor, Color textColor, Color subtitleColor) {
    return Container(
      margin: const EdgeInsets.all(PostgramSpacing.space3),
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        border: Border.all(
            color: isDarkMode
                ? context.palette.border
                : context.palette.border),
      ),
      child: Row(
        children: [
          // Post image
          _post?.mediaUrls.isNotEmpty == true
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                  child: CachedNetworkImage(
                    imageUrl: _post!.mediaUrls.first,
                    width: 80,
                    height: 80,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => Container(
                      width: 80,
                      height: 80,
                      color: context.palette.surface,
                      child: Icon(Icons.image,
                          size: 40, color: context.palette.textMuted),
                    ),
                  ),
                )
              : Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: context.palette.surface,
                    borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                  ),
                  child: Icon(Icons.article_outlined,
                      size: 36, color: context.palette.textMuted),
                ),
          const SizedBox(width: PostgramSpacing.space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AvatarWidget(
                      photoUrl: _post?.authorPhotoUrl,
                      name: _post?.displayNameOrUsername ?? 'Post',
                      radius: 14,
                    ),
                    const SizedBox(width: PostgramSpacing.space1),
                    Flexible(
                      child: Text(
                        _post?.displayNameOrUsername ?? 'Post',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PostgramTypography.bodyStyle(context,
                                color: textColor)
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (_post?.authorIsVerified == true) ...[
                      const SizedBox(width: PostgramSpacing.space1),
                      Icon(Icons.verified_rounded,
                          color: context.palette.info, size: 14),
                    ],
                  ],
                ),
                const SizedBox(height: PostgramSpacing.space1),
                Text(
                  _post != null ? _formatDate(_post!.createdAt) : 'Recent post',
                  style: PostgramTypography.captionStyle(context,
                      color: subtitleColor),
                ),
                const SizedBox(height: PostgramSpacing.space1),
                Text(
                  (_post?.content.trim().isNotEmpty == true)
                      ? _post!.content.trim()
                      : 'No caption',
                  style:
                      PostgramTypography.bodyStyle(context, color: textColor),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeRangeSelector(BuildContext context, bool isDarkMode,
      Color surfaceColor, Color textColor) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: PostgramSpacing.space3),
      padding: const EdgeInsets.all(PostgramSpacing.space2),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
      ),
      child: Row(
        children: [
          // Dropdown
          Container(
            padding: const EdgeInsets.symmetric(
                horizontal: PostgramSpacing.space3,
                vertical: PostgramSpacing.space2),
            decoration: BoxDecoration(
              color: context.palette.brand,
              borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
            ),
            child: Text(_getRangeLabel(),
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w500)),
          ),
          const SizedBox(width: PostgramSpacing.space2),
          // Quick filters
          _buildFilterButton(
              '24h',
              _selectedRange == InsightsTimeRange.last24Hours,
              () => _selectTimeRange(InsightsTimeRange.last24Hours)),
          const SizedBox(width: PostgramSpacing.space1),
          _buildFilterButton(
              '7d',
              _selectedRange == InsightsTimeRange.last7Days,
              () => _selectTimeRange(InsightsTimeRange.last7Days)),
          const SizedBox(width: PostgramSpacing.space1),
          _buildFilterButton(
              '30d',
              _selectedRange == InsightsTimeRange.last30Days,
              () => _selectTimeRange(InsightsTimeRange.last30Days)),
          const SizedBox(width: PostgramSpacing.space1),
          _buildFilterButton('All', _selectedRange == InsightsTimeRange.allTime,
              () => _selectTimeRange(InsightsTimeRange.allTime)),
        ],
      ),
    );
  }

  Widget _buildFilterButton(String text, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: PostgramSpacing.space2,
            vertical: PostgramSpacing.space1),
        decoration: BoxDecoration(
          color: isSelected ? context.palette.brand : Colors.transparent,
          borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
          border: Border.all(
              color: isSelected
                  ? context.palette.brand
                  : Colors.grey.shade300),
        ),
        child: Text(text,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.grey.shade600,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            )),
      ),
    );
  }

  Widget _buildMetricsGrid(BuildContext context, bool isDarkMode,
      Color surfaceColor, Color textColor, Color subtitleColor) {
    return Container(
      margin: const EdgeInsets.all(PostgramSpacing.space3),
      child: Row(
        children: [
          // Total Views
          Expanded(
            child: _buildMetricCard(
              context: context,
              icon: Icons.remove_red_eye_outlined,
              label: 'Total Views',
              value: NumberFormatter.format(_insights.totalViews),
              chart: _buildLineChart(_seriesFor(_insights.totalViews),
                  context.palette.brand),
              isDarkMode: isDarkMode,
              surfaceColor: surfaceColor,
              textColor: textColor,
              subtitleColor: subtitleColor,
            ),
          ),
          const SizedBox(width: PostgramSpacing.space2),
          // Reach
          Expanded(
            child: _buildMetricCard(
              context: context,
              icon: Icons.people_outline,
              label: 'Reach',
              value: NumberFormatter.format(_insights.reach),
              chart: _buildLineChart(_seriesFor(_insights.reach),
                  context.palette.link),
              isDarkMode: isDarkMode,
              surfaceColor: surfaceColor,
              textColor: textColor,
              subtitleColor: subtitleColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard({
    required BuildContext context,
    required IconData icon,
    required String label,
    required String value,
    required Widget chart,
    required bool isDarkMode,
    required Color surfaceColor,
    required Color textColor,
    required Color subtitleColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        border: Border.all(
            color: isDarkMode
                ? context.palette.border
                : context.palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: PostgramTypography.captionStyle(context,
                  color: subtitleColor)),
          const SizedBox(height: PostgramSpacing.space1),
          Row(
            children: [
              Icon(icon, color: context.palette.brand, size: 20),
              const SizedBox(width: PostgramSpacing.space1),
              Text(value,
                  style: PostgramTypography.heading2Style(context,
                      color: textColor)),
            ],
          ),
          const SizedBox(height: PostgramSpacing.space2),
          SizedBox(height: 40, child: chart),
        ],
      ),
    );
  }

  Widget _buildLineChart(List<int> data, Color color) {
    return CustomPaint(
      size: const Size(double.infinity, 40),
      painter: _LineChartPainter(data: data, color: color),
    );
  }

  Widget _buildEngagementSection(BuildContext context, bool isDarkMode,
      Color surfaceColor, Color textColor, Color subtitleColor) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: PostgramSpacing.space3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: PostgramSpacing.space1),
            child: Text('Engagement',
                style: PostgramTypography.heading4Style(context,
                    color: textColor)),
          ),
          const SizedBox(height: PostgramSpacing.space2),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.2,
            mainAxisSpacing: PostgramSpacing.space2,
            crossAxisSpacing: PostgramSpacing.space2,
            children: [
              _buildEngagementItem(Icons.favorite_outline, 'Likes',
                  NumberFormatter.format(_insights.likes)),
              _buildEngagementItem(Icons.chat_bubble_outline, 'Comments',
                  NumberFormatter.format(_insights.comments)),
              _buildEngagementItem(Icons.repeat_outlined, 'Reposts',
                  NumberFormatter.format(_insights.reposts)),
              _buildEngagementItem(Icons.share_outlined, 'Shares',
                  NumberFormatter.format(_insights.shares)),
              _buildEngagementItem(Icons.bookmark_outline, 'Bookmarks',
                  NumberFormatter.format(_insights.bookmarks)),
              _buildEngagementItem(
                  Icons.pie_chart_outline,
                  'Engagement',
                  '${_insights.engagementRate.toStringAsFixed(1)}%',
                  showChart: true),
            ],
          ),
          const SizedBox(height: PostgramSpacing.space3),
          // Engagement Rate
          Container(
            padding: const EdgeInsets.all(PostgramSpacing.space3),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
              border: Border.all(
                  color: isDarkMode
                      ? context.palette.border
                      : context.palette.border),
            ),
            child: Row(
              children: [
                Icon(Icons.analytics_outlined,
                    color: context.palette.brand),
                const SizedBox(width: PostgramSpacing.space2),
                Text('Engagement Rate',
                    style: PostgramTypography.bodyStyle(context,
                        color: textColor)),
                const Spacer(),
                Text('${_insights.engagementRate.toStringAsFixed(1)}%',
                    style: PostgramTypography.heading4Style(context,
                        color: context.palette.brand)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEngagementItem(IconData icon, String label, String value,
      {bool showChart = false}) {
    return Container(
      padding: const EdgeInsets.all(PostgramSpacing.space2),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: context.palette.brand, size: 20),
          const SizedBox(height: PostgramSpacing.space1),
          Text(label,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          const SizedBox(height: PostgramSpacing.space1),
          Text(value,
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: context.palette.textPrimary)),
        ],
      ),
    );
  }

  Widget _buildPerformanceSummary(BuildContext context, bool isDarkMode,
      Color surfaceColor, Color textColor, Color subtitleColor) {
    return Container(
      margin: const EdgeInsets.all(PostgramSpacing.space3),
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        border: Border.all(
            color: isDarkMode
                ? context.palette.border
                : context.palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Performance Summary',
              style:
                  PostgramTypography.heading4Style(context, color: textColor)),
          const SizedBox(height: PostgramSpacing.space2),
          Text(
            _insights.totalViews > 0
                ? '${_insights.likes + _insights.comments + _insights.reposts} total engagements across ${_insights.totalViews} views (${_insights.engagementRate.toStringAsFixed(1)}% rate).'
                : 'Engagement breakdown will update as viewers interact with this post.',
            style: PostgramTypography.bodyStyle(context, color: textColor),
          ),
          const SizedBox(height: PostgramSpacing.space3),
          // Mini bar chart
          SizedBox(
            height: 80,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildBarChartItem(
                    'Likes', _insights.likes, context.palette.brand),
                _buildBarChartItem('Reposts', _insights.reposts, context.palette.link),
                _buildBarChartItem(
                    'Comments', _insights.comments, PostgramColors.secondaryViolet),
              ],
            ),
          ),
          const SizedBox(height: PostgramSpacing.space1),
          Center(
              child: Text('Likes vs. Reposts vs. Comments',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600))),
        ],
      ),
    );
  }

  Widget _buildBarChartItem(String label, int value, Color color) {
    final maxRaw = [_insights.likes, _insights.reposts, _insights.comments, 1]
        .reduce((a, b) => a > b ? a : b);
    final maxValue = maxRaw.toDouble();
    final height = ((value / maxValue) * 60).clamp(4.0, 60.0);
    return Column(
      children: [
        Container(
          width: 40,
          height: height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(height: 4),
        Text(label,
            style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
      ],
    );
  }
}

// Custom painter for line chart
class _LineChartPainter extends CustomPainter {
  final List<int> data;
  final Color color;

  _LineChartPainter({required this.data, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final maxValue = data.reduce((a, b) => a > b ? a : b).toDouble();
    final minValue = data.reduce((a, b) => a < b ? a : b).toDouble();
    final valueRange = maxValue - minValue;

    final points = <Offset>[];
    for (int i = 0; i < data.length; i++) {
      final x = size.width * (i / (data.length - 1));
      final y =
          size.height - (size.height * ((data[i] - minValue) / valueRange));
      points.add(Offset(x, y));
    }

    // Draw line
    canvas.drawPoints(ui.PointMode.polygon, points, paint);

    // Fill area under line
    final fillPaint = Paint()
      ..color = color.withValues(alpha: 0.1)
      ..style = PaintingStyle.fill;

    final fillPoints = [
      ...points,
      Offset(size.width, size.height),
      Offset(0, size.height)
    ];
    final positions = Float32List.fromList([
      for (final point in fillPoints) ...[point.dx, point.dy],
    ]);
    canvas.drawVertices(
      ui.Vertices.raw(ui.VertexMode.triangleFan, positions),
      ui.BlendMode.srcOver,
      fillPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
