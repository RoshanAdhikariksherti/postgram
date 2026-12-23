# Feed Ranking — Future ML Upgrade Path (no rewrite)

The current engine is a **hybrid rule-based + weighted scorer**
(`lib/features/feed/repositories/feed_ranker.dart`) that deliberately works with
little/no training data (spec §2/§6). This doc describes how to graduate it to a
learned model **without a rewrite**, and the platform limits that decide *where*
the model runs.

## 1. Why it is migration-ready today
`FeedRanker` is pure and UI-free: `score(post, affinity, now, rng, config)` and
`rank(...)`. The repository calls it; nothing else knows how scoring works. All
tunables live in one `FeedRankingConfig`. So the only seam to replace is the
scoring function.

## 2. Feature store already being collected (Phases 2/2b/3)
Once rules are deployed, these are the raw signals available for training:
- **Per-event** (`events`): impression(+position, feedMode), open, view,
  not_interested, hide, profile_visit, search.
- **Per-user behavior**: `users/{uid}/likes|loves|reposts|bookmarks`,
  `reel_engagements` (watchSeconds), `not_interested`, `hidden_posts`,
  `interests` (onboarding topics), `feed_preferences`.
- **Per-content**: `post_analytics` (impressions/opens/negative), post counters
  (likes/comments/shares/saves/views), `createdAt`, mediaType, hashtags,
  isVerified.
- **Graph**: `users/{uid}/following|followers`.
- **Daily rollups** (`feed_rollups`): requests, candidates/filtered, latency,
  CTR inputs, avg position, negative rate — the dashboard's metrics double as
  offline evaluation.

## 3. Recommended progression (each step gated, reversible)
### Stage A — keep rules, add learned weights (logistic regression)
- Export the feature store to a training source (see §5).
- Fit a small logistic-regression / GBDT that predicts P(open | features) or a
  weighted engagement score.
- Replace hardcoded weights in `FeedRankingConfig` with the learned weight vector
  (config already externalizes them). `FeedRanker.score` becomes a linear scoring
  function over the same features. **Lowest risk, no infra change.**

### Stage B — pluggable ranker interface
Introduce:
```dart
abstract class FeedRankerStrategy {
  List<FeedPost> rank(List<FeedPost> posts, AffinityProfile a, FeedContext ctx);
}
```
Ship `RuleRankerStrategy` (current) and `ModelRankerStrategy` behind a flag; the
repository selects one. Enables shadow scoring + A/B without touching callers.

### Stage C — shadow scoring + A/B
- Run the model in shadow (score but don't serve) to log predicted vs actual.
- A/B by bucketing users (uid hash); compare CTR / negative-feedback / avg
  position in `/feed-analytics` (these are already tracked).

### Stage D — promote model, keep rule fallback
- Serve model scores; on any error/timeout fall back to `RuleRankerStrategy`
  (never break the feed).
- Keep the hard guardrails regardless of model: recency floor (cold-start),
  unfollowed discovery boost, engagement cap, author diversity, negative-feedback
  filtering (spec §2: popularity must never dominate).

## 4. Where the model RUNS (Spark constraint)
Cloud Functions are unavailable on Spark, so serving options are:
1. **On-device (recommended first)** — a tiny model (e.g. `tflite_flutter` /
   a fixed weight vector + feature extraction in Dart) scores the already-fetched
   candidate window. No new infra, no billing, respects the "avoid downloading
   the whole collection" rule (still scores a bounded pool).
2. **Existing `server/` Node backend** — move candidate generation + scoring to a
   self-hosted API when the candidate pool outgrows the client window. Auth via
   the existing Firebase ID token. This is the "separate recommendation service
   only when justified by scale" the spec §6 allows.
3. **Cloud Functions / Vertex AI** — only after upgrading `postgram-51dc3` to the
   **Blaze** plan (requires the owner's billing decision; not assumed).

## 5. Training data pipeline (no Functions needed)
- **Offline export**: one-off Admin SDK script (owner-run locally) or the
  Firebase Console scheduled export of `events` + `post_analytics` + user
  behavior to Cloud Storage → build feature/label tables.
- **Labels**: `open`/`view` after `impression` (position-aware); `like`/`save`/
  `comment`/`share` as positive engagement; `not_interested`/`hide` as negatives.
- **Dedup**: impressions are session-deduped client-side (`EventTracker`), so a
  row = a genuine serve; join impressions→opens by (actor, targetId, ts window).
- **Cold-start features**: post age bucket, author follower count (snapshot onto
  posts at publish if needed), topic coverage.

## 6. Guardrails to preserve through every stage
- Never let popularity alone dominate (engagement cap + discovery boost stay).
- New users/creators keep fair exposure (cold-start floor stays).
- Following feed stays chronological (only For You is ranked).
- Privacy: users never see others' behavioral data (rules already admin-gate
  `events`/`feed_rollups`); training uses aggregated/owner-scoped data.
- No fabricated metrics: dashboard distinguishes "not tracked" (null) from 0.

## 7. Definition of done for an ML rollout
- Model beats the rule baseline on offline eval (AUC / NDCG) AND on the live
  `/feed-analytics` A/B (higher CTR, lower negative-feedback, no latency
  regression, no empty-feed spike).
- Fallback proven: forcing a model error still renders the feed.
- Rollback = flip the strategy flag back to `RuleRankerStrategy` (no deploy).
