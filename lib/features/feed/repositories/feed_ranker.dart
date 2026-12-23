import 'dart:math' as math;

import 'package:postgram/features/feed/models/feed_post_model.dart';

/// ============================================================================
/// FEED RANKING CONFIG
/// ============================================================================
///
/// Single source of truth for every ranking weight. The engine reads these
/// instead of hardcoding numbers, so tuning the feed never requires editing
/// ranking logic spread across the app (spec §2: "Create configurable scoring
/// weights instead of hardcoding ranking rules"). Defaults reproduce the exact
/// behaviour that shipped before this refactor, so passing [FeedRankingConfig.defaults]
/// (or omitting a config) is byte-for-byte the old ranking plus the new
/// cold-start / discovery / diversity stages.
class FeedRankingConfig {
  const FeedRankingConfig({
    this.halfLifeHours = 12.0,
    this.likeWeight = 1.0,
    this.commentWeight = 3.0,
    this.shareWeight = 5.0,
    this.saveWeight = 4.0,
    this.loveWeight = 2.0,
    this.followingBoost = 1.6,
    this.perEngagedHashtagBoost = 0.22,
    this.maxHashtagBoost = 0.9,
    this.jitter = 0.18,
    this.reelDensity = 0.25,
    this.verifiedBonus = 5.0,
    this.mediaBonus = 3.0,
    this.hashtagBonus = 1.0,
    this.engagementCap = 400.0,
    this.newPostWindowHours = 6.0,
    this.newPostFloorBoost = 1.25,
    this.unfollowedDiscoveryBoost = 1.15,
    this.maxConsecutiveSameAuthor = 2,
  });

  static const FeedRankingConfig defaults = FeedRankingConfig();

  /// Engagement half-life in hours (recency decay velocity proxy).
  final double halfLifeHours;

  /// Relative value of each engagement type.
  final double likeWeight;
  final double commentWeight;
  final double shareWeight;
  final double saveWeight;
  final double loveWeight;

  /// Multiplicative affinity boosts.
  final double followingBoost;
  final double perEngagedHashtagBoost;
  final double maxHashtagBoost;

  /// Exploration jitter magnitude (fraction of score).
  final double jitter;

  /// Target share of the mixed feed that should be reels.
  final double reelDensity;

  /// Small quality bonuses.
  final double verifiedBonus;
  final double mediaBonus;
  final double hashtagBonus;

  /// Caps the (engagement + 1) term before decay so a single viral post cannot
  /// dominate the entire feed (spec §2: "Never allow popularity alone to
  /// dominate"). 0 disables the cap.
  final double engagementCap;

  /// Cold-start for new posts: a post younger than [newPostWindowHours] is given
  /// [newPostFloorBoost] even if it has no engagement yet, so fresh content from
  /// any creator can get its first impressions instead of being buried by decay.
  final double newPostWindowHours;
  final double newPostFloorBoost;

  /// Creator discovery: a small boost for authors the viewer does NOT follow, so
  /// the For You feed is not purely a following leaderboard and new creators get
  /// fair exposure. 1.0 disables it.
  final double unfollowedDiscoveryBoost;

  /// Diversity re-rank: never place more than this many consecutive items from
  /// the same author. 0 disables diversity re-ranking.
  final int maxConsecutiveSameAuthor;
}

/// ============================================================================
/// FEED RANKER
/// ============================================================================
///
/// Pure, side-effect-free ranking engine for the "For You" home feed. It borrows
/// the two ideas that make Facebook / TikTok feeds feel personal:
///
///  1. **Affinity** — content from people you follow and about topics you engage
///     with is pushed up; a followed author or a matching hashtag multiplies the
///     score rather than just adding a flat bonus.
///  2. **Velocity + recency decay** — engagement is normalised by an exponential
///     half-life, so a post that is getting likes *right now* outranks an older
///     post that merely accumulated a lot over days (the classic TikTok signal).
///
/// On top of that: **cold-start** floors for brand-new posts, an **unfollowed
/// discovery** boost so new creators surface, an **engagement cap** so one viral
/// post never dominates, an **exploration jitter**, and an author **diversity**
/// re-rank. Everything is pure over data the repository already fetched, so it
/// is trivially unit-testable and adds zero extra Firestore reads.
class AffinityProfile {
  const AffinityProfile({
    this.followedAuthors = const <String>{},
    this.engagedHashtags = const <String>{},
    this.videoAffinity = 1.0,
  });

  /// Author uids the viewer follows — a strong positive signal.
  final Set<String> followedAuthors;

  /// Lower-cased hashtags / topics the viewer interacts with (selected topics,
  /// hashtags on posts they liked). Drives topic affinity.
  final Set<String> engagedHashtags;

  /// Preference multiplier for video / reel style content (>=1 favours video).
  final double videoAffinity;

  bool get isEmpty =>
      followedAuthors.isEmpty && engagedHashtags.isEmpty && videoAffinity == 1.0;
}

class FeedRanker {
  const FeedRanker._();

  /// Score a single feed item. Higher = more relevant to this viewer right now.
  /// [config] controls every weight; omitting it uses [FeedRankingConfig.defaults]
  /// which preserves the pre-config ranking for the shared signals.
  static double score(
    FeedPost post,
    AffinityProfile affinity,
    DateTime now,
    math.Random rng, {
    FeedRankingConfig config = FeedRankingConfig.defaults,
  }) {
    final ageHours = now.difference(post.createdAt).inMinutes / 60.0;
    final clampedAge = ageHours < 0 ? 0.0 : ageHours;

    final engagement = post.likeCount * config.likeWeight +
        post.commentCount * config.commentWeight +
        post.shareCount * config.shareWeight +
        post.saveCount * config.saveWeight +
        post.loveCount * config.loveWeight;

    // Engagement cap: a single mega-viral post cannot run away with the feed.
    final cappedEngagement = config.engagementCap > 0
        ? (engagement + 1.0) > config.engagementCap
            ? config.engagementCap
            : engagement + 1.0
        : engagement + 1.0;

    // Exponential recency decay (velocity proxy).
    final decay =
        math.pow(0.5, clampedAge / config.halfLifeHours).toDouble();
    var score = cappedEngagement * decay;

    // ---- Cold-start floor for brand-new posts ----
    // A post inside the discovery window still gets a minimum push even with
    // zero engagement, so new creators can earn their first impressions.
    if (clampedAge <= config.newPostWindowHours && config.newPostFloorBoost > 1.0) {
      score = math.max(score, config.newPostFloorBoost);
    }

    // ---- Affinity signals ----
    final isFollowed = affinity.followedAuthors.contains(post.userId);
    if (isFollowed) {
      score *= config.followingBoost;
    } else if (config.unfollowedDiscoveryBoost > 1.0) {
      // Creator discovery: mildly lift unfollowed authors so For You is not just
      // a following leaderboard (spec §2 "Creator discovery", "fair discovery").
      score *= config.unfollowedDiscoveryBoost;
    }

    final tags = post.hashtags;
    if (tags != null && tags.isNotEmpty && affinity.engagedHashtags.isNotEmpty) {
      var overlap = 0;
      for (final tag in tags) {
        final norm = tag.trim().toLowerCase().replaceAll('#', '');
        if (norm.isNotEmpty && affinity.engagedHashtags.contains(norm)) {
          overlap++;
        }
      }
      if (overlap > 0) {
        final boost = (config.perEngagedHashtagBoost * overlap)
            .clamp(0.0, config.maxHashtagBoost);
        score *= 1.0 + boost;
      }
    }

    // ---- Content-type affinity ----
    final isVideo = post.isReel || post.mediaType == PostMediaType.video;
    if (isVideo) {
      score *= affinity.videoAffinity;
    }

    // ---- Small quality bonuses ----
    if (post.isVerified) score += config.verifiedBonus;
    if (post.hasMedia) score += config.mediaBonus;
    if (tags != null && tags.isNotEmpty) score += config.hashtagBonus;

    // ---- Exploration jitter (wider when the viewer has no affinity yet) ----
    final effectiveJitter =
        affinity.isEmpty ? config.jitter * 1.5 : config.jitter;
    score *= 1.0 + (rng.nextDouble() - 0.5) * 2.0 * effectiveJitter;

    return score;
  }

  /// Rank [posts] by descending score, then apply author diversity.
  static List<FeedPost> rank(
    List<FeedPost> posts,
    AffinityProfile affinity,
    DateTime now,
    math.Random rng, {
    FeedRankingConfig config = FeedRankingConfig.defaults,
  }) {
    final scored = <FeedPost, double>{
      for (final p in posts) p: score(p, affinity, now, rng, config: config),
    };
    final ranked = [...posts]..sort((a, b) => scored[b]!.compareTo(scored[a]!));
    return diversify(ranked, config);
  }

  /// Diversity re-rank: preserve the scored order but demote any item that would
  /// place more than [FeedRankingConfig.maxConsecutiveSameAuthor] posts from the
  /// same author back-to-back, pushing it down until a different author appears.
  /// Stable and pure; returns the input untouched when diversity is disabled or
  /// there is nothing to spread.
  static List<FeedPost> diversify(
    List<FeedPost> ranked,
    FeedRankingConfig config,
  ) {
    final maxRun = config.maxConsecutiveSameAuthor;
    if (maxRun <= 0 || ranked.length < 2) return ranked;

    final pending = [...ranked];
    final out = <FeedPost>[];
    while (pending.isNotEmpty) {
      // Take the top item unless it would exceed the author run-length.
      var pickIndex = 0;
      if (out.length >= maxRun) {
        final lastAuthor = out[out.length - 1].userId;
        var run = 0;
        for (var i = out.length - 1; i >= 0 && out[i].userId == lastAuthor; i--) {
          run++;
        }
        if (run >= maxRun) {
          // Find the next item by a different author.
          for (var i = 1; i < pending.length; i++) {
            if (pending[i].userId != lastAuthor) {
              pickIndex = i;
              break;
            }
          }
        }
      }
      out.add(pending.removeAt(pickIndex));
    }
    return out;
  }

  /// Interleave ranked posts and ranked reels into one list. Reels are placed at
  /// roughly every `1 / density` slot with a little random spacing so they feel
  /// scattered ("randomly show reels") rather than clustered, while the strong
  /// posts keep their relative order.
  static List<FeedPost> interleaveReels({
    required List<FeedPost> posts,
    required List<FeedPost> reels,
    required math.Random rng,
    double density = 0.25,
  }) {
    if (reels.isEmpty) return posts;
    if (posts.isEmpty) return reels;

    final result = <FeedPost>[];
    var pi = 0;
    var ri = 0;
    // How many posts to emit before the next reel.
    final base = (1.0 / density).clamp(2.0, 8.0);

    while (pi < posts.length || ri < reels.length) {
      // Emit a run of posts.
      final run = ri == 0
          ? 1
          : (base + rng.nextInt(2) - 1).round().clamp(1, 6);
      for (var k = 0; k < run && pi < posts.length; k++) {
        result.add(posts[pi++]);
      }
      // Then one reel, if any remain and we're not just finishing posts.
      if (ri < reels.length && pi < posts.length) {
        result.add(reels[ri++]);
      } else if (ri < reels.length && pi >= posts.length) {
        // Posts exhausted: append remaining reels spaced out is overkill; just add one.
        result.add(reels[ri++]);
      }
    }
    return result;
  }
}
