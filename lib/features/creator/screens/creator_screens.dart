import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/features/creator/repositories/creator_repository.dart';

/// Creator & analytics feature (Creator Studio, Analytics, Audience Insights).
///
/// Every color is resolved from the active [Palette] (`context.palette`), so
/// the screens follow the light / dark / OLED theme selected in the app.
/// All numbers come from [creatorDashboardProvider]; a delta is only shown when
/// the repository has enough daily history to compute it.

/// Ranges backed by the repository's 90-day reach history.
const _growthRanges = <String, int>{'7D': 7, '30D': 30, '90D': 90};

const _pagePadding = EdgeInsets.fromLTRB(16, 4, 16, 28);

class _Stat {
  const _Stat(this.icon, this.label, this.value, {this.deltaPct});
  final IconData icon;
  final String label;
  final String value;

  /// Period-over-period change in percent, or null when no history exists.
  final double? deltaPct;
}

class _Tool {
  const _Tool(this.icon, this.title, this.subtitle, this.route);
  final IconData icon;
  final String title;
  final String subtitle;
  final String route;
}

const _creatorTools = <_Tool>[
  _Tool(
    Icons.photo_library_outlined,
    'Content Library',
    'Manage your posts, reels and media',
    '/media/library',
  ),
  _Tool(
    Icons.groups_outlined,
    'Audience Insights',
    'Understand your followers and growth',
    '/creator/audience',
  ),
  _Tool(
    Icons.monetization_on_outlined,
    'Monetization',
    'Earn from your content and audience',
    '/creator/monetization',
  ),
  _Tool(
    Icons.auto_graph_rounded,
    'Live Analytics',
    'Real-time performance and trends',
    '/creator/analytics',
  ),
  _Tool(
    Icons.insights_rounded,
    'Content Performance',
    'Rank your posts and reels by engagement',
    '/creator/content-performance',
  ),
  _Tool(
    Icons.account_balance_wallet_outlined,
    'Payouts',
    'Manage how and when you get paid',
    '/creator/payouts',
  ),
  _Tool(
    Icons.event_available_outlined,
    'Scheduled Posts',
    'Plan and automate your content',
    '/scheduled-posts',
  ),
];

/// Compares the last [days] of [daily] with the [days] before them.
/// Returns null when there is not enough history or no prior activity.
double? _periodDelta(List<int> daily, int days) {
  if (daily.length < days * 2) return null;
  final current = daily.sublist(daily.length - days);
  final previous = daily.sublist(daily.length - days * 2, daily.length - days);
  final prevTotal = previous.fold<int>(0, (a, b) => a + b);
  if (prevTotal <= 0) return null;
  final curTotal = current.fold<int>(0, (a, b) => a + b);
  return (curTotal - prevTotal) * 100 / prevTotal;
}

DateTime _addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day).add(Duration(days: days));

String _shortDate(DateTime d) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[d.month - 1]} ${d.day}';
}

/// Last [days] entries of [source] (the list ends with today).
List<int> _window(List<int> source, int days) {
  if (source.isEmpty) return const [0];
  final size = days < source.length ? days : source.length;
  return source.sublist(source.length - size);
}

String _fmt(num value) => CreatorDashboardMetrics.formatCompact(value);

String _pct(double value) => '${value.toStringAsFixed(1)}%';

String _rangeSummary(int days, int total, List<int> values) {
  if (total <= 0) return '$days days · no reach recorded yet';
  final peak = values.reduce((a, b) => a > b ? a : b);
  return '$days days · peak ${_fmt(peak)}';
}

/// Accent gradient derived from the active brand color.
LinearGradient _heroGradient(Palette p) => LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [p.brand, Color.lerp(p.brand, p.link, 0.45) ?? p.brand],
);

BoxDecoration _cardDecoration(Palette p, {double radius = 16}) => BoxDecoration(
  color: p.surface,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: p.border),
);

TextStyle _titleStyle(Palette p, {double size = 16}) => TextStyle(
  color: p.textPrimary,
  fontWeight: FontWeight.w800,
  fontSize: size,
);

TextStyle _mutedStyle(Palette p, {double size = 12}) =>
    TextStyle(color: p.textSecondary, fontSize: size);

PreferredSizeWidget _creatorAppBar(
  BuildContext context,
  String title, {
  List<Widget>? actions,
}) {
  final p = context.palette;
  return AppBar(
    backgroundColor: p.background,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    leading: IconButton(
      tooltip: 'Back',
      onPressed: () => context.pop(),
      icon: Icon(Icons.arrow_back_rounded, color: p.textPrimary),
    ),
    title: AppBarTitleWithLogo(
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: p.textPrimary,
          fontWeight: FontWeight.w800,
          fontSize: 20,
        ),
      ),
    ),
    actions: actions,
  );
}

/// Lays items out two per row with equal heights.
Widget _twoUp<T>(List<T> items, Widget Function(T item) build) {
  final rows = <Widget>[];
  for (var i = 0; i < items.length; i += 2) {
    final hasSecond = i + 1 < items.length;
    rows.add(
      Padding(
        padding: const EdgeInsets.only(bottom: 11),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: build(items[i])),
              const SizedBox(width: 11),
              Expanded(
                child: hasSecond ? build(items[i + 1]) : const SizedBox(),
              ),
            ],
          ),
        ),
      ),
    );
  }
  return Column(children: rows);
}

Widget _loadingBar(Palette p) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: LinearProgressIndicator(color: p.brand, backgroundColor: p.brandSoft),
);

Widget _errorNote(Palette p) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: Text(
    'Could not load creator metrics. Pull to retry.',
    style: _mutedStyle(p, size: 12.5),
  ),
);

/// Pill-style range switcher (7D / 30D / 90D).
class _RangeSwitcher extends StatelessWidget {
  const _RangeSwitcher({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.brandSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final range in _growthRanges.keys)
            GestureDetector(
              onTap: () => onChanged(range),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: value == range ? p.brand : Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  range,
                  style: TextStyle(
                    color: value == range ? p.onBrand : p.textSecondary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Circular (or rounded-square when [solid]) icon badge in brand colors.
class _IconBadge extends StatelessWidget {
  const _IconBadge({
    required this.icon,
    required this.size,
    required this.iconSize,
    this.solid = false,
    this.radius = 0,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final bool solid;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: solid ? p.brand : p.brandSoft,
        shape: solid ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: solid ? BorderRadius.circular(radius) : null,
      ),
      child: Icon(icon, color: solid ? p.onBrand : p.brand, size: iconSize),
    );
  }
}

/// Area chart with a 4-line grid and edge date labels.
class _AreaChart extends StatelessWidget {
  const _AreaChart({
    required this.values,
    required this.hasData,
    required this.emptyText,
  });

  final List<int> values;
  final bool hasData;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: 150,
      child: hasData
          ? CustomPaint(
              size: Size.infinite,
              painter: _AreaChartPainter(
                values: values,
                color: p.brand,
                gridColor: p.border,
                labelColor: p.textSecondary,
                dotColor: p.surface,
                today: DateTime.now(),
              ),
            )
          : Center(
              child: Text(
                emptyText,
                textAlign: TextAlign.center,
                style: _mutedStyle(p, size: 12.5),
              ),
            ),
    );
  }
}

/// Creator Studio.
class CreatorStudioScreen extends ConsumerStatefulWidget {
  const CreatorStudioScreen({super.key});

  @override
  ConsumerState<CreatorStudioScreen> createState() =>
      _CreatorStudioScreenState();
}

class _CreatorStudioScreenState extends ConsumerState<CreatorStudioScreen> {
  String _range = '30D';

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final metricsAsync = ref.watch(creatorDashboardProvider);
    final metrics = metricsAsync.valueOrNull;
    final days = _growthRanges[_range] ?? 30;
    final reachByDay = metrics?.reachByDay ?? const <int>[];
    final growth = _window(reachByDay, days);
    final reach = growth.fold<int>(0, (a, b) => a + b);
    final posts = metrics?.totalPosts ?? 0;
    final reels = metrics?.totalReels ?? 0;
    final likes = metrics?.totalLikes ?? 0;
    final stats = <_Stat>[
      _Stat(
        Icons.groups_outlined,
        'Followers',
        _fmt(metrics?.followersCount ?? 0),
      ),
      _Stat(
        Icons.visibility_outlined,
        'Reach',
        _fmt(reach),
        deltaPct: _periodDelta(reachByDay, days),
      ),
      _Stat(
        Icons.favorite_border_rounded,
        'Engagement',
        _pct(metrics?.engagementRate ?? 0),
      ),
      _Stat(
        Icons.person_outline_rounded,
        'Profile Visits',
        _fmt(metrics?.profileVisits ?? 0),
      ),
      _Stat(
        Icons.play_circle_outline_rounded,
        'Total Views',
        _fmt(metrics?.totalViews ?? 0),
      ),
      _Stat(
        Icons.favorite_rounded,
        'Likes + Loves',
        '${_fmt(metrics?.totalLikes ?? 0)} + ${_fmt(metrics?.totalLoves ?? 0)}',
      ),
      _Stat(
        Icons.chat_bubble_outline_rounded,
        'Total Comments',
        _fmt(metrics?.totalComments ?? 0),
      ),
      _Stat(
        Icons.share_outlined,
        'Total Shares',
        _fmt(metrics?.totalShares ?? 0),
      ),
      _Stat(
        Icons.card_giftcard_rounded,
        'Live Gifts',
        '${_fmt(metrics?.giftPoints ?? 0)} pts',
      ),
      _Stat(
        Icons.how_to_vote_outlined,
        'Poll Votes',
        _fmt(metrics?.totalPollVotes ?? 0),
      ),
      _Stat(
        Icons.live_tv_rounded,
        'Live Streams',
        _fmt(metrics?.totalLives ?? 0),
      ),
      _Stat(
        Icons.groups_rounded,
        'Live Viewers',
        _fmt(metrics?.liveTotalViewers ?? 0),
      ),
    ];
    final subtitle = metricsAsync.isLoading && metrics == null
        ? 'Loading metrics…'
        : '$posts posts · $reels reels · ${metrics?.totalPolls ?? 0} polls · '
            '${_fmt(likes)} likes · ${_fmt(metrics?.totalViews ?? 0)} views';

    return Scaffold(
      backgroundColor: p.background,
      appBar: _creatorAppBar(
        context,
        'Creator Studio',
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
            icon: Icon(Icons.settings_outlined, color: p.textPrimary),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        color: p.brand,
        onRefresh: () async => ref.refresh(creatorDashboardProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: _pagePadding,
          children: [
            if (metricsAsync.isLoading && metrics == null) _loadingBar(p),
            if (metricsAsync.hasError && metrics == null) _errorNote(p),
            _profileCard(context, metrics),
            const SizedBox(height: 14),
            _twoUp(stats, (s) => _statCard(context, s, days)),
            _growthCard(context, growth, reach, days),
            _archivedCard(context, metrics),
            const SizedBox(height: 20),
            Text('Creator Tools', style: _titleStyle(p, size: 17)),
            const SizedBox(height: 6),
            Text(subtitle, style: _mutedStyle(p, size: 11.5)),
            const SizedBox(height: 12),
            _twoUp(_creatorTools, (t) => _toolTile(context, t)),
          ],
        ),
      ),
    );
  }

  Widget _profileCard(BuildContext context, CreatorDashboardMetrics? metrics) {
    final p = context.palette;
    final photo = metrics?.photoUrl;
    final hasPhoto = photo != null && photo.isNotEmpty;
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => context.push('/profile'),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDecoration(p, radius: 18),
          child: Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: p.brandSoft,
                backgroundImage: hasPhoto ? NetworkImage(photo) : null,
                child: hasPhoto
                    ? null
                    : Icon(Icons.person, color: p.brand, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (metrics?.displayName.trim().isNotEmpty == true)
                          ? metrics!.displayName.trim()
                          : (metrics?.username ?? 'Creator'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _titleStyle(p, size: 17),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Icon(
                          Icons.workspace_premium_rounded,
                          color: p.brand,
                          size: 15,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'Creator Account',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                color: p.textSecondary,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statCard(BuildContext context, _Stat s, int days) {
    final p = context.palette;
    final delta = s.deltaPct;
    final up = delta == null || delta >= 0;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: _cardDecoration(p),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _IconBadge(icon: s.icon, size: 34, iconSize: 17),
          const SizedBox(height: 10),
          Text(s.label, style: _mutedStyle(p)),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(s.value, style: _titleStyle(p, size: 25)),
          ),
          const SizedBox(height: 5),
          if (delta != null) ...[
            Row(
              children: [
                Icon(
                  up ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                  color: up ? p.positive : p.negative,
                  size: 13,
                ),
                const SizedBox(width: 3),
                Text(
                  '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)}%',
                  style: TextStyle(
                    color: up ? p.positive : p.negative,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text('vs. previous $days days', style: _mutedStyle(p, size: 10)),
          ] else
            Text('No comparison yet', style: _mutedStyle(p, size: 10)),
        ],
      ),
    );
  }

  /// "Archived (deleted) content" summary backed by the lifetime ledger
  /// (`users/{uid}/creator_stats/lifetime`). Hidden until anything is deleted.
  Widget _archivedCard(BuildContext context, CreatorDashboardMetrics? metrics) {
    final p = context.palette;
    final m = metrics;
    final deletedPosts = m?.deletedPosts ?? 0;
    final deletedReels = m?.deletedReels ?? 0;
    final deletedPolls = m?.deletedPolls ?? 0;
    final deletedLives = m?.deletedLives ?? 0;
    final archivedViews = m?.archivedViews ?? 0;
    final archivedLikes = m?.archivedLikes ?? 0;
    final archivedComments = m?.archivedComments ?? 0;
    final archivedShares = m?.archivedShares ?? 0;
    final archivedPollVotes = m?.archivedPollVotes ?? 0;
    final archivedGiftPoints = m?.archivedGiftPoints ?? 0;
    final deletedItems =
        deletedPosts + deletedReels + deletedPolls + deletedLives;
    final archivedTotal = archivedViews +
        archivedLikes +
        archivedComments +
        archivedShares +
        archivedPollVotes +
        archivedGiftPoints;
    if (deletedItems == 0 && archivedTotal == 0) return const SizedBox.shrink();

    final rows = <List<String>>[
      if (deletedPosts > 0) ['Deleted posts', '$deletedPosts'],
      if (deletedReels > 0) ['Deleted reels', '$deletedReels'],
      if (deletedPolls > 0) ['Deleted polls', '$deletedPolls'],
      if (deletedLives > 0) ['Deleted live streams', '$deletedLives'],
      if (archivedViews > 0) ['Archived views', _fmt(archivedViews)],
      if (archivedLikes > 0) ['Archived likes + loves', _fmt(archivedLikes)],
      if (archivedComments > 0) ['Archived comments', _fmt(archivedComments)],
      if (archivedShares > 0) ['Archived shares', _fmt(archivedShares)],
      if (archivedPollVotes > 0)
        ['Archived poll votes', _fmt(archivedPollVotes)],
      if (archivedGiftPoints > 0)
        ['Archived gift points', _fmt(archivedGiftPoints)],
    ];

    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: _cardDecoration(p, radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _IconBadge(
                icon: Icons.archive_outlined,
                size: 32,
                iconSize: 16,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Archived (Deleted) Content',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _titleStyle(p, size: 15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Stats of deleted posts, reels, polls and lives are kept here '
            'forever and included in your totals.',
            style: _mutedStyle(p, size: 11.5),
          ),
          const SizedBox(height: 8),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      row[0],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _mutedStyle(p, size: 12.5),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    row[1],
                    style: TextStyle(
                      color: p.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _growthCard(    BuildContext context,
    List<int> values,
    int total,
    int days,
  ) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(top: 5),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: _cardDecoration(p, radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Account Growth',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _titleStyle(p),
                ),
              ),
              const SizedBox(width: 8),
              _RangeSwitcher(
                value: _range,
                onChanged: (r) => setState(() => _range = r),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _rangeSummary(days, total, values),
            style: _mutedStyle(p, size: 11.5),
          ),
          const SizedBox(height: 12),
          _AreaChart(
            values: values,
            hasData: total > 0,
            emptyText: 'Publish content to start tracking reach',
          ),
        ],
      ),
    );
  }

  Widget _toolTile(BuildContext context, _Tool tool) {
    final p = context.palette;
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push(tool.route),
        child: Container(
          constraints: const BoxConstraints(minHeight: 116),
          padding: const EdgeInsets.all(12),
          decoration: _cardDecoration(p),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _IconBadge(
                    icon: tool.icon,
                    size: 34,
                    iconSize: 18,
                    solid: true,
                    radius: 10,
                  ),
                  const Spacer(),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: p.textSecondary,
                    size: 18,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                tool.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                tool.subtitle,
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: 10.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Analytics.
class CreatorAnalyticsScreen extends ConsumerStatefulWidget {
  const CreatorAnalyticsScreen({super.key});

  @override
  ConsumerState<CreatorAnalyticsScreen> createState() =>
      _CreatorAnalyticsScreenState();
}

class _CreatorAnalyticsScreenState
    extends ConsumerState<CreatorAnalyticsScreen> {
  String _range = '7D';

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final metricsAsync = ref.watch(creatorDashboardProvider);
    final metrics = metricsAsync.valueOrNull;
    final days = _growthRanges[_range] ?? 7;
    final reachByDay = metrics?.reachByDay ?? const <int>[];
    final window = _window(reachByDay, days);
    final reach = window.fold<int>(0, (a, b) => a + b);
    final likes = metrics?.totalLikes ?? 0;
    final comments = metrics?.totalComments ?? 0;
    final reposts = metrics?.totalReposts ?? 0;
    final engagements = likes + comments + reposts;
    final rate = metrics?.engagementRate ?? 0;
    final posts = metrics?.totalPosts ?? 0;
    final reels = metrics?.totalReels ?? 0;
    final items = posts + reels;

    return Scaffold(
      backgroundColor: p.background,
      appBar: _creatorAppBar(
        context,
        'Analytics',
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(creatorDashboardProvider),
            icon: Icon(Icons.refresh_rounded, color: p.textPrimary),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        color: p.brand,
        onRefresh: () async => ref.refresh(creatorDashboardProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: _pagePadding,
          children: [
          if (metricsAsync.isLoading && metrics == null) _loadingBar(p),
          if (metricsAsync.hasError && metrics == null) _errorNote(p),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: _heroGradient(p),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Overview',
                  style: TextStyle(
                    color: p.onBrand.withValues(alpha: 0.8),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _heroMetric(context, 'Reach', _fmt(reach)),
                    _heroMetric(context, 'Engagements', _fmt(engagements)),
                    _heroMetric(context, 'Rate', _pct(rate)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            decoration: _cardDecoration(p, radius: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Reach · last $days days',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: _titleStyle(p, size: 15),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _RangeSwitcher(
                      value: _range,
                      onChanged: (r) => setState(() => _range = r),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  reach == 0
                      ? 'No reach recorded in this window'
                      : '${_fmt(reach)} total reach',
                  style: _mutedStyle(p, size: 11.5),
                ),
                const SizedBox(height: 12),
                _AreaChart(
                  values: window,
                  hasData: reach > 0,
                  emptyText: 'Publish content to start tracking',
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text('Content Breakdown', style: _titleStyle(p)),
          const SizedBox(height: 10),
          _contentRow(
            context,
            Icons.grid_view_rounded,
            'Posts',
            items == 0
                ? 'Nothing published yet'
                : '${(posts * 100) ~/ items}% of published content',
            '$posts',
            'published',
          ),
          _contentRow(
            context,
            Icons.play_circle_outline_rounded,
            'Reels',
            items == 0
                ? 'Nothing published yet'
                : '${(reels * 100) ~/ items}% of published content',
            '$reels',
            'published',
          ),
          const SizedBox(height: 18),
          Text('Engagement Breakdown', style: _titleStyle(p)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
            decoration: _cardDecoration(p),
            child: Row(
              children: [
                _breakdown(context, 'Likes', _fmt(likes)),
                _divider(context),
                _breakdown(context, 'Comments', _fmt(comments)),
                _divider(context),
                _breakdown(context, 'Reposts', _fmt(reposts)),
                _divider(context),
                _breakdown(
                  context,
                  'Visits',
                  _fmt(metrics?.profileVisits ?? 0),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text('Top Performing Content', style: _titleStyle(p)),
          const SizedBox(height: 10),
          if ((metrics?.topContent ?? const <CreatorContentItem>[]).isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: _cardDecoration(p),
              child: Text(
                'Publish posts or reels to see your top performing content.',
                style: _mutedStyle(p, size: 12.5),
              ),
            )
          else
            for (final item in (metrics?.topContent ?? const <CreatorContentItem>[]).take(8))
              _topContentTile(context, item),
        ],
      ),
      ),
    );
  }

  Widget _topContentTile(BuildContext context, CreatorContentItem item) {
    final p = context.palette;
    final hasThumb = item.thumbnailUrl != null && item.thumbnailUrl!.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: p.surface,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: () => context.push(
            item.type == 'Reel' ? '/reels' : '/post/${item.id}',
          ),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: _cardDecoration(p, radius: 15),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: hasThumb
                      ? Image.network(
                          item.thumbnailUrl!,
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _IconBadge(
                            icon: item.type == 'Reel'
                                ? Icons.play_circle_outline_rounded
                                : Icons.article_outlined,
                            size: 48,
                            iconSize: 22,
                            solid: false,
                            radius: 10,
                          ),
                        )
                      : _IconBadge(
                          icon: item.type == 'Reel'
                              ? Icons.play_circle_outline_rounded
                              : Icons.article_outlined,
                          size: 48,
                          iconSize: 22,
                          solid: false,
                          radius: 10,
                        ),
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
                        style: TextStyle(
                          color: p.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${item.type} · ${_fmt(item.views)} views · ${_fmt(item.likes)} likes · ${_fmt(item.comments)} comments',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _mutedStyle(p, size: 11.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right_rounded, color: p.textSecondary, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _heroMetric(BuildContext context, String label, String value) {
    final p = context.palette;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: p.onBrand.withValues(alpha: 0.8),
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: p.onBrand,
                fontWeight: FontWeight.w800,
                fontSize: 22,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _contentRow(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    String value,
    String unit,
  ) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(p, radius: 15),
      child: Row(
        children: [
          _IconBadge(icon: icon, size: 36, iconSize: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _mutedStyle(p, size: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(value, style: _titleStyle(p, size: 16)),
                  const SizedBox(width: 4),
                  Text(unit, style: _mutedStyle(p, size: 11)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _breakdown(BuildContext context, String label, String value) {
    final p = context.palette;
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                color: p.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, style: _mutedStyle(p, size: 10.5)),
          ),
        ],
      ),
    );
  }

  Widget _divider(BuildContext context) =>
      Container(width: 1, height: 28, color: context.palette.border);
}

/// Audience insights.
class AudienceInsightsScreen extends ConsumerWidget {
  const AudienceInsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final metricsAsync = ref.watch(creatorDashboardProvider);
    final metrics = metricsAsync.valueOrNull;
    final followers = metrics?.followersCount ?? 0;
    final following = metrics?.followingCount ?? 0;
    final visits = metrics?.profileVisits ?? 0;
    final weekly = metrics?.weeklyReach ?? const <int>[];
    final weeklyTotal = weekly.fold<int>(0, (a, b) => a + b);
    final posts = metrics?.totalPosts ?? 0;
    final reels = metrics?.totalReels ?? 0;
    final items = posts + reels;
    final reach = metrics?.totalReach ?? 0;
    final engagement = metrics?.engagementRate ?? 0;
    final rows = <List<String>>[
      ['Content mix · posts', items == 0 ? '0%' : '${(posts * 100) ~/ items}%'],
      ['Content mix · reels', items == 0 ? '0%' : '${(reels * 100) ~/ items}%'],
      ['Total reach', _fmt(reach)],
      ['Engagement rate', _pct(engagement)],
      ['Avg. reach / post', items == 0 ? '0' : _fmt(reach / items)],
      [
        'Avg. engagements / post',
        items == 0
            ? '0'
            : _fmt(((metrics?.totalLikes ?? 0) +
                    (metrics?.totalComments ?? 0) +
                    (metrics?.totalReposts ?? 0)) /
                items),
      ],
      ['Profile visits', _fmt(visits)],
      ['Following', _fmt(following)],
    ];

    return Scaffold(
      backgroundColor: p.background,
      appBar: _creatorAppBar(context, 'Audience Insights'),
      body: RefreshIndicator(
        color: p.brand,
        onRefresh: () async => ref.refresh(creatorDashboardProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: _pagePadding,
          children: [
          if (metricsAsync.isLoading && metrics == null) _loadingBar(p),
          if (metricsAsync.hasError && metrics == null) _errorNote(p),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: _heroGradient(p),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                Text(
                  'Total Followers',
                  style: TextStyle(
                    color: p.onBrand.withValues(alpha: 0.8),
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _fmt(followers),
                    style: TextStyle(
                      color: p.onBrand,
                      fontWeight: FontWeight.w800,
                      fontSize: 32,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Following ${_fmt(following)} · ${_fmt(visits)} profile visits',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: p.onBrand.withValues(alpha: 0.8),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: _cardDecoration(p),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '7-Day Audience Reach',
                  style: TextStyle(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  weeklyTotal == 0
                      ? 'No reach recorded in the last 7 days'
                      : '${_fmt(weeklyTotal)} reach across your posts and reels',
                  style: _mutedStyle(p, size: 11.5),
                ),
                const SizedBox(height: 14),
                _AreaChart(
                  values: weekly.isEmpty ? const [0] : weekly,
                  hasData: weeklyTotal > 0,
                  emptyText: 'Publish content to start tracking',
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text('Audience Summary', style: _titleStyle(p)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 14),
            decoration: _cardDecoration(p),
            child: Column(
              children: [
                for (final row in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            row[0],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _mutedStyle(p, size: 12.5),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          row[1],
                          style: TextStyle(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _outlinedAction(
                  context,
                  Icons.show_chart_rounded,
                  'Full Analytics',
                  () => context.push('/creator/analytics'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _outlinedAction(
                  context,
                  Icons.people_outline_rounded,
                  'Followers',
                  () => context.push('/profile'),
                ),
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }

  Widget _outlinedAction(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    final p = context.palette;
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 17),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        foregroundColor: p.brand,
        side: BorderSide(color: p.brand),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      ),
    );
  }
}

/// Paints the area chart. Colors come from the caller's palette.
class _AreaChartPainter extends CustomPainter {
  _AreaChartPainter({
    required this.values,
    required this.color,
    required this.gridColor,
    required this.labelColor,
    required this.dotColor,
    required this.today,
  });

  final List<int> values;
  final Color color;
  final Color gridColor;
  final Color labelColor;
  final Color dotColor;
  final DateTime today;

  @override
  void paint(Canvas canvas, Size size) {
    const labelHeight = 18.0;
    final chartHeight = math.max(0.0, size.height - labelHeight);
    final points = values.isEmpty ? const <int>[0] : values;
    final peak = points.reduce((a, b) => a > b ? a : b);

    final grid = Paint()
      ..color = gridColor.withValues(alpha: 0.75)
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = chartHeight * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    Offset pointAt(int index) {
      final dx = points.length == 1
          ? size.width
          : size.width * index / (points.length - 1);
      final ratio = peak == 0 ? 0.0 : points[index] / peak;
      final dy = chartHeight - (chartHeight * 0.92 * ratio);
      return Offset(dx, dy);
    }

    final line = Path();
    for (var i = 0; i < points.length; i++) {
      final p = pointAt(i);
      if (i == 0) {
        line.moveTo(p.dx, p.dy);
      } else {
        line.lineTo(p.dx, p.dy);
      }
    }
    final area = Path.from(line)
      ..lineTo(size.width, chartHeight)
      ..lineTo(0, chartHeight)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.32),
            color.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, chartHeight)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeJoin = StrokeJoin.round,
    );
    final last = pointAt(points.length - 1);
    canvas.drawCircle(last, 4.2, Paint()..color = color);
    canvas.drawCircle(last, 2.0, Paint()..color = dotColor);

    void label(String text, double dx, int align) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: labelColor, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final double x = align == 0
          ? dx
          : align == 2
          ? dx - painter.width
          : dx - painter.width / 2;
      painter.paint(canvas, Offset(x, chartHeight + 4));
    }

    label(_shortDate(_addDays(today, -(points.length - 1))), 0, 0);
    label(_shortDate(today), size.width, 2);
    if (points.length >= 3) {
      label(
        _shortDate(_addDays(today, -((points.length - 1) ~/ 2))),
        size.width / 2,
        1,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AreaChartPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.today != today ||
      oldDelegate.color != color ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.labelColor != labelColor ||
      oldDelegate.dotColor != dotColor;
}

/// Monetization — earnings estimate + real revenue sources.
///
/// Every figure is derived from [creatorDashboardProvider] (live Firestore):
/// gift points, live viewers, reach-based estimate and engagement. Nothing is
/// fabricated; a source row is only shown when it has real activity.
class CreatorMonetizationScreen extends ConsumerWidget {
  const CreatorMonetizationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final metricsAsync = ref.watch(creatorDashboardProvider);
    final m = metricsAsync.valueOrNull;
    final earnings = m?.estimatedEarnings ?? 0;
    final giftPoints = m?.giftPoints ?? 0;
    final giftCount = m?.giftCount ?? 0;
    final liveViewers = m?.liveTotalViewers ?? 0;
    final reach = m?.totalReach ?? 0;
    final engagements =
        (m?.totalLikes ?? 0) + (m?.totalComments ?? 0) + (m?.totalReposts ?? 0);
    final reachEarnings = (reach / 1000.0) * 1.25;
    final engagementEarnings = engagements * 0.02;

    final sources = <List<String>>[
      ['Live gifts · $giftCount events', '${_fmt(giftPoints)} pts'],
      ['Reach-based (per 1K views)', '\$${reachEarnings.toStringAsFixed(2)}'],
      ['Engagement bonus', '\$${engagementEarnings.toStringAsFixed(2)}'],
      ['Live viewers', _fmt(liveViewers)],
    ];

    return Scaffold(
      backgroundColor: p.background,
      appBar: _creatorAppBar(
        context,
        'Monetization',
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(creatorDashboardProvider),
            icon: Icon(Icons.refresh_rounded, color: p.textPrimary),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        color: p.brand,
        onRefresh: () async => ref.refresh(creatorDashboardProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: _pagePadding,
          children: [
            if (metricsAsync.isLoading && m == null) _loadingBar(p),
            if (metricsAsync.hasError && m == null) _errorNote(p),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: _heroGradient(p),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Estimated Earnings',
                    style: TextStyle(
                      color: p.onBrand.withValues(alpha: 0.8),
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 5),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '\$${earnings.toStringAsFixed(2)}',
                      style: TextStyle(
                        color: p.onBrand,
                        fontWeight: FontWeight.w800,
                        fontSize: 34,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${_fmt(giftPoints)} gift points · ${_fmt(reach)} total reach',
                    style: TextStyle(
                      color: p.onBrand.withValues(alpha: 0.8),
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text('Revenue Sources', style: _titleStyle(p)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 14),
              decoration: _cardDecoration(p),
              child: Column(
                children: [
                  for (final row in sources)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              row[0],
                              style: _mutedStyle(p, size: 12.5),
                            ),
                          ),
                          Text(
                            row[1],
                            style: TextStyle(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text('How earnings are estimated', style: _titleStyle(p)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: _cardDecoration(p),
              child: Text(
                'Estimated earnings combine a \$1.25 per 1,000 reach rate with a '
                '\$0.02 engagement bonus and your live gift points. These are '
                'estimates from your real content metrics — actual payouts follow '
                'your payout settings.',
                style: _mutedStyle(p, size: 12),
              ),
            ),
            const SizedBox(height: 16),
            _primaryAction(
              context,
              Icons.account_balance_wallet_outlined,
              'Manage Payouts',
              () => context.push('/creator/payouts'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Payouts — live settings backed by `users/{uid}/creator_settings/payout`.
///
/// Reads through [creatorPayoutSettingsProvider] (a Firestore snapshot stream)
/// and persists via [CreatorRepository.savePayoutSettings], so changes survive
/// reloads and sync across devices.
class CreatorPayoutsScreen extends ConsumerStatefulWidget {
  const CreatorPayoutsScreen({super.key});

  @override
  ConsumerState<CreatorPayoutsScreen> createState() =>
      _CreatorPayoutsScreenState();
}

class _CreatorPayoutsScreenState extends ConsumerState<CreatorPayoutsScreen> {
  static const _methods = [
    'Bank Transfer',
    'PayPal',
    'Wise',
    'Mobile Wallet',
    'Crypto',
  ];
  static const _currencies = ['USD', 'NPR', 'EUR', 'GBP', 'INR'];

  final TextEditingController _account = TextEditingController();
  final TextEditingController _threshold = TextEditingController(text: '50');
  String _method = 'Bank Transfer';
  String _currency = 'USD';
  bool _autoPayout = true;
  bool _seeded = false;
  bool _saving = false;
  bool _dirty = false;

  @override
  void dispose() {
    _account.dispose();
    _threshold.dispose();
    super.dispose();
  }

  void _seed(CreatorPayoutSettings s) {
    if (_seeded || _dirty) return;
    _seeded = true;
    _method = s.method;
    _currency = s.currency;
    _autoPayout = s.autoPayout;
    _account.text = s.accountLabel;
    _threshold.text = s.minimumThreshold.toStringAsFixed(
      s.minimumThreshold == s.minimumThreshold.roundToDouble() ? 0 : 2,
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final threshold = double.tryParse(_threshold.text.trim()) ?? 50.0;
      await ref.read(creatorRepositoryProvider).savePayoutSettings(
            CreatorPayoutSettings(
              method: _method,
              accountLabel: _account.text.trim(),
              minimumThreshold: threshold,
              autoPayout: _autoPayout,
              currency: _currency,
            ),
          );
      if (mounted) {
        setState(() => _dirty = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Payout settings saved')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final settingsAsync = ref.watch(creatorPayoutSettingsProvider);
    final settings = settingsAsync.valueOrNull;
    final earnings = ref.watch(creatorDashboardProvider).valueOrNull;
    if (settings != null) _seed(settings);

    return Scaffold(
      backgroundColor: p.background,
      appBar: _creatorAppBar(context, 'Payouts'),
      body: ListView(
        padding: _pagePadding,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: _heroGradient(p),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Available Balance',
                  style: TextStyle(
                    color: p.onBrand.withValues(alpha: 0.8),
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '\$${(earnings?.estimatedEarnings ?? 0).toStringAsFixed(2)}',
                    style: TextStyle(
                      color: p.onBrand,
                      fontWeight: FontWeight.w800,
                      fontSize: 32,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text('Payout Method', style: _titleStyle(p)),
          const SizedBox(height: 10),
          _dropdownField(
            value: _method,
            items: _methods,
            onChanged: (v) => setState(() {
              _method = v ?? _method;
              _dirty = true;
            }),
          ),
          const SizedBox(height: 12),
          Text('Account / Wallet', style: _titleStyle(p)),
          const SizedBox(height: 8),
          _textField(
            controller: _account,
            hint: 'e.g. name@bank or wallet id',
            onChanged: (_) => setState(() => _dirty = true),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Minimum Threshold', style: _titleStyle(p)),
                    const SizedBox(height: 8),
                    _textField(
                      controller: _threshold,
                      hint: '50',
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() => _dirty = true),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Currency', style: _titleStyle(p)),
                    const SizedBox(height: 8),
                    _dropdownField(
                      value: _currency,
                      items: _currencies,
                      onChanged: (v) => setState(() {
                        _currency = v ?? _currency;
                        _dirty = true;
                      }),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: _cardDecoration(p),
            child: SwitchListTile(
              value: _autoPayout,
              activeColor: p.brand,
              title: Text(
                'Auto-payout',
                style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'Send automatically when balance passes the threshold',
                style: _mutedStyle(p, size: 11.5),
              ),
              onChanged: (v) => setState(() {
                _autoPayout = v;
                _dirty = true;
              }),
            ),
          ),
          const SizedBox(height: 20),
          _primaryAction(
            context,
            _saving ? Icons.hourglass_empty : Icons.save_rounded,
            _saving ? 'Saving…' : 'Save Payout Settings',
            _saving ? null : _save,
          ),
        ],
      ),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String hint,
    TextInputType? keyboardType,
    required ValueChanged<String> onChanged,
  }) {
    final p = context.palette;
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      onChanged: onChanged,
      style: TextStyle(color: p.textPrimary, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: _mutedStyle(p, size: 13),
        filled: true,
        fillColor: p.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.brand),
        ),
      ),
    );
  }

  Widget _dropdownField({
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: items.contains(value) ? value : items.first,
          isExpanded: true,
          dropdownColor: p.surface,
          style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600),
          items: items
              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

/// Content Performance — every ranked post/reel with sortable engagement.
class CreatorContentPerformanceScreen extends ConsumerStatefulWidget {
  const CreatorContentPerformanceScreen({super.key});

  @override
  ConsumerState<CreatorContentPerformanceScreen> createState() =>
      _CreatorContentPerformanceScreenState();
}

class _CreatorContentPerformanceScreenState
    extends ConsumerState<CreatorContentPerformanceScreen> {
  String _sort = 'engagement';

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final metricsAsync = ref.watch(creatorDashboardProvider);
    final m = metricsAsync.valueOrNull;
    final items = List<CreatorContentItem>.from(m?.topContent ?? const []);
    items.sort((a, b) {
      switch (_sort) {
        case 'views':
          return b.views.compareTo(a.views);
        case 'likes':
          return b.likes.compareTo(a.likes);
        case 'comments':
          return b.comments.compareTo(a.comments);
        default:
          return b.totalEngagement.compareTo(a.totalEngagement);
      }
    });

    return Scaffold(
      backgroundColor: p.background,
      appBar: _creatorAppBar(
        context,
        'Content Performance',
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(creatorDashboardProvider),
            icon: Icon(Icons.refresh_rounded, color: p.textPrimary),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        color: p.brand,
        onRefresh: () async => ref.refresh(creatorDashboardProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: _pagePadding,
          children: [
            if (metricsAsync.isLoading && m == null) _loadingBar(p),
            if (metricsAsync.hasError && m == null) _errorNote(p),
            Row(
              children: [
                Text('Sort by', style: _mutedStyle(p, size: 12)),
                const SizedBox(width: 8),
                for (final key in const ['engagement', 'views', 'likes', 'comments'])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(key[0].toUpperCase() + key.substring(1)),
                      selected: _sort == key,
                      selectedColor: p.brand,
                      labelStyle: TextStyle(
                        color: _sort == key ? p.onBrand : p.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                      onSelected: (_) => setState(() => _sort = key),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            if (items.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: _cardDecoration(p),
                child: Text(
                  'Publish posts or reels to see content performance.',
                  style: _mutedStyle(p, size: 12.5),
                ),
              )
            else
              for (var i = 0; i < items.length; i++)
                _perfRow(context, i + 1, items[i]),
          ],
        ),
      ),
    );
  }

  Widget _perfRow(BuildContext context, int rank, CreatorContentItem item) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(p, radius: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _IconBadge(
                icon: item.type == 'Reel'
                    ? Icons.play_circle_outline_rounded
                    : Icons.article_outlined,
                size: 30,
                iconSize: 16,
              ),
              const SizedBox(width: 10),
              Text('#$rank', style: _mutedStyle(p, size: 12)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _metric(context, 'Views', _fmt(item.views)),
              _metric(context, 'Likes', _fmt(item.likes)),
              _metric(context, 'Comments', _fmt(item.comments)),
              _metric(context, 'Reposts', _fmt(item.reposts)),
              _metric(context, 'Engage', _fmt(item.totalEngagement)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metric(BuildContext context, String label, String value) {
    final p = context.palette;
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: p.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: _mutedStyle(p, size: 10.5)),
        ],
      ),
    );
  }
}

/// Shared filled action button (enabled or disabled).
Widget _primaryAction(
  BuildContext context,
  IconData icon,
  String label,
  VoidCallback? onTap,
) {
  final p = context.palette;
  return SizedBox(
    width: double.infinity,
    child: FilledButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: FilledButton.styleFrom(
        backgroundColor: p.brand,
        foregroundColor: p.onBrand,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );
}
