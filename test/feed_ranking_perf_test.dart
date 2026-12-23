import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/features/feed/models/feed_post_model.dart';
import 'package:postgram/features/feed/repositories/feed_ranker.dart';

/// Correctness-under-load guard for the ranking engine (spec §5/§8).
///
/// HONESTY NOTE: this is a deterministic functional guard, NOT a device latency
/// benchmark. It proves the pipeline scales without pathological blow-up
/// (no dropped/duplicated items, diversity invariant holds) at a realistic
/// candidate-pool size. Real feed latency must be measured on-device.
void main() {
  final now = DateTime(2026, 12, 23, 12);
  const config = FeedRankingConfig(jitter: 0.0);

  List<FeedPost> buildPosts(int n, {int authors = 50}) {
    final rng = math.Random(7);
    return List.generate(n, (i) {
      final author = 'u${i % authors}';
      final created = now.subtract(Duration(minutes: rng.nextInt(2000)));
      return FeedPost(
        id: 'p$i',
        userId: author,
        username: author,
        caption: 'c',
        createdAt: created,
        updatedAt: created,
        likeCount: rng.nextInt(400),
        commentCount: rng.nextInt(40),
        shareCount: rng.nextInt(20),
        saveCount: rng.nextInt(20),
        hashtags: ['t${rng.nextInt(10)}'],
      );
    });
  }

  test('rank + diversify preserves the full set at load size (1500)', () {
    final posts = buildPosts(1500);
    final ranked = FeedRanker.rank(
      posts,
      const AffinityProfile(followedAuthors: {'u1', 'u2'}),
      now,
      math.Random(1),
      config: config,
    );
    expect(ranked.length, posts.length);
    expect(ranked.map((p) => p.id).toSet(), posts.map((p) => p.id).toSet());
  });

  test('diversity invariant holds under load', () {
    // Concentrate many posts on a few authors to stress the re-rank.
    final posts = buildPosts(1200, authors: 4);
    final ranked = FeedRanker.diversify(
      posts,
      const FeedRankingConfig(maxConsecutiveSameAuthor: 2),
    );
    var run = 0;
    var maxRun = 0;
    for (var i = 0; i < ranked.length; i++) {
      if (i > 0 && ranked[i].userId == ranked[i - 1].userId) {
        run++;
      } else {
        run = 1;
      }
      if (run > maxRun) maxRun = run;
    }
    expect(maxRun, lessThanOrEqualTo(2));
    expect(ranked.length, 1200);
  });

  test('reel interleave never drops items', () {
    final posts = buildPosts(500);
    final reels = buildPosts(120).map((p) => p.copyWith(isReel: true)).toList();
    final mixed = FeedRanker.interleaveReels(
      posts: posts,
      reels: reels,
      rng: math.Random(3),
    );
    expect(mixed.length, posts.length + reels.length);
  });
}
