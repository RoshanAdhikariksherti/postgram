import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:postgram/core/widgets/app_logo.dart';

import '../repositories/reels_analytics_repository.dart';

// Self-contained palette (mirrors media_admin_screens so the dashboard matches
// the existing admin look without depending on that file's private consts).
const _violet = Color(0xFF6425ED);
const _ink = Color(0xFF17143B);
const _muted = Color(0xFF70789C);
const _line = Color(0xFFE6E8F4);
const _surface = Color(0xFFF6F5FC);
const _good = Color(0xFF17A673);
const _warn = Color(0xFFE9A227);
const _bad = Color(0xFFE5484D);

class ReelsAnalyticsScreen extends StatefulWidget {
  const ReelsAnalyticsScreen({super.key});

  @override
  State<ReelsAnalyticsScreen> createState() => _ReelsAnalyticsScreenState();
}

class _ReelsAnalyticsScreenState extends State<ReelsAnalyticsScreen> {
  final TextEditingController _creatorCtrl = TextEditingController();
  final TextEditingController _videoCtrl = TextEditingController();

  bool _loading = true;
  bool _admin = false;
  String? _error;
  int? _days = 30; // null = All time

  ReelsAnalyticsSnapshot? _snapshot;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _creatorCtrl.dispose();
    _videoCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() {
        _loading = false;
        _error = 'Sign in as an administrator to view Reels analytics.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = await user.getIdTokenResult(true);
      final admin = token.claims?['admin'] == true;
      if (!admin) {
        if (!mounted) return;
        setState(() {
          _admin = false;
          _loading = false;
        });
        return;
      }
      final now = DateTime.now();
      final filter = ReelsAnalyticsFilter(
        from: _days == null
            ? null
            : DateTime(now.year, now.month, now.day)
                .subtract(Duration(days: _days! - 1)),
        to: _days == null ? null : now,
        creatorId: _creatorCtrl.text.trim().isEmpty
            ? null
            : _creatorCtrl.text.trim(),
        videoQuery: _videoCtrl.text.trim().isEmpty
            ? null
            : _videoCtrl.text.trim(),
      );
      final snapshot = await ReelsAnalyticsRepository(
        FirebaseFirestore.instance,
      ).load(filter);
      if (!mounted) return;
      setState(() {
        _admin = true;
        _snapshot = snapshot;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  void _setDays(int? days) {
    if (_days == days) return;
    setState(() => _days = days);
    unawaited(_load());
  }

  /// Public entry used by the filter text fields on submit.
  void unawaitedLoad() => unawaited(_load());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _surface,
      appBar: AppBar(
        backgroundColor: _surface,
        foregroundColor: _ink,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const AppBarTitleWithLogo(
          child: Text(
            'Reels Analytics',
            style: TextStyle(fontWeight: FontWeight.w700, color: _ink),
          ),
        ),
        actions: [
          if (_admin)
            IconButton(
              tooltip: 'Refresh',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _violet))
          : _error != null
          ? _EmptyState(
              icon: Icons.cloud_off_outlined,
              title: 'Analytics could not be loaded.',
              body: _error,
              action: 'Retry',
              onAction: _load,
            )
          : !_admin
          ? const _EmptyState(
              icon: Icons.lock_outline_rounded,
              title: 'Administrator access required',
              body:
                  'This dashboard reads admin-only analytics collections. '
                  'Only accounts with the admin claim can view it.',
            )
          : _buildDashboard(),
    );
  }

  Widget _buildDashboard() {
    final snap = _snapshot;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _FilterBar(
            days: _days,
            onDaysChanged: _setDays,
            creatorCtrl: _creatorCtrl,
            videoCtrl: _videoCtrl,
            onApply: _load,
          ),
          const SizedBox(height: 16),
          if (snap != null && snap.truncated)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: _Banner(
                icon: Icons.info_outline_rounded,
                color: _warn,
                text:
                    'Showing the most recent ${ReelsAnalyticsRepository.pageLimit} '
                    'reels in range — narrow the filters for a complete view.',
              ),
            ),
          if (snap != null) ...[
            const _SectionHeader(title: 'Overview'),
            _TotalsGrid(totals: snap.totals),
            const SizedBox(height: 20),
            const _SectionHeader(title: 'Feed system (daily rollups)'),
            _RollupPanel(rollups: snap.rollups),
            const SizedBox(height: 20),
            const _SectionHeader(title: 'Per-reel performance'),
            _ReelsTable(rows: snap.rows),
            const SizedBox(height: 20),
            const _SectionHeader(title: 'Recent reel events'),
            _EventsPanel(events: snap.recentEvents),
          ] else
            const _EmptyState(
              icon: Icons.insights_outlined,
              title: 'No analytics yet',
              body: 'Adjust the filters or check back once reels have traffic.',
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Filters
// ---------------------------------------------------------------------------

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.days,
    required this.onDaysChanged,
    required this.creatorCtrl,
    required this.videoCtrl,
    required this.onApply,
  });

  final int? days;
  final ValueChanged<int?> onDaysChanged;
  final TextEditingController creatorCtrl;
  final TextEditingController videoCtrl;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Chip(
                label: '7 days',
                selected: days == 7,
                onTap: () => onDaysChanged(7),
              ),
              _Chip(
                label: '30 days',
                selected: days == 30,
                onTap: () => onDaysChanged(30),
              ),
              _Chip(
                label: '90 days',
                selected: days == 90,
                onTap: () => onDaysChanged(90),
              ),
              _Chip(
                label: 'All time',
                selected: days == null,
                onTap: () => onDaysChanged(null),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Field(
                  controller: creatorCtrl,
                  icon: Icons.person_outline_rounded,
                  hint: 'Creator UID',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Field(
                  controller: videoCtrl,
                  icon: Icons.videocam_outlined,
                  hint: 'Video id or title',
                ),
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                onPressed: onApply,
                style: FilledButton.styleFrom(backgroundColor: _violet),
                icon: const Icon(Icons.search_rounded, size: 18),
                label: const Text('Apply'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? _violet : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? _violet : _line),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : _muted,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.icon,
    required this.hint,
  });

  final TextEditingController controller;
  final IconData icon;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onSubmitted: (_) => (context
              .findAncestorStateOfType<_ReelsAnalyticsScreenState>())
          ?.unawaitedLoad(),
      style: const TextStyle(fontSize: 13, color: _ink),
      decoration: InputDecoration(
        isDense: true,
        hintText: hint,
        hintStyle: const TextStyle(color: _muted, fontSize: 13),
        prefixIcon: Icon(icon, size: 18, color: _muted),
        filled: true,
        fillColor: _surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _line),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sections
// ---------------------------------------------------------------------------

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: _ink,
        ),
      ),
    );
  }
}

class _TotalsGrid extends StatelessWidget {
  const _TotalsGrid({required this.totals});
  final ReelsTotals totals;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.9,
      children: [
        _MetricCard(
          label: 'Reels',
          value: _int(totals.reels),
          sub: '${_int(totals.impressions)} impressions',
        ),
        _MetricCard(
          label: 'Views',
          value: _int(totals.views),
          sub: 'CTR ${_pct(totals.clickThroughRate)}',
          accent: _violet,
        ),
        _MetricCard(
          label: 'Completion rate',
          value: _pct(totals.completionRate),
          sub: '${_int(totals.completions)} full watches',
          accent: totals.completionRate >= 0.4
              ? _good
              : (totals.completionRate >= 0.2 ? _warn : _bad),
        ),
        _MetricCard(
          label: 'Avg watch',
          value: '${totals.avgWatchSeconds.toStringAsFixed(1)}s',
          sub: '${_int(totals.watchSeconds)}s total',
        ),
        _MetricCard(
          label: 'Replays',
          value: _int(totals.replays),
          sub: '${_pct(totals.views > 0 ? totals.replays / totals.views : 0)} / view',
        ),
        _MetricCard(
          label: 'Skip rate',
          value: _pct(totals.skipRate),
          sub: '${_int(totals.skips)} skips',
          accent: totals.skipRate <= 0.3 ? _good : _bad,
        ),
        _MetricCard(
          label: 'Not interested',
          value: _int(totals.notInterested),
          sub: '${_int(totals.profileVisits)} profile visits',
          accent: _bad,
        ),
        _MetricCard(
          label: 'Engagement',
          value: _int(totals.likes + totals.comments + totals.shares + totals.saves),
          sub: '${_int(totals.likes)}L · ${_int(totals.comments)}C · '
              '${_int(totals.shares)}S',
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.sub,
    this.accent = _ink,
  });

  final String label;
  final String value;
  final String sub;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _line),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _RollupPanel extends StatelessWidget {
  const _RollupPanel({required this.rollups});
  final List<FeedRollupDay> rollups;

  @override
  Widget build(BuildContext context) {
    if (rollups.isEmpty) {
      return const _Card(
        child: Text(
          'No feed rollups recorded in range.',
          style: TextStyle(color: _muted, fontSize: 13),
        ),
      );
    }
    final recent = rollups.length > 10
        ? rollups.sublist(rollups.length - 10)
        : rollups;
    return _Card(
      child: Column(
        children: [
          _rollupRow('Day', 'Req', 'Empty%', 'Avg latency', 'Impressions',
              header: true),
          const Divider(height: 16, color: _line),
          for (final r in recent)
            _rollupRow(
              r.dayId,
              _int(r.requests),
              _pct(r.emptyRate),
              '${r.avgLatencyMs.toStringAsFixed(0)}ms',
              _int(r.impressions),
            ),
        ],
      ),
    );
  }

  Widget _rollupRow(
    String day,
    String req,
    String empty,
    String latency,
    String impressions, {
    bool header = false,
  }) {
    final style = TextStyle(
      color: header ? _muted : _ink,
      fontSize: header ? 11 : 13,
      fontWeight: header ? FontWeight.w700 : FontWeight.w500,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 82, child: Text(day, style: style)),
          Expanded(child: Text(req, style: style)),
          Expanded(child: Text(empty, style: style)),
          Expanded(child: Text(latency, style: style)),
          Expanded(child: Text(impressions, style: style)),
        ],
      ),
    );
  }
}

class _ReelsTable extends StatelessWidget {
  const _ReelsTable({required this.rows});
  final List<ReelAnalyticsRow> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return const _Card(
        child: Text(
          'No reels match the current filters.',
          style: TextStyle(color: _muted, fontSize: 13),
        ),
      );
    }
    final df = DateFormat('yyyy-MM-dd');
    return _Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 40,
          dataRowMinHeight: 44,
          dataRowMaxHeight: 56,
          columnSpacing: 22,
          headingTextStyle: const TextStyle(
            color: _muted,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
          dataTextStyle: const TextStyle(color: _ink, fontSize: 13),
          columns: const [
            DataColumn(label: Text('Reel')),
            DataColumn(label: Text('Creator')),
            DataColumn(label: Text('Published')),
            DataColumn(label: Text('Impr.'), numeric: true),
            DataColumn(label: Text('Views'), numeric: true),
            DataColumn(label: Text('CTR'), numeric: true),
            DataColumn(label: Text('Completion'), numeric: true),
            DataColumn(label: Text('Avg watch'), numeric: true),
            DataColumn(label: Text('Replays'), numeric: true),
            DataColumn(label: Text('Skips'), numeric: true),
            DataColumn(label: Text('Not int.'), numeric: true),
          ],
          rows: [
            for (final r in rows)
              DataRow(
                cells: [
                  DataCell(
                    SizedBox(
                      width: 180,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.title.isEmpty ? '(untitled)' : r.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            r.reelId,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: _muted, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ),
                  DataCell(SizedBox(
                    width: 120,
                    child: Text(
                      r.creatorId,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  )),
                  DataCell(Text(df.format(r.createdAt))),
                  DataCell(Text(_int(r.impressions))),
                  DataCell(Text(_int(r.views))),
                  DataCell(Text(_pct(r.clickThroughRate))),
                  DataCell(
                    _RateBar(rate: r.completionRate),
                  ),
                  DataCell(Text('${r.avgWatchSeconds.toStringAsFixed(1)}s')),
                  DataCell(Text(_int(r.replays))),
                  DataCell(Text(_int(r.skips))),
                  DataCell(Text(_int(r.notInterested))),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// A compact rate cell: percentage + a thin progress bar.
class _RateBar extends StatelessWidget {
  const _RateBar({required this.rate});
  final double rate;

  @override
  Widget build(BuildContext context) {
    final color = rate >= 0.4 ? _good : (rate >= 0.2 ? _warn : _bad);
    return SizedBox(
      width: 92,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(_pct(rate), style: TextStyle(color: color, fontSize: 12)),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: rate.clamp(0.0, 1.0),
              minHeight: 4,
              backgroundColor: _line,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}

class _EventsPanel extends StatelessWidget {
  const _EventsPanel({required this.events});
  final List<ReelEventItem> events;

  static const _labels = <String, String>{
    'completion': 'Completed',
    'replay': 'Replayed',
    'skip': 'Skipped',
    'watch_duration': 'Watched',
  };

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) {
      return const _Card(
        child: Text(
          'No reel events recorded in range.',
          style: TextStyle(color: _muted, fontSize: 13),
        ),
      );
    }
    final tf = DateFormat('MM-dd HH:mm');
    return _Card(
      child: Column(
        children: [
          for (final e in events.take(50))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(
                    _iconFor(e.type),
                    size: 16,
                    color: _colorFor(e.type),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 96,
                    child: Text(
                      _labels[e.type] ?? e.type,
                      style: const TextStyle(fontSize: 13, color: _ink),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      e.targetId,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: _muted),
                    ),
                  ),
                  Text(
                    tf.format(e.ts),
                    style: const TextStyle(fontSize: 12, color: _muted),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  IconData _iconFor(String type) => switch (type) {
        'completion' => Icons.check_circle_outline_rounded,
        'replay' => Icons.replay_rounded,
        'skip' => Icons.skip_next_rounded,
        'watch_duration' => Icons.timer_outlined,
        _ => Icons.circle_outlined,
      };

  Color _colorFor(String type) => switch (type) {
        'completion' => _good,
        'skip' => _bad,
        'replay' => _violet,
        _ => _muted,
      };
}

// ---------------------------------------------------------------------------
// Shared bits
// ---------------------------------------------------------------------------

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _line),
      ),
      child: child,
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.color, required this.text});
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: color, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    this.body,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: _muted),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _ink,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (body != null) ...[
              const SizedBox(height: 8),
              Text(
                body!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _muted, fontSize: 13),
              ),
            ],
            if (action != null && onAction != null) ...[
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onAction,
                style: FilledButton.styleFrom(backgroundColor: _violet),
                child: Text(action!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _int(int v) => NumberFormat.decimalPattern().format(v);
String _pct(double v) => '${(v * 100).toStringAsFixed(1)}%';
