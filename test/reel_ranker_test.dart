import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/features/reels/models/reel_model.dart';
import 'package:postgram/features/reels/repositories/reel_ranker.dart';

ReelModel _reel({
  required String id,
  required String creatorId,
  required DateTime createdAt,
  int duration = 15,
  int views = 100,
  int watchSeconds = 0,
  int likes = 0,
  int comments = 0,
  int shares = 0,
  int saves = 0,
  List<String> hashtags = const [],
}) {
  return ReelModel(
    id: id,
    creatorId: creatorId,
    videoUrl: 'https://example.com/$id.mp4',
    duration: duration,
    views: views,
    watchSeconds: watchSeconds,
    likes: likes,
    comments: comments,
    shares: shares,
    saves: saves,
    hashtags: hashtags,
    createdAt: createdAt,
    updatedAt: createdAt,
  );
}

void main() {
  final now = DateTime(2026, 12, 23, 12);
  // Deterministic ordering: no jitter, no diversity for score-level tests.
  const pure = ReelRankingConfig(
    explorationJitter: 0.0,
    emptyAffinityJitter: 0.0,
    maxConsecutiveSameCreator: 0,
  );
  final rng = math.Random(7);

  group('ReelRankingConfig', () {
    test('primary weights sum to 1.0', () {
      expect(ReelRankingConfig.defaults.weightSum, closeTo(1.0, 1e-9));
    });
  });

  group('ReelRanker.score', () {
    test('higher completion rate outranks lower (same everything else)', () {
      final high = _reel(
        id: 'high',
        creatorId: 'c1',
        createdAt: now.subtract(const Duration(hours: 2)),
        views: 200,
        watchSeconds: 200 * 14, // ~93% of a 15s reel
      );
      final low = _reel(
        id: 'low',
        creatorId: 'c2',
        createdAt: now.subtract(const Duration(hours: 2)),
        views: 200,
        watchSeconds: 200 * 3, // 20% watched
      );
      const ctx = ReelRankContext();
      expect(
        ReelRanker.score(high, ctx, now, rng, config: pure),
        greaterThan(ReelRanker.score(low, ctx, now, rng, config: pure)),
      );
    });

    test('followed creator gets a relationship boost', () {
      final reel = _reel(
        id: 'r',
        creatorId: 'fav',
        createdAt: now.subtract(const Duration(hours: 1)),
        views: 200,
        watchSeconds: 200 * 10,
      );
      final base = ReelRanker.score(reel, const ReelRankContext(), now, rng,
          config: pure);
      final boosted = ReelRanker.score(
        reel,
        const ReelRankContext(followedCreators: {'fav'}),
        now,
        rng,
        config: pure,
      );
      expect(boosted, greaterThan(base));
    });

    test('new-creator discovery floor lifts an unfollowed low-view reel', () {
      final reel = _reel(
        id: 'r',
        creatorId: 'new',
        createdAt: now.subtract(const Duration(hours: 1)),
        views: 5,
        watchSeconds: 5 * 10,
      );
      // No follow/engaged relationship + views below the floor → boost applied.
      const ctx = ReelRankContext(engagedCreators: {'someone-else'});
      final score =
          ReelRanker.score(reel, ctx, now, rng, config: pure);
      // Compare against a config with discovery disabled.
      const noDiscovery = ReelRankingConfig(
        explorationJitter: 0.0,
        emptyAffinityJitter: 0.0,
        maxConsecutiveSameCreator: 0,
        newCreatorBoost: 1.0,
      );
      final plain =
          ReelRanker.score(reel, ctx, now, rng, config: noDiscovery);
      expect(score, greaterThan(plain));
    });

    test('not-interested reel is excluded (score -1)', () {
      final reel = _reel(
        id: 'nope',
        creatorId: 'c',
        createdAt: now,
      );
      const ctx = ReelRankContext(notInterestedReelIds: {'nope'});
      expect(ReelRanker.score(reel, ctx, now, rng, config: pure), -1.0);
      expect(ReelRanker.isExcluded(reel, ctx), isTrue);
    });

    test('not-interested by hashtag excludes the reel', () {
      final reel = _reel(
        id: 'r',
        creatorId: 'c',
        createdAt: now,
        hashtags: const ['#politics'],
      );
      const ctx = ReelRankContext(notInterestedHashtags: {'politics'});
      expect(ReelRanker.isExcluded(reel, ctx), isTrue);
    });

    test('skipped reel is penalised', () {
      final reel = _reel(
        id: 'r',
        creatorId: 'c',
        createdAt: now.subtract(const Duration(hours: 1)),
        views: 200,
        watchSeconds: 200 * 10,
      );
      final base =
          ReelRanker.score(reel, const ReelRankContext(), now, rng, config: pure);
      final skipped = ReelRanker.score(
        reel,
        const ReelRankContext(skippedReelIds: {'r'}),
        now,
        rng,
        config: pure,
      );
      expect(skipped, lessThan(base));
    });

    test('seen reel is demoted but not removed', () {
      final reel = _reel(
        id: 'r',
        creatorId: 'c',
        createdAt: now.subtract(const Duration(hours: 1)),
        views: 200,
        watchSeconds: 200 * 10,
      );
      final base =
          ReelRanker.score(reel, const ReelRankContext(), now, rng, config: pure);
      final seen = ReelRanker.score(
        reel,
        const ReelRankContext(seenReelIds: {'r'}),
        now,
        rng,
        config: pure,
      );
      expect(seen, lessThan(base));
      expect(seen, greaterThan(0));
    });

    test('intentional replays raise the score', () {
      final reel = _reel(
        id: 'r',
        creatorId: 'c',
        createdAt: now.subtract(const Duration(hours: 1)),
        views: 200,
        watchSeconds: 200 * 10,
      );
      final base =
          ReelRanker.score(reel, const ReelRankContext(), now, rng, config: pure);
      final replayed = ReelRanker.score(
        reel,
        const ReelRankContext(replaysByReel: {'r': 3}),
        now,
        rng,
        config: pure,
      );
      expect(replayed, greaterThan(base));
    });

    test('interest hashtag match raises the score', () {
      final reel = _reel(
        id: 'r',
        creatorId: 'c',
        createdAt: now.subtract(const Duration(hours: 1)),
        views: 200,
        watchSeconds: 200 * 10,
        hashtags: const ['#cooking'],
      );
      final base =
          ReelRanker.score(reel, const ReelRankContext(), now, rng, config: pure);
      final matched = ReelRanker.score(
        reel,
        const ReelRankContext(interestHashtags: {'cooking'}),
        now,
        rng,
        config: pure,
      );
      expect(matched, greaterThan(base));
    });

    test('a fresh zero-data reel is still eligible (> 0, controlled exposure)',
        () {
      final reel = _reel(
        id: 'brand-new',
        creatorId: 'c',
        createdAt: now,
        views: 0,
        watchSeconds: 0,
      );
      final score =
          ReelRanker.score(reel, const ReelRankContext(), now, rng, config: pure);
      expect(score, greaterThan(0));
    });
  });

  group('ReelRanker.rank', () {
    test('drops excluded reels and sorts descending', () {
      final good = _reel(
        id: 'good',
        creatorId: 'c1',
        createdAt: now.subtract(const Duration(hours: 1)),
        views: 200,
        watchSeconds: 200 * 14,
      );
      final meh = _reel(
        id: 'meh',
        creatorId: 'c2',
        createdAt: now.subtract(const Duration(hours: 1)),
        views: 200,
        watchSeconds: 200 * 2,
      );
      final blocked = _reel(
        id: 'blocked',
        creatorId: 'c3',
        createdAt: now,
      );
      const ctx = ReelRankContext(notInterestedReelIds: {'blocked'});
      final ranked = ReelRanker.rank(
        [meh, blocked, good],
        ctx,
        now,
        rng,
        config: pure,
      );
      expect(ranked.map((r) => r.id), orderedEquals(['good', 'meh']));
    });

    test('diversity prevents more than N consecutive same-creator reels', () {
      final sameCreator = [
        for (var i = 0; i < 5; i++)
          _reel(
            id: 'a$i',
            creatorId: 'spammer',
            createdAt: now.subtract(Duration(minutes: i)),
            views: 500,
            watchSeconds: 500 * 15,
          ),
      ];
      final other = [
        for (var i = 0; i < 3; i++)
          _reel(
            id: 'b$i',
            creatorId: 'other$i',
            createdAt: now.subtract(Duration(minutes: 10 + i)),
            views: 400,
            watchSeconds: 400 * 14,
          ),
      ];
      const cfg = ReelRankingConfig(
        explorationJitter: 0.0,
        emptyAffinityJitter: 0.0,
        maxConsecutiveSameCreator: 2,
      );
      final ranked =
          ReelRanker.rank([...sameCreator, ...other], const ReelRankContext(),
              now, rng, config: cfg);

      var run = 0;
      String? prev;
      var maxRun = 0;
      for (final r in ranked) {
        if (r.creatorId == prev) {
          run++;
        } else {
          run = 1;
          prev = r.creatorId;
        }
        if (run > maxRun) maxRun = run;
      }
      expect(maxRun, lessThanOrEqualTo(2));
    });
  });

  group('ReelRanker.trendScore', () {
    test('recent high-velocity reel outranks an old viral one', () {
      final rising = _reel(
        id: 'rising',
        creatorId: 'c1',
        createdAt: now.subtract(const Duration(hours: 3)),
        views: 2000,
        watchSeconds: 2000 * 14,
        likes: 800,
        comments: 200,
        shares: 120,
        saves: 150,
      );
      final stale = _reel(
        id: 'stale',
        creatorId: 'c2',
        createdAt: now.subtract(const Duration(days: 20)),
        views: 100000,
        watchSeconds: 100000 * 5,
        likes: 5000,
        comments: 200,
        shares: 100,
        saves: 200,
      );
      expect(
        ReelRanker.trendScore(rising, now),
        greaterThan(ReelRanker.trendScore(stale, now)),
      );
    });

    test('rankTrending surfaces the fastest-growing first', () {
      final slow = _reel(
        id: 'slow',
        creatorId: 'c1',
        createdAt: now.subtract(const Duration(hours: 6)),
        views: 1000,
        watchSeconds: 1000 * 4,
        likes: 20,
      );
      final hot = _reel(
        id: 'hot',
        creatorId: 'c2',
        createdAt: now.subtract(const Duration(hours: 2)),
        views: 1500,
        watchSeconds: 1500 * 15,
        likes: 600,
        shares: 90,
        saves: 80,
      );
      final ranked = ReelRanker.rankTrending([slow, hot], now);
      expect(ranked.first.id, 'hot');
    });
  });
}
