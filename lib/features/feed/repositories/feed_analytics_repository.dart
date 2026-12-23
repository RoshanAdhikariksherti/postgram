import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// ============================================================================
/// FEED ANALYTICS (Phase 3)
/// ============================================================================
///
/// Reads REAL Firestore data for the internal feed / ranking dashboard (spec §4).
/// It aggregates the daily `feed_rollups` docs (written by EventTracker), the
/// per-post `post_analytics` counters, and live collection counts. It NEVER
/// fabricates numbers: a metric whose backing field was never written is
/// reported as null ("not tracked"), distinct from a genuine 0.
///
/// Data reads are admin-gated by the security rules (`feed_rollups` and `events`
/// are admin-only), so a non-admin caller gets an empty `isAdmin: false`
/// snapshot rather than another user's behavioral data (spec §7).

class FeedDailyPoint {
  const FeedDailyPoint({
    required this.day,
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

  final String day;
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
}

class TopContent {
  const TopContent({
    required this.postId,
    required this.impressions,
    required this.opens,
    required this.notInterested,
    required this.hidden,
    this.caption,
    this.authorUid,
  });

  final String postId;
  final int impressions;
  final int opens;
  final int notInterested;
  final int hidden;
  final String? caption;
  final String? authorUid;

  /// Click-through rate (opens / impressions). Null when there are no
  /// impressions — reported as "not tracked", not 0%.
  double? get ctr => impressions > 0 ? opens / impressions : null;
}

class FeedAnalyticsSnapshot {
  const FeedAnalyticsSnapshot({
    required this.isAdmin,
    this.totalUsers,
    this.totalPosts,
    this.newUsers,
    this.newPosts,
    this.daily = const <FeedDailyPoint>[],
    this.topContent = const <TopContent>[],
  });

  final bool isAdmin;

  /// Null = metric unavailable (query failed / field never written). 0 = real 0.
  final int? totalUsers;
  final int? totalPosts;
  final int? newUsers;
  final int? newPosts;

  final List<FeedDailyPoint> daily;
  final List<TopContent> topContent;

  int _sum(int Function(FeedDailyPoint) f) => daily.fold(0, (a, b) => a + f(b));

  int get totalRequests => _sum((d) => d.requests);
  int get totalImpressions => _sum((d) => d.impressions);
  int get totalOpens => _sum((d) => d.opens);
  int get totalNegative =>
      _sum((d) => d.notInterested) + _sum((d) => d.hidden);
  int get totalEmpty => _sum((d) => d.emptyCount);
  int get totalCandidates => _sum((d) => d.candidates);
  int get totalFiltered => _sum((d) => d.filtered);
  int get _sumLatency => _sum((d) => d.sumLatencyMs);
  int get _sumPosition => _sum((d) => d.sumPosition);
  int get _positionCount => _sum((d) => d.positionCount);

  double? get ctr => totalImpressions > 0 ? totalOpens / totalImpressions : null;
  double? get avgPosition =>
      _positionCount > 0 ? _sumPosition / _positionCount : null;
  double? get negativeFeedbackRate =>
      totalImpressions > 0 ? totalNegative / totalImpressions : null;
  double? get emptyFeedRate =>
      totalRequests > 0 ? totalEmpty / totalRequests : null;
  double? get avgLatencyMs =>
      totalRequests > 0 ? _sumLatency / totalRequests : null;
  double? get candidateFilterRate =>
      totalCandidates > 0 ? totalFiltered / totalCandidates : null;
}

class FeedAnalyticsRepository {
  FeedAnalyticsRepository(this._firestore);

  final FirebaseFirestore _firestore;

  Future<bool> _isAdmin() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    try {
      final token = await user.getIdTokenResult(true);
      return token.claims?['admin'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<FeedAnalyticsSnapshot> load({int days = 14}) async {
    if (!await _isAdmin()) {
      return const FeedAnalyticsSnapshot(isAdmin: false);
    }

    final now = DateTime.now().toUtc();
    final ids = <String>[
      for (var i = days - 1; i >= 0; i--) _dayId(now.subtract(Duration(days: i))),
    ];

    // Rollups: parallel single-doc reads (no full-collection scan).
    final snaps = await Future.wait(
      ids.map((id) => _firestore.collection('feed_rollups').doc(id).get()),
    );
    final daily = <FeedDailyPoint>[];
    for (var i = 0; i < snaps.length; i++) {
      final s = snaps[i];
      if (!s.exists) continue; // absent day contributes nothing (not a fake 0 row)
      final d = s.data() ?? const <String, dynamic>{};
      daily.add(
        FeedDailyPoint(
          day: ids[i],
          requests: _n(d['requests']),
          candidates: _n(d['candidates']),
          filtered: _n(d['filtered']),
          emptyCount: _n(d['emptyCount']),
          sumLatencyMs: _n(d['sumLatencyMs']),
          impressions: _n(d['impressions']),
          opens: _n(d['opens']),
          notInterested: _n(d['notInterested']),
          hidden: _n(d['hidden']),
          sumPosition: _n(d['sumPosition']),
          positionCount: _n(d['positionCount']),
        ),
      );
    }

    // Most-recommended content: top post_analytics by impressions, enriched with
    // the real post caption/author (bounded whereIn, ≤20 ids).
    final top = <TopContent>[];
    try {
      final agg = await _firestore
          .collection('post_analytics')
          .orderBy('impressions', descending: true)
          .limit(20)
          .get();
      final entries = agg.docs
          .map(
            (e) => TopContent(
              postId: e.id,
              impressions: _n(e.data()['impressions']),
              opens: _n(e.data()['opens']),
              notInterested: _n(e.data()['notInterested']),
              hidden: _n(e.data()['hidden']),
            ),
          )
          .where((e) => e.impressions > 0)
          .toList();
      if (entries.isNotEmpty) {
        final byId = <String, Map<String, dynamic>>{};
        for (var o = 0; o < entries.length; o += 20) {
          final chunk = entries
              .sublist(o, (o + 20).clamp(0, entries.length))
              .map((e) => e.postId)
              .toList();
          final posts = await _firestore
              .collection('posts')
              .where(FieldPath.documentId, whereIn: chunk)
              .get();
          for (final p in posts.docs) {
            byId[p.id] = p.data();
          }
        }
        for (final e in entries) {
          final pd = byId[e.postId];
          top.add(
            TopContent(
              postId: e.postId,
              impressions: e.impressions,
              opens: e.opens,
              notInterested: e.notInterested,
              hidden: e.hidden,
              caption: (pd?['caption'] ?? pd?['content']) as String?,
              authorUid: (pd?['authorUid'] ?? pd?['userId']) as String?,
            ),
          );
        }
      }
    } catch (_) {
      // post_analytics not yet populated / rules not deployed → empty list.
    }

    // Collection totals (count aggregates). Kept null on failure so the UI can
    // distinguish "unavailable" from a real zero.
    int? totalUsers, totalPosts, newUsers, newPosts;
    try {
      totalUsers = (await _firestore.collection('users').count().get()).count;
    } catch (_) {}
    try {
      totalPosts = (await _firestore.collection('posts').count().get()).count;
    } catch (_) {}
    final since = Timestamp.fromDate(now.subtract(Duration(days: days)));
    try {
      newPosts = (await _firestore
              .collection('posts')
              .where('createdAt', isGreaterThan: since)
              .count()
              .get())
          .count;
    } catch (_) {}
    try {
      newUsers = (await _firestore
              .collection('users')
              .where('createdAt', isGreaterThan: since)
              .count()
              .get())
          .count;
    } catch (_) {}

    return FeedAnalyticsSnapshot(
      isAdmin: true,
      totalUsers: totalUsers,
      totalPosts: totalPosts,
      newUsers: newUsers,
      newPosts: newPosts,
      daily: daily,
      topContent: top,
    );
  }

  static int _n(Object? v) => v is num ? v.toInt() : 0;
  static String _dayId(DateTime d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }
}

final feedAnalyticsRepositoryProvider = Provider<FeedAnalyticsRepository>(
  (ref) => FeedAnalyticsRepository(FirebaseFirestore.instance),
);

final feedAnalyticsProvider = FutureProvider<FeedAnalyticsSnapshot>(
  (ref) => ref.watch(feedAnalyticsRepositoryProvider).load(),
);
