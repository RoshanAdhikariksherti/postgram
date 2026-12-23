import 'package:cloud_firestore/cloud_firestore.dart';

/// ============================================================================
/// REELS ANALYTICS REPOSITORY  (spec §10 — admin dashboard reads)
/// ============================================================================
///
/// Pure Firestore read layer for the Reels admin analytics dashboard. It joins
/// three real sources that the Phase-A…D work now writes:
///   * `reels`            — content + aggregate counters (views/likes/…/watchSeconds)
///   * `reel_analytics`   — durable per-reel behavioural counters folded by
///                          [EventTracker] (impressions/views/completions/
///                          replays/skips/notInterested/profileVisits/watchSeconds)
///   * `feed_rollups`     — daily feed-system rollups (requests/empty/latency/…)
///   * `events`           — the append-only behavioural log (recent reel events)
///
/// All four are admin-readable (`isModerationAdmin()`), so every method here
/// assumes the caller already gated on the `admin` token claim (the screen does).
///
/// Filter strategy (no new indexes required):
///   * creator + date run **server-side** on `reels` using the existing
///     `reels(creatorId ASC, createdAt DESC)` index;
///   * a specific video id is fetched directly; a free-text video query is
///     applied client-side over the fetched page;
///   * daily rollups are read by their `YYYY-MM-DD` doc ids via `getAll`
///     (no index needed);
///   * recent reel events use the existing `events(type ASC, ts DESC)` index.
///
/// It throws on a permission/other Firestore error (never silently returns an
/// empty set) so the screen can surface a real failure, mirroring the proven
/// `ModerationCenterScreen` pattern.
class ReelAnalyticsRow {
  const ReelAnalyticsRow({
    required this.reelId,
    required this.creatorId,
    required this.title,
    required this.createdAt,
    required this.durationSeconds,
    required this.views,
    required this.likes,
    required this.comments,
    required this.shares,
    required this.saves,
    required this.impressions,
    required this.completions,
    required this.replays,
    required this.skips,
    required this.notInterested,
    required this.profileVisits,
    required this.analyticsWatchSeconds,
  });

  final String reelId;
  final String creatorId;
  final String title;
  final DateTime createdAt;
  final int durationSeconds;

  // Counters from the reel document itself.
  final int views;
  final int likes;
  final int comments;
  final int shares;
  final int saves;

  // Durable counters from `reel_analytics/{reelId}`.
  final int impressions;
  final int completions;
  final int replays;
  final int skips;
  final int notInterested;
  final int profileVisits;
  final int analyticsWatchSeconds;

  /// Views ÷ impressions — how often an impression turned into a view.
  double get clickThroughRate => impressions > 0 ? views / impressions : 0;

  /// Completions ÷ views — the share of viewers who watched to the end.
  double get completionRate => views > 0 ? completions / views : 0;

  /// Skips ÷ views — the negative-signal rate.
  double get skipRate => views > 0 ? skips / views : 0;

  /// Likes + comments + shares + saves per view.
  double get engagementRate =>
      views > 0 ? (likes + comments + shares + saves) / views : 0;

  /// Average seconds watched per view (prefers the analytics aggregate, falls
  /// back to the reel doc's own watchSeconds counter).
  double get avgWatchSeconds {
    final total = analyticsWatchSeconds > 0
        ? analyticsWatchSeconds
        : 0;
    final denom = views > 0 ? views : 0;
    if (denom == 0) return 0;
    return total / denom;
  }

  /// 0..1 normalised watch depth against the clip length.
  double get watchDepth {
    if (views <= 0 || durationSeconds <= 0) return 0;
    final avg = avgWatchSeconds;
    if (avg <= 0) return 0;
    return (avg / durationSeconds).clamp(0.0, 1.0);
  }
}

class FeedRollupDay {
  const FeedRollupDay({
    required this.dayId,
    required this.requests,
    required this.candidates,
    required this.filtered,
    required this.emptyCount,
    required this.sumLatencyMs,
    required this.impressions,
    required this.opens,
    required this.notInterested,
    required this.hidden,
    required this.sumPosition,
    required this.positionCount,
  });

  final String dayId;
  final int requests;
  final int candidates;
  final int filtered;
  final int emptyCount;
  final int sumLatencyMs;
  final int impressions;
  final int opens;
  final int notInterested;
  final int hidden;
  final int sumPosition;
  final int positionCount;

  double get emptyRate => requests > 0 ? emptyCount / requests : 0;
  double get avgLatencyMs => requests > 0 ? sumLatencyMs / requests : 0;
  double get avgCandidatePosition =>
      positionCount > 0 ? sumPosition / positionCount : 0;
}

class ReelEventItem {
  const ReelEventItem({
    required this.type,
    required this.targetId,
    required this.actor,
    required this.ts,
  });

  final String type;
  final String targetId;
  final String actor;
  final DateTime ts;
}

class ReelsTotals {
  const ReelsTotals({
    required this.reels,
    required this.impressions,
    required this.views,
    required this.completions,
    required this.replays,
    required this.skips,
    required this.notInterested,
    required this.profileVisits,
    required this.watchSeconds,
    required this.likes,
    required this.comments,
    required this.shares,
    required this.saves,
  });

  final int reels;
  final int impressions;
  final int views;
  final int completions;
  final int replays;
  final int skips;
  final int notInterested;
  final int profileVisits;
  final int watchSeconds;
  final int likes;
  final int comments;
  final int shares;
  final int saves;

  double get completionRate => views > 0 ? completions / views : 0;
  double get clickThroughRate => impressions > 0 ? views / impressions : 0;
  double get skipRate => views > 0 ? skips / views : 0;
  double get avgWatchSeconds => views > 0 ? watchSeconds / views : 0;
}

class ReelsAnalyticsSnapshot {
  const ReelsAnalyticsSnapshot({
    required this.rows,
    required this.rollups,
    required this.recentEvents,
    required this.totals,
    required this.truncated,
  });

  final List<ReelAnalyticsRow> rows;
  final List<FeedRollupDay> rollups;
  final List<ReelEventItem> recentEvents;
  final ReelsTotals totals;

  /// True when the reels page hit [ReelsAnalyticsRepository.pageLimit] and more
  /// may exist beyond the loaded window (so the UI can warn "partial data").
  final bool truncated;
}

/// Immutable filter selection the screen passes into [load].
class ReelsAnalyticsFilter {
  const ReelsAnalyticsFilter({
    this.from,
    this.to,
    this.creatorId,
    this.videoId,
    this.videoQuery,
  });

  final DateTime? from;
  final DateTime? to;
  final String? creatorId;
  final String? videoId;
  final String? videoQuery;

  bool get hasCreator => creatorId != null && creatorId!.trim().isNotEmpty;
  bool get hasVideoId => videoId != null && videoId!.trim().isNotEmpty;
  bool get hasVideoQuery =>
      videoQuery != null && videoQuery!.trim().isNotEmpty;
}

class ReelsAnalyticsRepository {
  ReelsAnalyticsRepository(this._firestore);

  final FirebaseFirestore _firestore;

  /// Max reel rows fetched per load. Filters run server-side where an index
  /// exists, so this bounds the *result* window, not the whole collection.
  static const int pageLimit = 200;

  /// Number of trailing daily rollup docs to read when no explicit range is set.
  static const int defaultRollupDays = 14;

  /// Reel-only event types (never used by posts), safe to query without a
  /// `contentType` filter. `impression`/`view` are shared with posts and are
  /// intentionally excluded from the recent-events stream.
  static const List<String> _reelEventTypes = <String>[
    'completion',
    'replay',
    'skip',
    'watch_duration',
  ];

  static String _dayId(DateTime d) {
    final u = d.toUtc();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${u.year}-${two(u.month)}-${two(u.day)}';
  }

  Future<ReelsAnalyticsSnapshot> load(ReelsAnalyticsFilter filter) async {
    final rows = await _loadRows(filter);
    final rollups = await _loadRollups(filter);
    final events = await _loadRecentEvents(filter);

    var tReels = 0,
        tImp = 0,
        tViews = 0,
        tComp = 0,
        tReplay = 0,
        tSkip = 0,
        tNi = 0,
        tPv = 0,
        tWatch = 0,
        tLikes = 0,
        tComments = 0,
        tShares = 0,
        tSaves = 0;
    for (final r in rows) {
      tReels++;
      tImp += r.impressions;
      tViews += r.views;
      tComp += r.completions;
      tReplay += r.replays;
      tSkip += r.skips;
      tNi += r.notInterested;
      tPv += r.profileVisits;
      tWatch += r.analyticsWatchSeconds;
      tLikes += r.likes;
      tComments += r.comments;
      tShares += r.shares;
      tSaves += r.saves;
    }

    return ReelsAnalyticsSnapshot(
      rows: rows,
      rollups: rollups,
      recentEvents: events,
      truncated: rows.length >= pageLimit,
      totals: ReelsTotals(
        reels: tReels,
        impressions: tImp,
        views: tViews,
        completions: tComp,
        replays: tReplay,
        skips: tSkip,
        notInterested: tNi,
        profileVisits: tPv,
        watchSeconds: tWatch,
        likes: tLikes,
        comments: tComments,
        shares: tShares,
        saves: tSaves,
      ),
    );
  }

  Future<List<ReelAnalyticsRow>> _loadRows(ReelsAnalyticsFilter filter) async {
    final reels = _firestore.collection('reels');

    // A direct video-id lookup short-circuits the list query.
    if (filter.hasVideoId) {
      final doc = await reels.doc(filter.videoId!.trim()).get();
      if (!doc.exists) return const [];
      return _mergeAnalytics([doc]);
    }

    Query<Map<String, dynamic>> query = reels;
    if (filter.hasCreator) {
      query = query.where('creatorId', isEqualTo: filter.creatorId!.trim());
    }
    final from = filter.from;
    final to = filter.to;
    if (from != null) {
      query = query.where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(from));
    }
    if (to != null) {
      // Exclusive upper bound = start of the day after [to].
      final endExclusive = DateTime(to.year, to.month, to.day + 1);
      query = query.where('createdAt', isLessThan: Timestamp.fromDate(endExclusive));
    }
    query = query.orderBy('createdAt', descending: true).limit(pageLimit);

    final snapshot = await query.get();
    var docs = snapshot.docs;

    // Free-text video query (title/caption) applied over the fetched page.
    if (filter.hasVideoQuery) {
      final needle = filter.videoQuery!.trim().toLowerCase();
      docs = docs.where((d) {
        final title = (d.data()['title'] as String? ?? '').toLowerCase();
        final caption = (d.data()['caption'] as String? ?? '').toLowerCase();
        return title.contains(needle) || caption.contains(needle);
      }).toList();
    }

    return _mergeAnalytics(docs);
  }

  /// Batch-fetch `reel_analytics/{reelId}` for the given reel docs and join.
  Future<List<ReelAnalyticsRow>> _mergeAnalytics(
    List<DocumentSnapshot<Map<String, dynamic>>> docs,
  ) async {
    if (docs.isEmpty) return const [];
    final analyticsCol = _firestore.collection('reel_analytics');
    final aggDocs = await Future.wait(
      docs.map((d) => analyticsCol.doc(d.id).get()).toList(),
    );
    final aggById = <String, Map<String, dynamic>>{};
    for (final a in aggDocs) {
      final data = a.data();
      if (data != null && data.isNotEmpty) aggById[a.id] = data;
    }

    final rows = <ReelAnalyticsRow>[];
    for (final d in docs) {
      final data = d.data() ?? const <String, dynamic>{};
      final agg = aggById[d.id] ?? const <String, dynamic>{};
      rows.add(
        ReelAnalyticsRow(
          reelId: d.id,
          creatorId: data['creatorId'] as String? ?? '',
          title: (data['title'] as String? ??
                  (data['caption'] as String? ?? '')).trim(),
          createdAt: _toDate(data['createdAt']),
          durationSeconds: _asInt(data['duration']),
          views: _asInt(data['views']),
          likes: _asInt(data['likes']),
          comments: _asInt(data['comments']),
          shares: _asInt(data['shares']),
          saves: _asInt(data['saves']),
          impressions: _asInt(agg['impressions']),
          completions: _asInt(agg['completions']),
          replays: _asInt(agg['replays']),
          skips: _asInt(agg['skips']),
          notInterested: _asInt(agg['notInterested']),
          profileVisits: _asInt(agg['profileVisits']),
          analyticsWatchSeconds: _asInt(agg['watchSeconds']),
        ),
      );
    }
    return rows;
  }

  Future<List<FeedRollupDay>> _loadRollups(ReelsAnalyticsFilter filter) async {
    final now = DateTime.now().toUtc();
    final from = filter.from ?? now.subtract(const Duration(days: defaultRollupDays - 1));
    final to = filter.to ?? now;

    // Enumerate the inclusive day range (bounded to avoid runaway getAll).
    final startDay = DateTime(from.year, from.month, from.day);
    final endDay = DateTime(to.year, to.month, to.day);
    final ids = <String>[];
    var cursor = startDay;
    const maxDays = 120;
    while (!cursor.isAfter(endDay) && ids.length < maxDays) {
      ids.add(_dayId(cursor));
      cursor = cursor.add(const Duration(days: 1));
    }
    if (ids.isEmpty) return const [];

    final col = _firestore.collection('feed_rollups');
    final rollupDocs = await Future.wait(
      ids.map((id) => col.doc(id).get()).toList(),
    );

    final days = <FeedRollupDay>[];
    for (final doc in rollupDocs) {
      final data = doc.data();
      if (data == null || data.isEmpty) continue;
      days.add(
        FeedRollupDay(
          dayId: doc.id,
          requests: _asInt(data['requests']),
          candidates: _asInt(data['candidates']),
          filtered: _asInt(data['filtered']),
          emptyCount: _asInt(data['emptyCount']),
          sumLatencyMs: _asInt(data['sumLatencyMs']),
          impressions: _asInt(data['impressions']),
          opens: _asInt(data['opens']),
          notInterested: _asInt(data['notInterested']),
          hidden: _asInt(data['hidden']),
          sumPosition: _asInt(data['sumPosition']),
          positionCount: _asInt(data['positionCount']),
        ),
      );
    }
    days.sort((a, b) => a.dayId.compareTo(b.dayId));
    return days;
  }

  Future<List<ReelEventItem>> _loadRecentEvents(
    ReelsAnalyticsFilter filter,
  ) async {
    Query<Map<String, dynamic>> query = _firestore.collection('events');
    if (filter.from != null) {
      query = query.where(
        'ts',
        isGreaterThanOrEqualTo: Timestamp.fromDate(filter.from!),
      );
    }
    query = query
        .where('type', whereIn: _reelEventTypes)
        .orderBy('ts', descending: true)
        .limit(100);

    final snap = await query.get();
    final items = <ReelEventItem>[];
    for (final d in snap.docs) {
      final data = d.data();
      if (data['contentType'] != 'reel') continue;
      items.add(
        ReelEventItem(
          type: data['type'] as String? ?? '',
          targetId: data['targetId'] as String? ?? '',
          actor: data['actor'] as String? ?? '',
          ts: _toDate(data['ts']),
        ),
      );
    }
    return items;
  }

  static int _asInt(Object? v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return 0;
  }

  static DateTime _toDate(Object? v) {
    if (v is Timestamp) return v.toDate();
    if (v is DateTime) return v;
    return DateTime.fromMillisecondsSinceEpoch(0);
  }
}
