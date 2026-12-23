# POSTGRAM — AI-POWERED REELS FEED & RECOMMENDATION ENGINE

> Spec: "COMPLETE AI-POWERED REELS FEED & VIDEO RECOMMENDATION ENGINE".
> Mode: implementation + read-only audit. Claims carry `file:line`.
> Architecture: **client-side Flutter + Firestore**. `postgram-51dc3` is on the
> **Spark (free) plan → Cloud Functions are NOT deployable**, so spec §8's
> "Cloud Functions for ranking" is implemented client-side (same decision as the
> home feed, `FEED_RANKING_AUDIT.md`). No Functions-only dead code is written.

---

## 0. STATUS TABLE (this pass)

| Spec section | Before | Now |
|---|---|---|
| §2 Three feeds (For You / Following / Trending) | 2 tabs, Trending = "newest" | **3 tabs**, Trending = velocity-ranked |
| §3 Configurable weighted signals | hardcoded inline `_engagementScore` | **`ReelRanker` + `ReelRankingConfig`** (spec weights) |
| §5 Cold-start (new user/video/creator) | none | **low-data prior + new-creator floor** |
| §6 Diversity re-rank | none | **max-consecutive-same-creator** |
| §4/§6 Negative feedback / skip / replay | remove-from-list only | ranker supports it; **persistence BLOCKED by rules gap** (see §2) |
| §11 ML migration path | inline | **pure engine, swap `ReelRanker.score`** |

Verification: `flutter analyze` on all touched files → **No issues found**;
`flutter test test/reel_ranker_test.dart` → **15/15 passed**.

---

## 1. WHAT WAS BUILT (Phase A + B — client-side, LIVE, no deploy)

### 1.1 `lib/features/reels/repositories/reel_ranker.dart` (new, pure)
- `ReelRankingConfig` — the spec's normalised weights as one tunable source:
  watch 0.30 · completion 0.20 · interest 0.15 · shares 0.10 · engagement 0.10 ·
  replay 0.10 · freshness 0.05 (`weightSum == 1.0`). Plus creator-relationship
  boosts, new-creator discovery floor, skip/seen penalties, exploration jitter,
  diversity run-length.
- `ReelRankContext` — plain-data affinity + negative-feedback + behavioural
  signals (followed / engaged creators, interest hashtags, seen, not-interested,
  replays, skips). Keeps the engine free of Firestore → unit-testable + later
  swappable for a model call (spec §11).
- `ReelRanker.score/rank/diversify` — weighted normalised signals with a
  **small-sample confidence blend** (`minViewsForConfidence` → `lowDataPrior`) so
  tiny-sample noise can't dominate but thin reels are never permanently
  suppressed (spec §5). Hard-excludes not-interested; demotes seen/skipped.
- `ReelRanker.trendScore/rankTrending` + `ReelTrendingConfig` — velocity =
  (engagement-rate + completion) / age^gravity, log-damped volume, so "rapidly
  growing" beats merely old-viral (spec §2 Trending).

### 1.2 `lib/features/reels/providers/reel_providers.dart`
- Deleted the inline `_engagementScore` / `_rankForYou`; For You now calls
  `ReelRanker.rank` with a context built from cached affinity.
- `_fetchFirst`/`_loadMorePage` fetch followed-creators + interest hashtags in
  parallel (no extra serial round-trips) and handle the new `trending` mode.
- `removeReel` (Not interested) now records the id for the session so the
  ranker excludes it across pagination, not just the current view.

### 1.3 `lib/features/reels/repositories/reel_repository.dart`
- `getFollowedCreatorIds()` and `getInterestHashtags()` (reads
  `users/{uid}.interests` + `feed_preferences/{uid}.selectedTopics`).

### 1.4 `lib/features/reels/screens/reels_feed_screen.dart`
- Added the **Trending** tab (`Following | For You | Trending`).

### 1.5 `test/reel_ranker_test.dart` (new) — 15 tests
weights-sum, completion dominance, followed boost, new-creator floor,
not-interested exclusion (reel + hashtag), skip/seen penalties, replay boost,
interest match, cold-start eligibility, rank sort, diversity run-length,
trend velocity vs old-viral, fastest-growing-first.

---

## 2. CRITICAL FINDING — watch-time signals are silently DEAD (rules gap)

The spec makes watch duration + completion **50% of the ranking weight** (§3).
Both writes that feed those signals are currently **rejected by Firestore
default-deny rules**, and both call-sites swallow the error:

1. `reels/{reelId}` update — `firestore.rules:3033-3046` whitelists non-author
   counter updates to **only** `['likes','comments','views','saves','shares','updatedAt']`.
   `watchSeconds` is **not** in that list → `recordWatchTime`'s
   `update({'watchSeconds': increment})` (`reel_repository.dart:144-146`) is
   **denied** for every viewer.
2. `users/{uid}/reel_engagements/{reelId}` — **no match block exists anywhere**
   in `firestore.rules` (0 occurrences). The per-user write
   (`reel_repository.dart:148-158`) and the read `getEngagedCreatorIds`
   (`:169-175`) are both **denied**.

Consequence: `ReelModel.watchSeconds` is effectively always 0 at runtime → the
completion/watch-duration signals collapse to the low-data prior, and
`engagedCreators` affinity is always empty. This predates this pass (the old
inline scorer had the same dead inputs) — it is a **real, verified** issue, not a
regression. It is exactly the "works statically, silently fails live" class.

---

## 3. REMAINING (gated)

- **Phase C — reel event tracking** (spec §4): wire `reel_impression`,
  `reel_view_start`, `reel_watch_duration`, `reel_completion`, `reel_replay`
  (vs auto-loop), `reel_skip`, `reel_not_interested`, `reel_profile_visit` via
  the existing `lib/core/analytics/event_tracker.dart` + persist per-user
  replay/skip/not-interested on `reel_engagements` so the ranker's inputs fill.
  UI hooks touch `reels_feed_screen.dart` (concurrency-hot).
- **Phase D — rules + indexes DRAFT (NOT deployed)**: add
  `users/{userId}/reel_engagements/{reelId}` owner-only read/write; add
  `watchSeconds` to the reels counter whitelist; optional
  `reel_negative_feedback`; emulator tests proving a viewer CAN record watch
  time and CANNOT forge counters. **Deploy needs your explicit approval**
  (`firebase deploy --only firestore:rules,firestore:indexes` on `postgram-51dc3`).
- **Phase E — reels analytics dashboard** (spec §10): real Firestore reads
  (impressions, unique reach, avg watch, completion, replay/skip rate, emerging
  creators, playback errors), date/creator/video filters, charts.

---

## 4. DEPLOY / HONESTY NOTES
- Phase A + B are **live client code** (no infra) and **verified** (analyze +
  unit tests). They improve ranking using the signals that DO persist today
  (likes/comments/shares/saves/views + freshness + followed/interest reads).
- Phase A + B **cannot** make watch-time signals work until the §2 rules gap is
  fixed (Phase D deploy). Until then completion/watch inputs stay at prior.
- Nothing was deployed to production this pass. No fabricated data. No existing
  feature deleted.

---

## 5. PHASE C + D — DELIVERED (2026-12-23, rules NOT deployed)

### 5.1 Client (LIVE code, no deploy)
- **`lib/core/analytics/event_tracker.dart`** — added reel event types
  (`completion`, `replay`, `skip`, `watch_duration`) to the allowlist + reel
  helpers (`reelImpression`/`reelViewStart`/`reelWatchDuration`/`reelCompletion`/
  `reelReplay`/`reelSkip`/`reelNotInterested`/`reelProfileVisit`). Reel events
  fold into a new **`reel_analytics/{reelId}`** durable aggregate (separate from
  `post_analytics`), incl. atomic `watchSeconds` increment. Home-feed path
  unchanged.
- **`reel_repository.dart`** — `recordReplay`, `recordSkip`, `markNotInterested`,
  `getReelEngagementSignals()` (+ `ReelEngagementSignals` model). Persists
  replays/skips/not-interested to owner-only `users/{uid}/reel_engagements`.
- **`reel_providers.dart`** — For You now loads `getReelEngagementSignals()` and
  feeds replays/skips/not-interested into `ReelRankContext`; added pass-throughs
  `trackImpression/trackViewStart/trackReplay/trackSkip/trackProfileVisit`;
  `removeReel(ReelModel)` now persists + logs the event.
- **`reels_feed_screen.dart`** — wired: impression + view-start on active reel,
  watch-duration + completion + early-skip on watch flush, intentional replay on
  resume-at-end (distinct from auto-loop / auto-advance), profile-visit on
  creator tap.

---

## Phase E — Reels admin analytics dashboard (spec §10) — DRAFT, no deploy

New route **`/admin/reels-analytics`** → `ReelsAnalyticsScreen`, admin-gated on
the `admin` token claim (mirrors `ModerationCenterScreen`). Reads the real
analytics sources the Phase A–D work now writes.

- **`repositories/reels_analytics_repository.dart`** (new) — pure Firestore read
  layer, joins four collections:
  - `reels` (content + counters) — creator + date filters run **server-side** on
    the existing `reels(creatorId ASC, createdAt DESC)` index; a direct video-id
    is fetched by doc; free-text title/caption filter is applied over the page.
  - `reel_analytics/{reelId}` — durable per-reel counters, batch-joined via
    `Future.wait` of `get()` (this cloud_firestore build has no `getAll`).
  - `feed_rollups/{YYYY-MM-DD}` — daily rollups read by enumerated day-id docs.
  - `events` — recent reel events using the existing `events(type ASC, ts DESC)`
    index (reel-only types, `contentType=='reel'` re-checked client-side).
  - Models: `ReelAnalyticsRow` (derived CTR / completion / skip / engagement /
    avg-watch / watch-depth), `FeedRollupDay` (empty-rate / avg-latency /
    avg-position), `ReelEventItem`, `ReelsTotals`, `ReelsAnalyticsSnapshot`
    (+ `truncated` flag at `pageLimit=200`). Throws on error (never silent-empty).
- **`screens/reels_analytics_screen.dart`** (new) — self-contained admin
  dashboard: filter bar (7/30/90/All + creator UID + video id/title), overview
  metric grid, daily feed-rollup table, per-reel performance `DataTable`, recent
  reel-events stream; loading / error / access-denied / empty states; flat
  palette matching the existing admin screens.
- **`core/network/app_router.dart`** — import + `GoRoute('/admin/reels-analytics')`.
- **`features/settings/screens/settings_screen.dart`** — in-app entry point: an
  "Reels Analytics" `NavRow` shown only when the signed-in account carries the
  `admin` token claim (`_checkAdmin()` via `getIdTokenResult`, same check the
  dashboard enforces), navigating to `/admin/reels-analytics`. A sibling
  "Moderation Center" `NavRow` (same `_isAdmin` gate) navigates to the existing
  `/admin/moderation` route.

**Verification (real output):** `flutter analyze` on the 3 touched files →
**No issues found** (after fixing: `getAll`→`Future.wait`, a
`DocumentSnapshot`/`QueryDocumentSnapshot` variance, a nullable `.data()`, and
const/deprecation infos).

**Read-side rules note:** all four collections are admin-readable
(`isModerationAdmin()` = `token.admin == true`), which the screen enforces
client-side; no rules change was needed for Phase E. The dashboard only becomes
useful once the **Phase D rules are deployed** (so `reel_analytics` actually
receives watch/completion/replay/skip writes) — until then it still renders the
counters that DO persist (likes/comments/shares/saves/views + feed_rollups).


### 5.2 Rules + indexes — DRAFT (working tree, NOT deployed)
`firestore.rules`:
- `reels/{reelId}` non-author counter whitelist **+ `watchSeconds` + `replays`**
  (fixes the §2 dead-signal finding).
- new `match /users/{userId}/reel_engagements/{reelId}` — **owner-only** read/write.
- `events` type allowlist **+ completion/replay/skip/watch_duration**.
- new `match /reel_analytics/{reelId}` — creator/admin read, increment-only write.

### 5.3 Verification (actual output)
- `flutter analyze` on the 5 touched Dart files → **No issues found**.
- `flutter test test/reel_ranker_test.dart` → **15/15 passed**.
- `firebase emulators:exec --only firestore --project demo-postgram
  "node rules-tests/reel_events.rules.test.mjs"` → **10/10 passed**
  (viewer CAN record watchSeconds/replays; CANNOT change non-counter fields;
  reel_engagements owner-only; not-interested persisted owner-only; reel event
  types writable; reel_analytics increment allowed, unknown field rejected,
  creator/admin read). New file `rules-tests/reel_events.rules.test.mjs`.

### 5.4 DEPLOY STATUS (honest)
The rules changes are **local only**. Until you approve and run
`firebase deploy --only firestore:rules,firestore:indexes` on `postgram-51dc3`,
the reel watch-time / engagement writes are still rejected at runtime
(default-deny) — so Phase C tracking is **code-complete, not yet live**. The
§2 finding is fixed **in code + rules draft + proven by emulator**, pending your
deploy.

## 6. STILL REMAINING
- **Phase E** — reels admin analytics dashboard (spec §10) reading
  `reel_analytics` / `events` / `feed_rollups` with date/creator/video filters.
