import 'dart:math' as math;

import 'package:postgram/features/reels/models/reel_model.dart';

/// ============================================================================
/// REEL RANKING CONFIG
/// ============================================================================
///
/// Single source of truth for the Reels "For You" ranking. Every signal is a
/// normalised `[0, 1]` sub-score; the seven primary signals are combined with
/// the weights below (they sum to `1.0`, matching the spec's initial
/// configurable weighting):
///
///   watch duration 30% · completion 20% · interest 15% · shares 10%
///   likes/comments/saves 10% · replays 10% · freshness 5%
///
/// These are *tunable defaults*, not permanent rules — the whole point of the
/// hybrid engine is that weights live here so tuning never requires editing the
/// ranking code (and, later, a model can replace [ReelRanker.score] without a
/// rewrite). Multiplicative boosts / penalties (creator relationship, new-creator
/// discovery, negative feedback, skip) are applied on top of the weighted base.
class ReelRankingConfig {
  const ReelRankingConfig({
    this.watchDurationWeight = 0.30,
    this.completionWeight = 0.20,
    this.interestWeight = 0.15,
    this.sharesWeight = 0.10,
    this.engagementWeight = 0.10,
    this.replayWeight = 0.10,
    this.freshnessWeight = 0.05,
    this.freshnessHalfLifeHours = 48.0,
    this.watchSecondsRef = 20.0,
    this.minViewsForConfidence = 8,
    this.lowDataPrior = 0.40,
    this.followedCreatorBoost = 1.5,
    this.engagedCreatorBoost = 1.2,
    this.newCreatorViewFloor = 25,
    this.newCreatorBoost = 1.18,
    this.skipPenalty = 0.55,
    this.seenPenalty = 0.5,
    this.explorationJitter = 0.12,
    this.emptyAffinityJitter = 0.20,
    this.maxConsecutiveSameCreator = 2,
  });

  static const ReelRankingConfig defaults = ReelRankingConfig();

  /// Primary normalised signal weights (sum to 1.0).
  final double watchDurationWeight;
  final double completionWeight;
  final double interestWeight;
  final double sharesWeight;
  final double engagementWeight;
  final double replayWeight;
  final double freshnessWeight;

  /// Recency half-life in hours for the freshness signal.
  final double freshnessHalfLifeHours;

  /// Watch seconds that count as a "full" watch-duration signal (cold-start
  /// guard against long reels dominating purely on absolute seconds).
  final double watchSecondsRef;

  /// Below this many views a reel's quality signals are shrunk toward
  /// [lowDataPrior] so tiny-sample noise cannot dominate, but the reel is never
  /// permanently suppressed (spec §5: "insufficient data").
  final int minViewsForConfidence;
  final double lowDataPrior;

  /// Multiplicative creator-relationship boosts.
  final double followedCreatorBoost;
  final double engagedCreatorBoost;

  /// New-creator discovery: a reel from an unfollowed creator with fewer than
  /// [newCreatorViewFloor] views gets [newCreatorBoost] so established creators
  /// cannot monopolise recommendations (spec §5, §6).
  final int newCreatorViewFloor;
  final double newCreatorBoost;

  /// Behavioural penalties.
  final double skipPenalty;
  final double seenPenalty;

  /// Exploration vs exploitation jitter (fraction of score).
  final double explorationJitter;

  /// Wider jitter when the viewer has no affinity profile yet (cold-start).
  final double emptyAffinityJitter;

  /// Diversity re-rank: never place more than this many consecutive reels from
  /// the same creator. 0 disables diversity re-ranking.
  final int maxConsecutiveSameCreator;

  /// The seven primary weights summed (for tests / sanity).
  double get weightSum =>
      watchDurationWeight +
      completionWeight +
      interestWeight +
      sharesWeight +
      engagementWeight +
      replayWeight +
      freshnessWeight;
}

/// ============================================================================
/// REEL RANK CONTEXT
/// ============================================================================
///
/// Everything the ranker needs that is *not* on the reel document itself: the
/// viewer's affinity, negative feedback, and per-user behavioural signals. Kept
/// as plain data so the engine stays pure (no Firestore) and unit-testable.
class ReelRankContext {
  const ReelRankContext({
    this.followedCreators = const <String>{},
    this.engagedCreators = const <String>{},
    this.interestHashtags = const <String>{},
    this.seenReelIds = const <String>{},
    this.notInterestedReelIds = const <String>{},
    this.notInterestedCreators = const <String>{},
    this.notInterestedHashtags = const <String>{},
    this.replaysByReel = const <String, int>{},
    this.skippedReelIds = const <String>{},
  });

  /// Creator uids the viewer follows — a strong positive relationship signal.
  final Set<String> followedCreators;

  /// Creators the viewer recently watched/liked (soft affinity).
  final Set<String> engagedCreators;

  /// Lower-cased interest hashtags (onboarding picks + engaged-with tags).
  final Set<String> interestHashtags;

  /// Reels already surfaced this session — gently demoted (duplicate
  /// suppression), not hard-removed, so the feed can still loop them if thin.
  final Set<String> seenReelIds;

  /// Explicit "Not interested" signals — these reels are excluded entirely.
  final Set<String> notInterestedReelIds;
  final Set<String> notInterestedCreators;
  final Set<String> notInterestedHashtags;

  /// Per-user intentional replays (distinct from auto-loop) keyed by reel id.
  final Map<String, int> replaysByReel;

  /// Reels the viewer skipped almost immediately — demoted.
  final Set<String> skippedReelIds;

  bool get isEmpty =>
      followedCreators.isEmpty &&
      engagedCreators.isEmpty &&
      interestHashtags.isEmpty;
}

/// ============================================================================
/// REEL RANKER
/// ============================================================================
///
/// Pure, side-effect-free ranking engine for the Reels "For You" feed. It is
/// deliberately independent of the Flutter UI and of Firestore: it scores a
/// candidate pool the repository already fetched, so it adds zero extra reads
/// and is trivially testable. Later an ML model can replace [score] without
/// touching the feed wiring (spec §11 migration path).
class ReelRanker {
  const ReelRanker._();

  /// Whether a reel must be excluded outright (hard negative feedback).
  static bool isExcluded(ReelModel reel, ReelRankContext ctx) {
    if (ctx.notInterestedReelIds.contains(reel.id)) return true;
    if (ctx.notInterestedCreators.contains(reel.creatorId)) return true;
    if (ctx.notInterestedHashtags.isNotEmpty) {
      for (final tag in reel.hashtags) {
        final norm = _normTag(tag);
        if (norm.isNotEmpty && ctx.notInterestedHashtags.contains(norm)) {
          return true;
        }
      }
    }
    return false;
  }

  /// Score a single reel. Higher = more relevant to this viewer right now.
  /// Excluded reels return `-1.0` so callers can drop them.
  static double score(
    ReelModel reel,
    ReelRankContext ctx,
    DateTime now,
    math.Random rng, {
    ReelRankingConfig config = ReelRankingConfig.defaults,
  }) {
    if (isExcluded(reel, ctx)) return -1.0;

    final views = reel.views;
    final duration = reel.duration > 0 ? reel.duration : 1;
    final avgWatchSeconds = views > 0 ? reel.watchSeconds / views : 0.0;

    // --- Small-sample confidence blend (cold-start guard) ---
    final confidence = config.minViewsForConfidence <= 0
        ? 1.0
        : (views / config.minViewsForConfidence).clamp(0.0, 1.0).toDouble();
    double shrinkToPrior(double raw) =>
        config.lowDataPrior + (raw - config.lowDataPrior) * confidence;

    // --- Normalised signals (each [0,1]) ---
    // Completion: fraction of the reel watched on average.
    final completionRaw = (avgWatchSeconds / duration).clamp(0.0, 1.0);
    final completion = shrinkToPrior(completionRaw);

    // Watch duration: absolute average seconds, normalised by a reference so a
    // long-but-ignored reel cannot dominate purely on length.
    final watchRaw = config.watchSecondsRef > 0
        ? (avgWatchSeconds / config.watchSecondsRef).clamp(0.0, 1.0)
        : 0.0;
    final watchDuration = shrinkToPrior(watchRaw);

    // Interest: hashtag overlap with the viewer's interests.
    double interest = 0.0;
    if (ctx.interestHashtags.isNotEmpty && reel.hashtags.isNotEmpty) {
      final wanted = ctx.interestHashtags.length;
      var overlap = 0;
      for (final tag in reel.hashtags) {
        final norm = _normTag(tag);
        if (norm.isNotEmpty && ctx.interestHashtags.contains(norm)) {
          overlap++;
        }
      }
      final denom = math.max(1, math.min(wanted, 3));
      interest = (overlap / denom).clamp(0.0, 1.0);
    }

    // Shares / engagement rates (log-damped volume + rate so raw counts never
    // dominate and popularity alone cannot run the feed).
    final shareRate = views > 0 ? reel.shares / views : 0.0;
    final shares = shrinkToPrior((shareRate * 6.0).clamp(0.0, 1.0));

    final likeRate = views > 0 ? reel.likes / views : 0.0;
    final commentRate = views > 0 ? reel.comments / views : 0.0;
    final saveRate = views > 0 ? reel.saves / views : 0.0;
    final engagementRaw =
        ((likeRate * 2.0).clamp(0.0, 1.0) +
                (commentRate * 4.0).clamp(0.0, 1.0) +
                (saveRate * 3.0).clamp(0.0, 1.0)) /
            3.0;
    final engagement = shrinkToPrior(engagementRaw);

    // Replays: intentional re-watches by this viewer (distinct from auto-loop).
    final replays = ctx.replaysByReel[reel.id] ?? 0;
    final replay = replays <= 0 ? 0.0 : (replays / 3.0).clamp(0.0, 1.0);

    // Freshness: exponential recency decay.
    final ageHours = now.difference(reel.createdAt).inMinutes / 60.0;
    final clampedAge = ageHours < 0 ? 0.0 : ageHours;
    final freshness = config.freshnessHalfLifeHours > 0
        ? math.pow(0.5, clampedAge / config.freshnessHalfLifeHours).toDouble()
        : 1.0;

    // --- Weighted base (sums to ~1.0 before boosts) ---
    var base = watchDuration * config.watchDurationWeight +
        completion * config.completionWeight +
        interest * config.interestWeight +
        shares * config.sharesWeight +
        engagement * config.engagementWeight +
        replay * config.replayWeight +
        freshness * config.freshnessWeight;

    // Guarantee a non-zero floor so a fresh reel with no data is still eligible
    // for controlled initial exposure (never permanently suppressed).
    base = math.max(base, 0.02);

    // --- Creator relationship scoring ---
    final isFollowed = ctx.followedCreators.contains(reel.creatorId);
    final isEngaged = ctx.engagedCreators.contains(reel.creatorId);
    if (isFollowed) {
      base *= config.followedCreatorBoost;
    } else if (isEngaged) {
      base *= config.engagedCreatorBoost;
    } else if (config.newCreatorBoost > 1.0 && views < config.newCreatorViewFloor) {
      // New / unfollowed creator discovery floor.
      base *= config.newCreatorBoost;
    }

    // --- Negative feedback / behaviour penalties ---
    if (ctx.skippedReelIds.contains(reel.id)) {
      base *= config.skipPenalty;
    }
    if (ctx.seenReelIds.contains(reel.id)) {
      base *= config.seenPenalty;
    }

    // --- Exploration vs exploitation ---
    final jitter = ctx.isEmpty ? config.emptyAffinityJitter : config.explorationJitter;
    base *= 1.0 + (rng.nextDouble() - 0.5) * 2.0 * jitter;

    return base;
  }

  /// Rank a candidate pool: drop excluded reels, score, sort descending, then
  /// apply creator-diversity re-ranking. [seen] reels are demoted (not removed)
  /// so a thin feed can still fill, but fresh eligible content surfaces first.
  static List<ReelModel> rank(
    List<ReelModel> reels,
    ReelRankContext ctx,
    DateTime now,
    math.Random rng, {
    ReelRankingConfig config = ReelRankingConfig.defaults,
  }) {
    final eligible = reels.where((r) => !isExcluded(r, ctx)).toList();
    if (eligible.isEmpty) return const <ReelModel>[];

    final scored = <ReelModel, double>{
      for (final r in eligible) r: score(r, ctx, now, rng, config: config),
    };
    final ranked = [...eligible]
      ..sort((a, b) => scored[b]!.compareTo(scored[a]!));
    return diversify(ranked, config);
  }

  /// Diversity re-rank: keep the scored order but never place more than
  /// [ReelRankingConfig.maxConsecutiveSameCreator] reels from the same creator
  /// back-to-back (spec §6: "Avoid consecutive videos from the same creator").
  static List<ReelModel> diversify(
    List<ReelModel> ranked,
    ReelRankingConfig config,
  ) {
    final maxRun = config.maxConsecutiveSameCreator;
    if (maxRun <= 0 || ranked.length < 2) return ranked;

    final pending = [...ranked];
    final out = <ReelModel>[];
    while (pending.isNotEmpty) {
      var pickIndex = 0;
      if (out.length >= maxRun) {
        final lastCreator = out[out.length - 1].creatorId;
        var run = 0;
        for (var i = out.length - 1;
            i >= 0 && out[i].creatorId == lastCreator;
            i--) {
          run++;
        }
        if (run >= maxRun) {
          for (var i = 1; i < pending.length; i++) {
            if (pending[i].creatorId != lastCreator) {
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

  static String _normTag(String tag) =>
      tag.trim().toLowerCase().replaceAll('#', '');

  /// ========================================================================
  /// TRENDING (velocity) — "rapidly growing" reels, not just newest.
  /// ========================================================================
  ///
  /// A reel trends when its *engagement velocity* is high: strong weighted
  /// engagement (with completion + shares/saves counted heavier) divided by an
  /// age gravity term, so a reel blowing up in the last few hours outranks an
  /// old viral one, while raw popularity alone still cannot dominate (the age
  /// and rate normalisation suppress it). Pure over data already fetched.
  static double trendScore(
    ReelModel reel,
    DateTime now, {
    ReelTrendingConfig config = ReelTrendingConfig.defaults,
  }) {
    final views = reel.views;
    final duration = reel.duration > 0 ? reel.duration : 1;
    final avgWatchSeconds = views > 0 ? reel.watchSeconds / views : 0.0;
    final completion = (avgWatchSeconds / duration).clamp(0.0, 1.0);

    // Weighted engagement, normalised by views so a small-but-loved reel can
    // trend over a big-but-ignored one (rate, not raw count).
    final weighted = reel.likes * config.likeWeight +
        reel.comments * config.commentWeight +
        reel.shares * config.shareWeight +
        reel.saves * config.saveWeight;
    final rate = views > 0 ? weighted / views : 0.0;

    // Category-based discovery: surface by hashtag volume within the recent
    // window is handled upstream by the candidate pool; here we blend the
    // completion quality so a trending reel is also worth watching.
    final quality = completion * config.completionWeight;

    // Age gravity: velocity = engagement / (age^gravity). +2 hours avoids a
    // divide-by-zero spike for brand-new reels.
    final ageHours = now.difference(reel.createdAt).inMinutes / 60.0;
    final clampedAge = (ageHours < 0 ? 0.0 : ageHours) + 2.0;
    final velocity =
        (rate + quality) / math.pow(clampedAge, config.ageGravity).toDouble();

    // Log-damped volume term so a reel with real reach still surfaces, without
    // letting absolute popularity swamp the velocity signal.
    final volume = math.log(views + 1.0);
    return velocity * config.velocityGain + volume * config.volumeWeight;
  }

  /// Rank a candidate pool into a Trending feed by [trendScore] (desc).
  static List<ReelModel> rankTrending(
    List<ReelModel> reels,
    DateTime now, {
    ReelTrendingConfig config = ReelTrendingConfig.defaults,
  }) {
    final scored = <ReelModel, double>{
      for (final r in reels) r: trendScore(r, now, config: config),
    };
    final ranked = [...reels]
      ..sort((a, b) => scored[b]!.compareTo(scored[a]!));
    return diversify(ranked, ReelRankingConfig(maxConsecutiveSameCreator: config.maxConsecutiveSameCreator));
  }
}

/// ============================================================================
/// REEL TRENDING CONFIG
/// ============================================================================
class ReelTrendingConfig {
  const ReelTrendingConfig({
    this.likeWeight = 1.0,
    this.commentWeight = 3.0,
    this.shareWeight = 5.0,
    this.saveWeight = 4.0,
    this.completionWeight = 6.0,
    this.ageGravity = 1.3,
    this.velocityGain = 100.0,
    this.volumeWeight = 0.6,
    this.maxConsecutiveSameCreator = 2,
  });

  static const ReelTrendingConfig defaults = ReelTrendingConfig();

  final double likeWeight;
  final double commentWeight;
  final double shareWeight;
  final double saveWeight;
  final double completionWeight;
  final double ageGravity;
  final double velocityGain;
  final double volumeWeight;
  final int maxConsecutiveSameCreator;
}
