import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/feed/repositories/feed_analytics_repository.dart';

/// ============================================================================
/// FEED & RANKING ANALYTICS DASHBOARD  (spec §4)
/// ============================================================================
///
/// Internal admin dashboard. Every number comes from real Firestore reads via
/// [FeedAnalyticsRepository]; metrics that have no backing data yet are rendered
/// as "Not tracked" rather than a fabricated 0 (clearly distinguishing
/// unavailable from zero, per the spec). Data access is admin-gated by both the
/// security rules and the [FeedAnalyticsSnapshot.isAdmin] flag.
class FeedAnalyticsScreen extends ConsumerWidget {
  const FeedAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final async = ref.watch(feedAnalyticsProvider);

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        foregroundColor: p.textPrimary,
        title: const Text('Feed & Ranking Analytics'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(feedAnalyticsProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _Message(
          icon: Icons.error_outline_rounded,
          title: 'Could not load analytics',
          body: '$e',
        ),
        data: (snap) {
          if (!snap.isAdmin) {
            return const _Message(
              icon: Icons.lock_outline_rounded,
              title: 'Admins only',
              body: 'Feed & ranking analytics are restricted to moderation '
                  'admins. Ask an admin to grant the "admin" claim on your '
                  'account to view this dashboard.',
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.refresh(feedAnalyticsProvider.future),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                _sectionTitle(p, 'Feed performance'),
                _metricGrid(p, [
                  _Metric('Impressions', _fmt(snap.totalImpressions)),
                  _Metric('CTR', _pct(snap.ctr)),
                  _Metric('Avg position', _num(snap.avgPosition)),
                  _Metric('Empty-feed rate', _pct(snap.emptyFeedRate)),
                  _Metric('Negative feedback', _pct(snap.negativeFeedbackRate)),
                  _Metric('Avg latency', _ms(snap.avgLatencyMs)),
                ]),
                const SizedBox(height: 18),
                _sectionTitle(p, 'Ranking funnel'),
                _card(
                  p,
                  child: Column(
                    children: [
                      _funnelRow(p, 'Feed requests', _fmt(snap.totalRequests)),
                      _funnelRow(p, 'Candidates generated', _fmt(snap.totalCandidates)),
                      _funnelRow(
                        p,
                        'Filtered out',
                        '${_fmt(snap.totalFiltered)}'
                        '${snap.candidateFilterRate != null ? '  (${_pct(snap.candidateFilterRate)})' : ''}',
                      ),
                      _funnelRow(p, 'Impressions served', _fmt(snap.totalImpressions)),
                      _funnelRow(p, 'Opens (clicks)', _fmt(snap.totalOpens)),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _sectionTitle(p, 'Users & content'),
                _metricGrid(p, [
                  _Metric('Total users', _opt(snap.totalUsers)),
                  _Metric('New users', _opt(snap.newUsers)),
                  _Metric('Total posts', _opt(snap.totalPosts)),
                  _Metric('New posts', _opt(snap.newPosts)),
                ]),
                const SizedBox(height: 18),
                _sectionTitle(p, 'Daily · last ${snap.daily.isEmpty ? 0 : snap.daily.length} days'),
                if (snap.daily.isEmpty)
                  _card(p, child: _muted(p, 'No feed requests recorded yet.'))
                else
                  _card(
                    p,
                    child: Column(
                      children: [
                        _tableHeader(p),
                        for (final d in snap.daily.reversed) _tableRow(p, d),
                      ],
                    ),
                  ),
                const SizedBox(height: 18),
                _sectionTitle(p, 'Most recommended content'),
                if (snap.topContent.isEmpty)
                  _card(p, child: _muted(p, 'No impression data collected yet.'))
                else
                  _card(
                    p,
                    child: Column(
                      children: [for (final c in snap.topContent) _topRow(p, c)],
                    ),
                  ),
                const SizedBox(height: 24),
                _muted(
                  p,
                  'Following-vs-recommended split and per-user interest '
                  'distribution are not yet tracked; they light up once the '
                  'Phase-2b event producers (open/profile_visit/search/'
                  'not_interested) are wired to their UI hooks.',
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // --- small builders -------------------------------------------------------

  Widget _sectionTitle(Palette p, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: TextStyle(
            color: p.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      );

  Widget _card(Palette p, {required Widget child}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.border),
        ),
        child: child,
      );

  Widget _metricGrid(Palette p, List<_Metric> metrics) => GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 2.1,
        children: [
          for (final m in metrics)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.border),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.value,
                      style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(m.label,
                      style:
                          TextStyle(color: p.textMuted, fontSize: 12)),
                ],
              ),
            ),
        ],
      );

  Widget _funnelRow(Palette p, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(child: Text(label, style: TextStyle(color: p.textSecondary))),
            Text(value,
                style: TextStyle(
                    color: p.textPrimary, fontWeight: FontWeight.w700)),
          ],
        ),
      );

  Widget _tableHeader(Palette p) => _tableCells(p, [
        'Day',
        'Req',
        'Impr',
        'Opens',
        'CTR',
        'Empty',
      ], bold: true);

  Widget _tableRow(Palette p, FeedDailyPoint d) => _tableCells(p, [
        d.day.substring(5), // MM-DD
        _fmt(d.requests),
        _fmt(d.impressions),
        _fmt(d.opens),
        d.impressions > 0 ? _pct(d.opens / d.impressions) : '—',
        _fmt(d.emptyCount),
      ]);

  Widget _tableCells(Palette p, List<String> cells, {bool bold = false}) => Row(
        children: [
          for (final c in cells)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  c,
                  style: TextStyle(
                    color: bold ? p.textMuted : p.textPrimary,
                    fontSize: 12.5,
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ),
        ],
      );

  Widget _topRow(Palette p, TopContent c) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Expanded(
              child: Text(
                (c.caption != null && c.caption!.trim().isNotEmpty)
                    ? c.caption!.trim()
                    : 'Post ${c.postId}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: p.textPrimary),
              ),
            ),
            const SizedBox(width: 8),
            Text('${_fmt(c.impressions)} impr',
                style: TextStyle(color: p.textMuted, fontSize: 12)),
            const SizedBox(width: 10),
            Text('CTR ${c.ctr != null ? _pct(c.ctr) : '—'}',
                style: TextStyle(color: p.textSecondary, fontSize: 12)),
          ],
        ),
      );

  Widget _muted(Palette p, String text) =>
      Text(text, style: TextStyle(color: p.textMuted, fontSize: 12.5));

  // --- formatting -----------------------------------------------------------

  static String _fmt(int v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}k';
    return '$v';
  }

  static String _opt(int? v) => v == null ? 'Not tracked' : _fmt(v);

  static String _pct(double? v) =>
      v == null ? 'Not tracked' : '${(v * 100).toStringAsFixed(1)}%';

  static String _num(double? v) =>
      v == null ? 'Not tracked' : v.toStringAsFixed(1);

  static String _ms(double? v) =>
      v == null ? 'Not tracked' : '${v.round()} ms';
}

class _Metric {
  const _Metric(this.label, this.value);
  final String label;
  final String value;
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: p.textMuted),
            const SizedBox(height: 12),
            Text(title,
                style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(body,
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textMuted, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}
