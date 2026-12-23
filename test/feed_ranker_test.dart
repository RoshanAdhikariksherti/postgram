import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/features/feed/models/feed_post_model.dart';
import 'package:postgram/features/feed/repositories/feed_ranker.dart';

FeedPost _post({
  required String id,
  required String userId,
  required DateTime createdAt,
  int likes = 0,
  int comments = 0,
  int shares = 0,
  int saves = 0,
  List<String>? hashtags,
  bool isVerified = false,
}) {
  return FeedPost(
    id: id,
    userId: userId,
    username: userId,
    caption: 'c',
    createdAt: createdAt,
    updatedAt: createdAt,
    likeCount: likes,
    commentCount: comments,
    shareCount: shares,
    saveCount: saves,
    hashtags: hashtags,
    isVerified: isVerified,
  );
}

void main() {
  final now = DateTime(2026, 12, 23, 12);
  // Zero jitter so ordering is deterministic for assertions.
  const noJitter = FeedRankingConfig(jitter: 0.0);
  final rng = math.Random(42);

  group('FeedRanker.score', () {
    test('higher engagement scores higher when age is equal', () {
      final low = _post(id: 'a', userId: 'u1', createdAt: now, likes: 1);
      final high = _post(id: 'b', userId: 'u2', createdAt: now, likes: 50);
      expect(
        FeedRanker.score(high, const AffinityProfile(), now, rng, config: noJitter),
        greaterThan(
            FeedRanker.score(low, const AffinityProfile(), now, rng, config: noJitter)),
      );
    });

    test('new post gets a cold-start floor even with zero engagement', () {
      final fresh = _post(id: 'f', userId: 'u1', createdAt: now);
      final s = FeedRanker.score(
        fresh,
        const AffinityProfile(),
        now,
        rng,
        config: const FeedRankingConfig(jitter: 0.0, newPostFloorBoost: 1.25),
      );
      expect(s, greaterThanOrEqualTo(1.25));
    });

    test('engagement cap prevents one viral post from running away', () {
      final viral = _post(id: 'v', userId: 'u1', createdAt: now, likes: 100000);
      final capped = FeedRanker.score(viral, const AffinityProfile(), now, rng,
          config: const FeedRankingConfig(jitter: 0.0, engagementCap: 400));
      final uncapped = FeedRanker.score(viral, const AffinityProfile(), now, rng,
          config: const FeedRankingConfig(jitter: 0.0, engagementCap: 0));
      expect(capped, lessThan(uncapped));
    });

    test('followed author outranks unfollowed at equal engagement', () {
      final p = _post(id: 'x', userId: 'followed', createdAt: now, likes: 10);
      const affinity = AffinityProfile(followedAuthors: {'followed'});
      final withFollow = FeedRanker.score(p, affinity, now, rng, config: noJitter);
      final without = FeedRanker
          .score(p, const AffinityProfile(), now, rng, config: noJitter);
      expect(withFollow, greaterThan(without));
    });
  });

  group('FeedRanker.diversify', () {
    test('breaks runs longer than maxConsecutiveSameAuthor', () {
      final a = _post(id: 'a1', userId: 'A', createdAt: now, likes: 100);
      final a2 = _post(id: 'a2', userId: 'A', createdAt: now, likes: 90);
      final a3 = _post(id: 'a3', userId: 'A', createdAt: now, likes: 80);
      final b = _post(id: 'b1', userId: 'B', createdAt: now, likes: 10);
      final ranked = [a, a2, a3, b];

      final out = FeedRanker.diversify(
          ranked, const FeedRankingConfig(maxConsecutiveSameAuthor: 2));

      // Never three A's in a row.
      var run = 0;
      var maxRun = 0;
      for (var i = 0; i < out.length; i++) {
        if (i > 0 && out[i].userId == out[i - 1].userId) {
          run++;
        } else {
          run = 1;
        }
        maxRun = math.max(maxRun, run);
      }
      expect(maxRun, lessThanOrEqualTo(2));
      expect(out.map((p) => p.id).toSet(), equals({'a1', 'a2', 'a3', 'b1'}));
    });

    test('disabled when maxConsecutiveSameAuthor <= 0', () {
      final a = _post(id: 'a1', userId: 'A', createdAt: now);
      final a2 = _post(id: 'a2', userId: 'A', createdAt: now);
      final ranked = [a, a2];
      final out = FeedRanker.diversify(
          ranked, const FeedRankingConfig(maxConsecutiveSameAuthor: 0));
      expect(out.map((p) => p.id).toList(), ['a1', 'a2']);
    });
  });

  group('FeedRanker.rank', () {
    test('returns all posts exactly once', () {
      final posts = [
        _post(id: '1', userId: 'A', createdAt: now, likes: 5),
        _post(id: '2', userId: 'B', createdAt: now, likes: 50),
        _post(id: '3', userId: 'A', createdAt: now, likes: 20),
      ];
      final ranked = FeedRanker.rank(
          posts, const AffinityProfile(), now, rng, config: noJitter);
      expect(ranked.length, 3);
      expect(ranked.map((p) => p.id).toSet(), {'1', '2', '3'});
    });
  });
}
