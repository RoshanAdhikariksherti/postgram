# PHASE 5 BLUEPRINT — Live Online Learning, Mid-Session Re-Rank + Feedback-Loop Debias (design-only; no repo changes)

Goal: turn the Phase 4 static ranker into a **learning** one, add a **safe mid-session
re-rank** (deferred from Phase 4 §11 because it conflicts with the stable-swipe UX), and
**debias the feedback loop** so watch-time ranking doesn't collapse into a rich-get-richer
filter bubble.

**Status: DESIGN ONLY.** No `lib/`, `server/`, `firestore.rules`, or indexes modified. Phase 5
**does add a rules block** (`live_prefs`) — the only Phase-5 rules touch — and it inherits the
project's hard constraints (restated below so the doc is self-contained; these come from the
project memory / standing rules, not invented here).

Carried constraints:
- **Spark, no Cloud Functions** → all learning is **client-side** (Dart) + an optional **Node
  server periodic job** (admin SDK). No model server.
- **The installed `cloud_firestore` has NO `getAll`** (confirmed: the only `getAll(` in `lib/` is
  `FlutterContacts.getAll`). Batch reads via **`Future.wait` + `get()`**. ⚠️ **This corrects the
  Phase 4 doc**, which wrote `FirebaseFirestore.instance.getAll(refs)` — that call must be replaced
  with the `Future.wait` pattern here and when Phase 4 is implemented.
- **Default-deny rules trap** (recorded): a learned counter missing from a write whitelist, or a
  subcollection with no rule block, silently no-ops while the Dart call-site swallows the error.
  Phase 5 introduces `live_prefs` → **every field the learner writes must be in the rule's
  `hasOnly`, and `rules-tests` must assert the effective rule** before trusting learning works.
- **Behavior behind feature flags; no silent failure; no dead code; concurrent-churn re-verify.**
- **Pure-engine precedent:** `ReelRanker` is explicitly built so *"a model can replace
  `ReelRanker.score` without a rewrite"* (`reel_ranker.dart:19`) and the *"engine stays
  UI/Firestore-independent"* (`reel_providers.dart:38`). Phase 5 uses that exact seam.

---

## 1. Ground-truth — Phase 5 extends what already exists (re-verified)

`ReelRankingConfig` (`reel_ranker.dart:22-70`) already implements the primitives Phase 5 needs —
this is **not** greenfield:
- **Weight vector = the config** (`watchDurationWeight 0.30 … freshnessWeight 0.05`, sum 1.0) —
  the exact object online learning adjusts.
- **Exposure/confidence shrinkage:** `minViewsForConfidence` + `lowDataPrior` — *"below this many
  views shrink toward the prior so tiny-sample noise cannot dominate, but never permanently
  suppressed"* (`:64-68`). = the debias core for low-exposure items.
- **Fatigue / negative feedback:** `seenPenalty` (0.5), `skipPenalty` (0.55) (`:39-40`).
- **Cold-start fairness:** `newCreatorViewFloor` + `newCreatorBoost` (`:37-38`).
- **Absolute-value normalization:** `watchSecondsRef` — *"watch seconds that count as a full
  signal (guard against long content dominating on absolute seconds)"* (`:60-62`). = the
  exposure/length-normalized-quality idea.
- **Exploration:** `explorationJitter` / `emptyAffinityJitter` (`:41-42`).
- **Re-rank-on-fresh precedent:** reels already re-rank on new snapshots —
  `rankTrending(fresh, DateTime.now())` (`reel_providers.dart:147,205`). Phase 4/5 adapt this to
  live's stricter stable-page rule.
- **Affinity-read precedent:** `feed_provider._engagedHashtags()` (`:414`) → mirror for reading the
  learned prefs.

**Conclusion:** Phase 5 = (a) make `LiveRankingConfig` a *learned* value, (b) add a *safe* re-rank
seam, (c) reuse + extend the existing debias knobs to live. All three are separable, each behind
its own flag.

---

## 2. The three sub-features (independently shippable)

| Sub | Flag | Depends on | Ships value even if others deferred |
|---|---|---|---|
| **5a Online learning** (per-user weight adaptation) | `USE_LIVE_ONLINE_LEARN` | Phase 3 (events/analytics), Phase 4 (LiveRanker) | yes — improves relevance over sessions |
| **5b Mid-session re-rank** (current-page refresh) | `USE_LIVE_MIDRERANK` | Phase 4 (stable order) | yes — freshness within a session |
| **5c Feedback-loop debias** | `USE_LIVE_DEBIAS` | Phase 3 (impressions + `position`) | yes — fairness / discovery |

Recommended order: **5c → 5b → 5a** (debias first so learning doesn't entrench a bubble; re-rank
before learning so the loop is responsive; learning last as it needs the most data).

---

## 3. 5a — Online learning (client-side, Spark-safe)

### 3.1 Reward definition (from Phase 3 data, no new collection)
A single normalised live reward per (viewer, stream) session, computed from `events`/`live_analytics`
already written:
```
reward = w_watch  * min(watchSeconds / watchSecondsRef, 1)      // foreground watch depth
       + w_follow * follow_from_live?1:0                        // strongest retention
       + w_share  * share?1:0
       + w_gift   * min(giftPoints / giftRef, 1)                // server-folded only (§3.4)
       + w_chat   * chat?1:0
       - w_exit   * exitedBefore(30s)?1:0                        // early bounce
       - w_ni     * not_interested?1:0
```
Weights here are the *reward-shaping* constants (fixed); the **learned** quantity is the *ranking*
weights (§3.2), updated toward what historically predicted reward.

### 3.2 What is learned — per-user ranking-weight deltas
Store a small bounded vector in **`live_prefs/{uid}`** (or `users/{uid}/live_prefs`):
```
{ uid, updatedAt,
  // multiplicative deltas on LiveRankingConfig, EMA-learned, clamped to [0.5, 2.0]:
  watchDelta, likeDelta, chatDelta, followDelta, shareDelta, giftDelta,
  followedHostBoost, watchedHostBoost,
  categoryAffinity: { gaming: 0.8, music: 1.1, ... },   // per-category interest (EMA)
  exposure: { <streamId>: impressionsCount },           // fatigue/debias ledger (bounded, newest N)
  samples: <int> }                                      // confidence gate (mirrors minViewsForConfidence)
```
**Update rule (EMA, no gradient descent — explainable + swappable):** after each live session,
```
observedSignal = reward attributable to that signal this session
ema[k] = (1 - lr) * ema[k] + lr * observedSignal
delta[k] = clamp(ema[k] / baseline[k], 0.5, 2.0)
```
`lr` small (e.g. 0.1); decay toward 1.0 over inactivity (interest drift); `samples < minSamples`
→ shrink deltas to the **global prior** (§3.3), mirroring `lowDataPrior`.

### 3.3 Global prior (the "model side", no CF) — Node server periodic job
A single client can't learn popularity without bias; the **existing Node server** (which already
runs `startLiveCleanupTimer`, Phase 1) computes a **decaying quality prior** per stream and writes
it onto `live_streams` via admin:
```
// server/src/live/quality_prior.ts — DESIGN ONLY (same setInterval(...).unref() shape as cleanup)
prior = watchSeconds / max(viewers, 1)          // avg watch depth (exposure-normalized)
      blended with a global recency-decayed mean, shrunk by lowDataPrior when viewers < K.
```
Client reads the prior **free** from the `live_streams` doc (already fetched by `streamLiveNow`) →
zero extra reads, server-authoritative (not client-inflatable). This also satisfies the Phase 4
"server-fold `giftPoints`" open item (§4 of Phase 4).

### 3.4 The seam — LiveRankingConfig becomes a built value
```dart
// DESIGN ONLY — pure builder; LiveRanker.score stays untouched (the "model" swap point)
LiveRankingConfig buildLiveConfig(LiveRankingConfig base, LivePrefs? prefs, {int? minSamples}) {
  if (prefs == null || (minSamples != null && prefs.samples < minSamples)) return base; // prior
  return base.copyWith(
    watchWeight: base.watchWeight * prefs.watchDelta,
    likeWeight:  base.likeWeight  * prefs.likeDelta,
    // ... chat/follow/share/gift ...
    followedHostBoost: base.followedHostBoost * prefs.followedHostBoost,
    categoryAffinity: prefs.categoryAffinity,
  );
}
```
The learner itself is a **pure function + a colocated unit test** (exactly the ReelRanker pattern),
so it can later be replaced by a real model without touching the engine or UI.

---

## 4. 5b — Mid-session re-rank (safe current-page refresh)

Phase 4 froze order so the active stream never jumps (`live_streams_screen.dart:61-62,81`). Phase 5
adds re-rank **without violating that**:

**Rule: pin the current, re-rank only the forward queue.**
```dart
// DESIGN ONLY — re-rank streams AFTER the current page; never reorder the playing one.
List<LiveStreamModel> rerankAhead({
  required List<LiveStreamModel> ordered,   // current stable order
  required int currentIndex,                // the stream being watched
  required Map<String, LiveAnalytics> fresh,// re-fetched analytics (Future.wait + get)
  required LiveAffinityProfile affinity,
  required LiveRankingConfig config,        // possibly learned (§3.4)
  required math.Random rng,
  double hysteresis = 0.08,                 // only move if score gap > 8% (anti-thrash)
}) {
  final pinned = ordered[currentIndex];
  final ahead = ordered.sublist(currentIndex + 1);
  final reranked = LiveRanker.rank(ahead, fresh, affinity, DateTime.now(), rng, config: config);
  // hysteresis: keep an item's slot unless the new order beats it by > hysteresis
  return [...ordered.sublist(0, currentIndex), pinned, ...applyHysteresis(ahead, reranked, hysteresis)];
}
```
**Triggers (in priority order):**
1. **Explicit gesture** (recommended default) — a "For You ↻" button / pull-to-refresh on the live
   tab. Mirrors reels' manual `rankTrending` refresh.
2. **Idle auto-refresh** — only when the user hasn't swiped in N seconds *and* not mid-playback;
   re-rank ahead so the next swipe is fresher. Gated by the flag; conservative default off.
3. **High-signal insert** — a newly-live stream whose score beats the current #2 gets inserted near
   the top of the *ahead* queue (not above the pinned current).

**Data refresh cost:** re-fetch `live_analytics` for the ≤50 **ahead** ids via
`Future.wait(ids.map((id) => liveAnalyticsRef.doc(id).get()))` — **not** `getAll` (unavailable,
§0). Debounce (≥30s between refreshes), cache affinity per session, and skip the pinned stream's
own re-rank.

**Stability guarantees to test:** current index unchanged; a stream the user already swiped past is
never re-shown ahead; no item moves unless it clears the hysteresis threshold (no thrash on noisy
analytics ticks).

---

## 5. 5c — Feedback-loop debias

Watch-time ranking is self-reinforcing. Phase 5 mitigations, all computable from Phase 3 data +
the `ReelRankingConfig` precedents:

1. **Exposure-normalized quality (IPS-lite):** score on **rate**, not volume —
   `quality = watchSeconds / max(viewers, minViewsForConfidence)` blended toward `lowDataPrior`
   when exposure is low (direct reuse of the reels shrinkage idea). A stream with 10 viewers ×
   long watch beats 1000 viewers × 3s. Uses the `position` already logged on impressions
   (`event_tracker.dart:118`) to discount above-the-fold advantage.
2. **Exploration budget:** reserve an **ε fraction** of the ahead-queue slots for under-exposed /
   cold streams (extend `newCreatorViewFloor`/`newCreatorBoost` to live hosts). Guarantees new hosts
   can earn entry regardless of prior popularity.
3. **Exposure floor / anti-suppression:** a stream shown but not engaged is **not** hard-buried
   (mirrors *"never permanently suppressed"* `:66`); it decays but re-enters via exploration.
4. **Fatigue:** `exposure` ledger in `live_prefs` (§3.2) → a stream shown ≥K times to this user
   without a watch gets a `seenPenalty`-style downweight; prevents a single good stream hogging the
   queue.
5. **Dispersion beyond author run-length:** add **category dispersion** (don't fill the ahead-queue
   all-gaming) and host dispersion over a session, on top of `maxConsecutiveSameHost` (Phase 4).
6. **Interest drift / decay:** learned deltas decay toward the global prior over inactivity; the
   quality prior is recency-decayed so yesterday's viral room doesn't dominate forever.

```dart
// DESIGN ONLY — debiased score wrapper around the pure ranker score
double debiasedScore(LiveStreamModel s, LiveAnalytics a, LiveDebiasConfig d, ...) {
  final exposure = a.views;
  final shrink = exposure < d.minViewsForConfidence
      ? a.views / d.minViewsForConfidence : 1.0;                 // confidence
  final quality = (a.watchSeconds / math.max(exposure, 1)) * shrink
                + (1 - shrink) * d.lowDataPrior * d.globalMeanQuality; // shrink to prior
  final exposurePenalty = math.pow(1 + exposure / d.exposureSaturation, -d.exposureExp).toDouble();
  final fatigue = d.seenCount(s.id) >= d.fatigueK ? d.seenPenalty : 1.0;
  return quality * exposurePenalty * fatigue * baseLiveScore(...); // rich-get-richer damping
}
```

---

## 6. Storage + rules/index delta (the one Phase-5 rules touch)

**New collection `live_prefs/{uid}`** — actor-owned, whitelisted numeric fields only:
```
match /live_prefs/{uid} {
  allow read:  if isModerationAdmin() || request.auth.uid == uid;
  allow create, update: if request.auth.uid == uid
    && request.resource.data.uid == uid
    && request.resource.data.keys().hasOnly(['uid','updatedAt','watchDelta','likeDelta','chatDelta',
         'followDelta','shareDelta','giftDelta','followedHostBoost','watchedHostBoost',
         'categoryAffinity','exposure','samples'])
    && request.resource.data.watchDelta is number && ...   // bound ranges so a client can't self-inflate
    && request.resource.data.updatedAt == request.time;
  allow delete: if false;
}
```
- **⚠️ Default-deny trap (recorded hazard):** if any learned field is missing from `hasOnly`, the
  whole write is rejected and the learner **silently no-ops** (the Dart call-site must not swallow
  it — log). `rules-tests` must assert the **effective** rule for each field, exactly like the
  `watchSeconds` case.
- **Optional server-write fields** on `live_streams` (`qualityPrior`, `giftPoints`) are admin-only →
  **no client rule needed** (§3.3), keeping the client rules surface minimal.
- **Indexes:** `live_prefs` read by doc-id (no composite). If the exposure ledger is queried, keep it
  embedded (map) to avoid a subcollection + index.

---

## 7. Node server role (global prior) — mirrors the cleanup timer

```ts
// index.ts wiring (same shape as startLiveCleanupTimer, Phase 1) — DESIGN ONLY
const qualityPriorTimer = startLiveQualityPriorTimer();   // setInterval(...).unref()
```
Runs every ~2 min: reads `live_analytics` (admin), computes the exposure-normalized + recency-decayed
prior, writes `live_streams/{id}.qualityPrior` (admin bypasses rules). Client reads it free. This is
the Spark-safe stand-in for a server model; it can later be replaced by real ML without client
changes (the prior is just another free field).

---

## 8. Verification gates

**Static:**
- `flutter analyze lib/features/live` → 0 new; `dart analyze lib` → 0 in `lib/` (test/ ~56
  pre-existing — do not claim 0 there).
- `cd rules-tests && npm test` → **must pass with the new `live_prefs` block** and assert each learned
  field is writable (the anti-silent-noop gate). Per the recorded env note, run the emulator on
  **alternate ports** (8081/4400 are held by a concurrent session) via a temporary root `firebase.json`,
  delete it after.
- Server: `npx tsc --noEmit && npm run build && npm test` (add `live_quality_prior.test.cjs`).
- **`flutter` is flaky in this shell** (recorded) → run detached to a file and read the file.

**Unit tests (pure, no Firestore) — mirror the ReelRanker test style:**
- Learner: EMA convergence, clamp bounds, `samples < minSamples` → prior shrinkage, decay over
  inactivity.
- Debias: exposure-normalized quality beats raw volume; low-data shrink to prior; fatigue downweight;
  exploration slot reserved; category dispersion.
- Re-rank: current index pinned; already-viewed never re-shown ahead; hysteresis prevents thrash;
  high-signal insert lands below the pinned item.

**Runtime (device, post-deploy — disclose as not-device-verified until run):**
- Over several sessions, a user who watches gaming rises gaming streams (learning); after they stop,
  it drifts back (decay).
- Pull-to-refresh re-orders the *next* streams without interrupting the playing one.
- New/low-exposure hosts appear in the reserved exploration slots (bubble reduced); measure category
  dispersion + the share of impressions going to the top-10 streams over time.

---

## 9. Rollout / rollback

- Three flags, all default OFF (§2). Enable order 5c → 5b → 5a; **deploy `live_prefs` rules (by the
  user, never by the agent) before enabling 5a**.
- Each is independently reversible; 5a off → `LiveRankingConfig.defaults`; 5b off → Phase 4 frozen
  order; 5c off → raw-volume score (Phase 4).
- **No dead code:** keep the static-config path until learning is device-proven, then it becomes the
  prior fallback (not deleted — it's the cold-start path).

---

## 10. Out of scope (deferred)

- Real ML / embeddings / collaborative filtering / a model server (the seam is ready, the model isn't).
- Cross-user global model training (needs infra beyond Spark + the Node job).
- An A/B platform for weight cohorts (config is injectable; the platform is separate).
- Server-side event folding beyond the lightweight quality prior (§7).

---

## 11. Definition of done (Phase 5)

Live ranking weights are **learned client-side** into `live_prefs/{uid}` (EMA, clamped, shrunk to a
**server-computed global prior** when sparse), read at next rank through the untouched pure
`LiveRanker.score` seam; a **mid-session re-rank** refreshes only the forward queue on an explicit
gesture (current pinned, hysteresis, no thrash); **feedback-loop debias** applies exposure-normalized
quality + exploration budget + fatigue + dispersion; all behind three default-OFF flags; `live_prefs`
rules whitelisted + `rules-tests` assert each field (anti-silent-noop); all static gates green;
device-verified learning/decay, non-interrupting refresh, and reduced bubble. No Cloud Functions, no
agent `firebase deploy`.

---

## 12. Changed-file surface (for the eventual report)

- `lib/features/live/repositories/live_ranker.dart` (edit — `buildLiveConfig` seam + `LiveDebiasConfig`;
  `score` body unchanged).
- `lib/features/live/repositories/live_learner.dart` (new — pure EMA learner + test).
- `lib/features/live/repositories/live_debias.dart` (new — pure debias math + test).
- `lib/features/live/providers/live_stream_providers.dart` (edit — `livePrefsProvider`, refresh fetch via
  `Future.wait`+`get`).
- `lib/features/live/screens/live_streams_screen.dart` (edit — `rerankAhead` on the refresh gesture).
- `lib/features/live/services/live_reward_service.dart` (new — reward computation from Phase 3 events).
- `server/src/live/quality_prior.ts` (new) + `index.ts` (mount timer, admin write `qualityPrior`).
- `firestore.rules` (edit — `live_prefs` block) + `rules-tests/` (new cases).
- `lib/core/config/app_constants.dart` (edit — three flags).

---

## 13. Honest caveats

1. **Client learning is gameable/noisy** — a user can inflate their own prefs (self-harm only, since
   prefs are actor-owned and only reorder *their* feed); the global prior is server-side so popularity
   isn't client-inflatable. Per-user data is sparse → always gated to the prior by `samples`/
   `minViewsForConfidence`.
2. **Re-rank can jank** if hysteresis is too low or refresh too frequent → conservative defaults,
   explicit-gesture-first, debounce, and a device check that the playing stream never moves.
3. **Debias reduces, not removes, the loop** — full removal needs off-policy learning / a real model
   (out of scope); this is the honest ceiling on Spark.
4. **Rules silent-kill is the top implementation risk** — the `live_prefs` `hasOnly` must list every
   learned field and `rules-tests` must prove it, or learning looks "shipped" but writes nothing
   (the recorded `watchSeconds` failure mode).
5. **No `getAll`** — every batched read here and in Phase 4 uses `Future.wait`+`get()`; a `getAll`
   call will not compile/run on the installed cloud_firestore.
6. **Concurrency-hot files** (`firestore.rules`, live/reels screens) + heavy parallel churn → re-read
   the exact region and isolate hunks immediately before any edit; curate the rules file for the
   user's deploy.
