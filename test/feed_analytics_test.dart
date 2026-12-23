import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/features/feed/repositories/feed_analytics_repository.dart';

/// Journey test for the analytics aggregation layer (spec §4): given real
/// rollup rows, the dashboard's derived metrics must compute correctly AND a
/// metric with no backing data must be reported as "not tracked" (null), never a
/// fabricated 0.
void main() {
  FeedDailyPoint day({
    required String d,
    int requests = 0,
    int candidates = 0,
    int filtered = 0,
    int emptyCount = 0,
    int sumLatencyMs = 0,
    int impressions = 0,
    int opens = 0,
    int notInterested = 0,
    int hidden = 0,
    int sumPosition = 0,
    int positionCount = 0,
  }) =>
      FeedDailyPoint(
        day: d,
        requests: requests,
        candidates: candidates,
        filtered: filtered,
        emptyCount: emptyCount,
        sumLatencyMs: sumLatencyMs,
        impressions: impressions,
        opens: opens,
        notInterested: notInterested,
        hidden: hidden,
        sumPosition: sumPosition,
        positionCount: positionCount,
      );

  group('FeedAnalyticsSnapshot derived metrics', () {
    test('empty snapshot reports null (not tracked), not zero rates', () {
      const snap = FeedAnalyticsSnapshot(isAdmin: true);
      expect(snap.totalImpressions, 0);
      expect(snap.ctr, isNull);
      expect(snap.avgPosition, isNull);
      expect(snap.negativeFeedbackRate, isNull);
      expect(snap.emptyFeedRate, isNull);
      expect(snap.avgLatencyMs, isNull);
      expect(snap.candidateFilterRate, isNull);
    });

    test('aggregates daily rollups and computes rates correctly', () {
      final snap = FeedAnalyticsSnapshot(
        isAdmin: true,
        daily: [
          day(
            d: '2026-12-22',
            requests: 10,
            candidates: 200,
            filtered: 40,
            emptyCount: 1,
            sumLatencyMs: 1200,
            impressions: 500,
            opens: 50,
            notInterested: 10,
            hidden: 5,
            sumPosition: 2500,
            positionCount: 500,
          ),
          day(
            d: '2026-12-23',
            requests: 5,
            candidates: 100,
            filtered: 10,
            emptyCount: 0,
            sumLatencyMs: 600,
            impressions: 300,
            opens: 30,
            notInterested: 0,
            hidden: 0,
            sumPosition: 900,
            positionCount: 300,
          ),
        ],
      );

      expect(snap.totalRequests, 15);
      expect(snap.totalImpressions, 800);
      expect(snap.totalOpens, 80);
      // CTR = opens / impressions = 80 / 800 = 0.10
      expect(snap.ctr, closeTo(0.10, 1e-9));
      // negative = (10+5+0+0) / 800 = 0.01875
      expect(snap.negativeFeedbackRate, closeTo(0.01875, 1e-9));
      // empty = 1 / 15
      expect(snap.emptyFeedRate, closeTo(1 / 15, 1e-9));
      // avg latency = 1800 / 15 = 120
      expect(snap.avgLatencyMs, closeTo(120, 1e-9));
      // avg position = (2500+900) / (500+300) = 3400/800 = 4.25
      expect(snap.avgPosition, closeTo(4.25, 1e-9));
      // filter rate = (40+10) / (200+100) = 50/300
      expect(snap.candidateFilterRate, closeTo(50 / 300, 1e-9));
    });

    test('real zero impressions day is distinct from an absent day', () {
      // A day that exists with impressions:0 still contributes a row (real 0),
      // while requests>0 keeps emptyFeedRate defined (not null).
      final snap = FeedAnalyticsSnapshot(
        isAdmin: true,
        daily: [day(d: '2026-12-23', requests: 3, emptyCount: 3)],
      );
      expect(snap.totalImpressions, 0);
      expect(snap.ctr, isNull); // no impressions -> CTR not computable
      expect(snap.emptyFeedRate, closeTo(1.0, 1e-9)); // 3/3 empty
    });
  });

  group('TopContent', () {
    test('ctr null when no impressions', () {
      const c = TopContent(
        postId: 'p',
        impressions: 0,
        opens: 0,
        notInterested: 0,
        hidden: 0,
      );
      expect(c.ctr, isNull);
    });

    test('ctr computed from opens / impressions', () {
      const c = TopContent(
        postId: 'p',
        impressions: 40,
        opens: 6,
        notInterested: 0,
        hidden: 0,
      );
      expect(c.ctr, closeTo(0.15, 1e-9));
    });
  });
}
