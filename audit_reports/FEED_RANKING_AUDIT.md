# FEED RANKING & DATA ANALYTICS — AUDIT + DESIGN (Steps 1–4)

> Mode: READ-ONLY audit. No source file modified. All claims carry `file:line`.
> Derived 2026-12-23 against the current tree. Spec: "COMPLETE INTELLIGENT FEED
> RANKING & DATA ANALYTICS IMPLEMENTATION".
> Architecture decision (user had no preference → recommended chosen):
> **client-side Flutter + Firestore**, because `postgram-51dc3` is on the **Spark
> (free) plan → Cloud Functions are NOT deployable**. Anything Functions-based
> would be code-complete-only (dead), violating the no-dead-code rule.

---

## 0. HEADLINE

Most of the spec's ranking core **already exists and works today**. The real work
is **gap-closing**, not a greenfield build. Building a new engine would duplicate
and risk breaking working features — which the spec itself forbids (§1).

| Spec section | State |
|---|---|
| §2 Ranking engine (hybrid rule+weighted) | **~70% DONE** — `FeedRanker` exists |
| §3 Event tracking (impressions/views/…) | **~35% DONE** — reels+stories+engagement real; impressions/not-interested absent |
| §4 Analytics dashboard | **~55% DONE** — creator/channel/live/shop REAL; **feed/ranking analytics ABSENT** |
| §5 Home feed 3 modes | **2/3 DONE** — For You + Following exist; **Favorites ABSENT** |
| §6 Future-ready modular arch | **DONE** — ranker is pure/UI-free |
| §7 Security & integrity | **MOSTLY DONE + 1 real hole** (see §Sec-Hole) |
| §8 Performance | **DONE** — cursor pagination, hydration cache, indexed queries |

---

## 1. WHAT EXISTS (reusable — do NOT rebuild)

### 1.1 Ranking core
- `lib/features/feed/repositories/feed_ranker.dart` — pure engine:
  - engagement weights (like 1 / comment 3 / share 5 / save 4 / love 2) `:57-61`
  - exponential recency decay, 12h half-life `:53,93`
  - affinity: `followingBoost 1.6` `:64`, hashtag overlap boost `:65-66,102-114`
  - content-type (video) affinity `:117-120`, quality bonuses `:123-125`
  - exploration jitter `:70,128`, reel interleave at 0.25 density `:73,151-183`
- Wired in `feed_repository.dart:132-199` (`getForYouPosts`): parallel candidate
  pools (posts + reels + following set), rank, interleave, hydrate.

### 1.2 Feed modes (`feed_repository.dart`)
- For You `:132` · Following (chronological) `:238` · Latest `:90` · Saved `:760`
  · Group `:334` · Filtered (server-side hashtag/author/date) `:375`.
- Pagination: cursor cache `_cursorCache` `:63-87`; hydration cache TTL 2min `:26,466`.

### 1.3 Engagement writes (all atomic transactions, all REAL)
- likes/loves/reposts/saves `feed_repository.dart:570-847` (+ dup path
  `post_repository.dart:383-448`), comments `comment_repository.dart:22-61`,
  follows `follow_repository.dart:81-727`.

### 1.4 Behavioral signals already captured (REAL)
- Reel watch-time: `reel_views` dedup/day + `users/{uid}/reel_engagements`
  `watchSeconds` + `reels/{id}.watchSeconds` — `reel_repository.dart:135-162,818`.
- Story viewers: `stories/{id}.viewerUids` `stories_repository.dart:474-486`;
  highlights `views` subcollection `story_highlight_repository.dart:260`.
- Interest profile: `users/{uid}.interests` (onboarding) `select_interests_screen.dart:256`;
  `users/{uid}/feed_preferences` → `engagedHashtags` at runtime
  `feed_preferences_repository.dart:43-55`, `feed_provider.dart:322,366-380`.

### 1.5 Analytics screens (REAL Firestore reads, not mock)
- Creator `/creator/analytics` `creator_screens.dart:808-956` ← `creator_stats/lifetime`.
- Channel `/channel/:id/analytics` `channel_management.dart:492-556`.
- Live summary, post insights, shop daily analytics — all Firestore-backed.

### 1.6 Security & indexes
- `firestore.rules`: posts block `:1005-1073`; followers/following `:593-631`;
  users/{uid}/{likes,loves,reposts,bookmarks} `:635-727`. Admin via
  `request.auth.token.admin==true` `:19-22` + channel/group `adminUids` +
  community roles `:1946-1968`.
- `firestore.indexes.json`: **74 composite indexes; all 4 feed-query indexes exist**
  (audience+createdAt `:592`, audience+allowedViewerUids+createdAt `:490`,
  authorUid+audience+createdAt `:666`, audience+hashtags+createdAt `:648`).

---

## 2. GAPS vs SPEC (prioritized real issues)

### P1 — Feed/Ranking analytics dashboard (spec §4) — ABSENT
No aggregation of: feed requests, candidates generated/filtered, ranking scores,
CTR, avg position, following-vs-recommended distribution, feed latency, empty-feed
frequency, cold-start performance, recommendation diversity. None of these are
recorded anywhere. → This is the single biggest missing piece.

### P1 — Event tracking completeness (spec §3) — ~35%
ABSENT: **post impressions** (no per-viewer impression doc; `viewsCount` has no
dedup `post_repository.dart:581`), **meaningful-view threshold**, **post open**,
**not-interested**, **hide-post**, **profile-visit counter** (field read by creator
repo but never written), **search-interaction events**, **report-as-ranked-signal**.
No generic `events` collection. Firebase Analytics `enableAnalytics=false`
`constants.dart:74`, zero custom `logEvent`.

### P1 — Favorites feed mode (spec §5.3) — ABSENT
No "priority accounts" mode. `users/{uid}/favorites` not written, no rules, no repo
method, no tab.

### P2 — Configurable ranking weights (spec §2) — PARTIAL
Weights are hardcoded `static const` in `feed_ranker.dart:53-73`. Spec wants a
configurable weight set (so tuning doesn't require code edits across the app).

### P2 — Cold-start tiers (spec §2) — PARTIAL
Only jitter/exploration exists. No explicit handling for new user (no affinity),
new creator (no exposure floor), new post (no prior engagement), or thin topics.
New-creator discovery is not boosted → popularity bias remains.

### P2 — Diversity re-ranking (spec §5) — PARTIAL
Reel interleave exists, but no author/topic **spread** (same author can occupy
consecutive slots). No per-page dedup of repeated creators.

### P2 — Negative-feedback filtering (spec §5, §3) — PARTIAL
Mute/snooze filtered `feed_repository.dart:556-557`, but "not interested"/"hide"
signals neither captured nor applied to ranking.

### Sec-Hole — Counter write is unauthenticated-by-author (spec §7)
`onlyPostCountersChanged()` (`firestore.rules:548-567`) lets **any authenticated
user** update any post's `likesCount`/`viewsCount`/etc. to **any value** — no
bounds, no monotonicity, no actor check. This is the ranking-manipulation /
fake-engagement vector the spec explicitly asks to protect against (§7). Fix ships
as a later rules version (forward-only) + a draft test.

---

## 3. PROPOSED DATA MODEL (client-side, Spark-compatible)

All new writes are **client SDK writes + read-time aggregation** (no Functions).
Names follow existing conventions (`users/{uid}/<sub>`, top-level aggregates).

### 3.1 Event log (append, sampled, TTL-pruned)
```
events/{eventId}  (or users/{uid}/events/{eventId} for owner-only privacy)
  type: "impression"|"view"|"open"|"like"|"unlike"|"comment"|"share"|"repost"
       |"save"|"unsave"|"follow"|"unfollow"|"profile_visit"|"watch"
       |"reel_swipe"|"search"|"not_interested"|"hide"|"report"
  actor: uid | targetId | contentType | ts (serverTimestamp)
  sessionId | context: {feedMode, position, source}   // no PII beyond ids
```
- **Dedup key** for impressions: `users/{uid}/impressions/{postId}` =
  `{seenAt, firstSeen}` — write once per post per session (mirrors `reel_views`
  day-dedup `reel_repository.dart:818`). Prevents double-count (§3).
- **Batching**: client accumulates and flushes via a `WriteBatch` (≤500) every N
  events / on app pause. No per-impression single write.
- **Retention**: periodic client-side sweep deletes `events` older than 90d
  (Spark has no scheduled Functions; documented limitation).

### 3.2 Aggregates (increment, sharded)
```
post_analytics/{postId}   impressions, uniqueReach, opens, ctr, avgPosition
feed_rollups/{yyyymmdd}/  feedRequests, candidatesGen, candidatesFiltered,
  emptyFeedCount, sumLatencyMs, followingShare, recommendedShare  (shard by hour)
user_interest_scores/{uid}  topic → weighted score (implicit, from likes/watch/notint)
```
Counters use `FieldValue.increment` (atomic, no read needed) — same pattern as
`creator_stats/lifetime` `creator_stats_ledger.dart:12-25`.

### 3.3 Favorites
```
users/{uid}/favorites/{favUid} = { addedAt }   // owner-only, mirrors `following`
```
Feed mode: `getFavoritePosts()` = Following query restricted to favorite authors,
chronological (spec: Favorites = priority from selected accounts).

---

## 4. PROPOSED RULES (drafts — deploy needs your explicit approval)

New match blocks (forward-only, appended to `firestore.rules`):
- `events`, `users/{uid}/events`, `users/{uid}/impressions`:
  create if `actor==auth.uid` (or owner); **read: owner or admin token only**
  (§7 — users never see another user's behavioral data).
- `post_analytics/{postId}`: read if post is viewable (`canViewPost`) or author or
  admin; **write: `increment`-only via a diff whitelist** (no arbitrary set).
- `feed_rollups`, `user_interest_scores/{uid}`: read admin-only; write owner/admin.
- `users/{uid}/favorites`: `isOwner(userId)` (copy `following:623-631`).
- **Sec-Hole fix**: tighten `onlyPostCountersChanged()` to require the changed
  counter equals `resource.data.<c> + 1/-1` (monotonic ±1) OR gate counter-only
  updates behind author/admin, so a random authed user can't inflate likes/views.

New indexes (append to `firestore.indexes.json`): `events` actor+ts; `impressions`
uid+postId; `favorites` none (subcollection doc-id query). Rollups use doc-id path
(no composite). Total additions ≈ 2–3.

---

## 5. SPARK / FREE-TIER LIMITS (honest)
- **No Cloud Functions** → no server-side ranking, no scheduled aggregation, no
  server rate-limit, no auto TTL. Mitigations: client `FieldValue.increment`
  aggregates, client batch flush + on-open prune, read-time rollups.
- **No server ML** → ranking stays rule-based (spec §2 explicitly wants this now;
  ML migration path = swap `FeedRanker.score` for a model call later, no rewrite).
- Large-scale candidate generation (millions of posts) genuinely needs a ranking
  service; the current model scores a `limit*2` window. That is acceptable for
  today's scale and is the documented future migration path (§6 of spec).

---

## 6. PHASED IMPLEMENTATION PLAN (each phase gated by `flutter analyze`)

- **Phase 1 (client, reversible, no deploy)** — ranking polish:
  configurable `FeedRankingConfig` (weights from one source), Favorites mode,
  cold-start tiers, author/topic diversity re-rank, not-interested filter hook.
  Unit tests colocated. → LIVE immediately, zero infra.
- **Phase 2 (client writes + rules DRAFT)** — event tracking: `EventTracker`
  service (batch + dedup), impression/view/open/not-interested/hide/profile-visit
  call-sites, rules + index drafts in `rules-tests/`. Code LIVE; rules **not
  deployed** until you approve.
- **Phase 3 (client aggregation + dashboard)** — `post_analytics`/`feed_rollups`
  increments + in-app **Feed & Ranking Analytics** admin screen reading real data.
- **Phase 4 (security)** — Sec-Hole rules fix + emulator test proving a random
  authed user can't inflate counters; admin-gated analytics access.
- **Phase 5 (test + docs)** — journeys, ranking correctness, deploy & ML-migration
  doc. Final implementation report.

---

## 7. WHAT I NEED FROM YOU
Phase 1 is safe/reversible and needs no approval → I can start now.
Phases 2–4 touch Firestore rules/indexes (production `postgram-51dc3`) → I will
write them as **drafts + emulator tests only** and **will not deploy** without
your explicit go-ahead (per your standing rule).

---

## 8. PHASE 2 — DELIVERED (2026-12-23, NOT deployed)

Event-tracking service implemented + wired; rules + indexes written as
**working-tree drafts** and **proven with the local emulator**. Zero production
writes.

### Changed / added files
- **`lib/core/analytics/event_tracker.dart`** (new) — `EventTracker` +
  `eventTrackerProvider` + `FeedEventType` allowlist. Batched `WriteBatch`
  flush (`batchLimit` 40), per-session impression dedup, privacy field whitelist,
  atomic `post_analytics` increments, failures logged (not swallowed).
- **`lib/features/feed/providers/feed_provider.dart`** — notifier now injects the
  tracker and records a served-impression per post on `loadInitial` / `loadMore`
  (position + feedMode). First LIVE producer.
- **`firestore.rules`** (draft, appended) — `match /events/{eventId}` (own-write
  only, admin-only read, append-only) + `match /post_analytics/{postId}`
  (author/admin read, counter-field-whitelist write). Forward-only.
- **`firestore.indexes.json`** (draft) — 2 `events` composite indexes
  (actor+ts, type+ts) for the Phase-3 dashboard queries.
- **`rules-tests/feed_events.rules.test.mjs`** (new) — 10 emulator tests.

### Verification (actual output)
- `flutter analyze` on event_tracker.dart + feed_provider.dart + feed_ranker.dart
  → **No issues found!**
- `firebase emulators:exec --only firestore --project demo-postgram` (local):
  - new `feed_events.rules.test.mjs` → **10/10 passed**
  - existing `firestore.rules.test.mjs` → **exit 0 (no regression)**
- `firestore.indexes.json` → valid JSON.

### Remaining Phase 2b (needs UI hooks, not yet wired)
Other event types (`view`, `open`, `profile_visit`, `search`, `not_interested`,
`hide`) are supported by the service + rules but have no call-site yet; they get
wired alongside the analytics dashboard. Impression tracking is live now.

### DEPLOY STATUS
`firestore.rules` + `firestore.indexes.json` changes are **local only**. Until you
approve and run `firebase deploy --only firestore:rules,firestore:indexes` on
`postgram-51dc3`, the event writes will be rejected at runtime (default-deny) —
so the service is **code-complete, not yet live**.

---

## 9. PHASE 3 — DELIVERED (2026-12-23, NOT deployed)

Analytics aggregation + in-app Feed/Ranking dashboard reading **real** Firestore
data. No production deploy.

### Changed / added files
- **`lib/core/analytics/event_tracker.dart`** — added daily rollup aggregation:
  `recordFeedRequest()` (requests / candidates / filtered / empty / latency) and
  a single `feed_rollups/{YYYY-MM-DD}` increment folded into every batch `flush()`
  (impressions / opens / negative counts / sumPosition / positionCount). Chosen
  over scanning `events` so the dashboard reads ≤14 docs (spec §8).
- **`lib/features/feed/providers/feed_provider.dart`** — measures feed generation
  latency + candidate/filtered counts and reports them per page load.
- **`lib/features/feed/repositories/feed_analytics_repository.dart`** (new) —
  `FeedAnalyticsRepository` + `feedAnalyticsProvider`. Admin-gated reads of
  `feed_rollups`, top `post_analytics` (enriched with real post caption/author),
  and `users`/`posts` count aggregates. Unavailable metrics return null
  ("Not tracked"), never a fabricated 0.
- **`lib/features/feed/screens/feed_analytics_screen.dart`** (new) —
  `FeedAnalyticsScreen`: feed-performance cards, ranking funnel, users/content,
  daily table, most-recommended list, explicit "not tracked" notes.
- **`lib/core/network/app_router.dart`** — route `/feed-analytics`.
- **`firestore.rules`** (draft) — `match /feed_rollups/{dayId}` (authed
  increment-only write, admin-only read, no delete).
- **`rules-tests/feed_events.rules.test.mjs`** — +4 tests (11–14) for rollups.

### Verification (actual output)
- `flutter analyze` on all 5 changed lib files → **No issues found!**
- emulator `feed_events.rules.test.mjs` → **14/14 passed** (incl. new rollup rules).

### Metrics now real vs still not tracked
- **Real (once rules deployed + events flow):** feed requests, candidates
  generated/filtered, empty-feed rate, feed latency, impressions, opens, CTR,
  average position, negative-feedback rate, most-recommended content, total/new
  users & posts.
- **Not tracked yet (shown as "Not tracked"):** following-vs-recommended split,
  per-user interest distribution, new-creator exposure — need the Phase-2b event
  producers (open / profile_visit / search / not_interested) wired to UI hooks.

### DEPLOY STATUS
Phase 3 rules/indexes remain **local drafts**. The dashboard compiles and is
routable now, but shows "Not tracked"/empty until the Phase-2/3 rules are deployed
and events are flowing. No production write performed.

---

## 10. PHASE 2b — DELIVERED (2026-12-23, NOT deployed)

Wired the remaining event producers to real UI hooks so the "Not tracked"
metrics get data. Rules/indexes are drafts; no production deploy.

### Changed / added files
- **`lib/core/analytics/event_tracker.dart`** — added `logAndFlush()` (one-shot
  event + background flush) for non-Riverpod-safe call-sites.
- **`lib/features/posts/screens/post_detail_screen.dart`** — logs an **open**
  event when viewing another user's post (initState, alongside the existing
  view counter). Feeds CTR.
- **`lib/features/profiles/screens/profile_screen.dart`** — logs a **profile_visit**
  event (post-frame, self-visits excluded).
- **`lib/features/search/providers/search_provider.dart`** — `SearchNotifier`
  now takes the tracker and logs a **search** event (normalized query + filter).
- **`lib/features/feed/repositories/feed_repository.dart`** — added
  `markNotInterested()` + `hidePost()` (owner-only writes) and extended
  `_hydrateUserActions`/`_applyUserActions` to read `not_interested` +
  `hidden_posts` and **filter those posts out of every feed mode** (reuses the
  existing hydration cache).
- **`lib/features/posts/widgets/post_menu_bottom_sheet.dart`** — added
  "Not interested" + "Hide post" menu items (non-own posts) + callbacks.
- **`lib/features/feed/screens/latest_feed_screen.dart`** — `_notInterested()` /
  `_hidePost()` handlers wired into `_showPostMenu`; each writes the store,
  logs the event, and refreshes the feed.
- **`firestore.rules`** (draft) — `match /users/{userId}/not_interested/{postId}`
  and `.../hidden_posts/{postId}`, both owner-only.
- **`rules-tests/feed_events.rules.test.mjs`** — +2 tests (15–16).

### Verification (actual output)
- `flutter analyze` on all 7 changed Dart files → **No issues found!**
- emulator `feed_events.rules.test.mjs` → **16/16 passed**.

### Event producers now wired
impression (Phase 2) · **open · profile_visit · search · not_interested · hide**
(Phase 2b). `view` is supported by the service + rules but has no distinct
call-site yet (post_detail uses `open`); no separate producer needed today.

### Metrics that now have a real source (post-deploy)
CTR (opens/impressions), negative-feedback rate (not_interested+hidden),
average position, most-recommended content. The dashboard's
"following-vs-recommended" and "interest-distribution" notes stay "Not tracked"
until those rollups are added.

### DEPLOY STATUS
All Phase-2b rules are **local drafts**. The producers run live in the app but
their Firestore writes are default-deny until you approve deploying rules to
`postgram-51dc3`. No production write performed.

---

## 11. PHASE 4 — DELIVERED (2026-12-23, NOT deployed)

Closed the **Sec-Hole** (§2 / §7): `onlyPostCountersChanged()` previously let any
authenticated user set any post's `likesCount`/`viewsCount`/etc. to any value with
no bounds and no actor check — the ranking-manipulation / fake-engagement vector.

### The fix (`firestore.rules`, forward-only)
`onlyPostCountersChanged()` now requires, for a non-author counter-only update:
1. **±1 delta** per numeric counter (`postCounterDelta`) — no single-request jump.
2. **Actor-only membership flip** (`postActorFlipped`) — a user can only toggle
   THEIR OWN uid in `likedByUids`/`lovedByUids`/`repostedByUids`, never add or
   remove someone else's.
3. **Count↔array pairing** — `likesCount` may change only together with
   `likedByUids` (same for love/repost), so a count can never be inflated
   independently of real memberships (this is what closed the ±1-loop gap the
   first draft still allowed).

The author branch (`authorUid == request.auth.uid`) is unchanged, so owners can
still edit their own content.

### No regression to app writers (verified against code)
Every reaction writer changes count + array together, so the pairing holds:
- `feed_repository.likePost` `:606-609`, `lovePost` `:664-668`, `repostPost`
  `:729-732`.
- `post_repository.toggleLike` `:401-414` (likesCount + likedByUids + updatedAt).
- `savePost` (saveCount only), `addComment` (commentsCount only), `incrementView`
  (viewsCount only) have no paired array → unaffected.

### Changed / added files
- **`firestore.rules`** (draft) — hardened `onlyPostCountersChanged()` + two new
  helper functions `postCounterDelta`, `postActorFlipped`.
- **`rules-tests/counter_manipulation.rules.test.mjs`** (new) — 10 tests.

### Verification (actual output)
- emulator `counter_manipulation.rules.test.mjs` → **10/10 passed** (the full
  rules file parses cleanly — it is loaded by every emulator run this session).
- Confirmed the whole file still loads via the passing feed-event suite too.

### Residual (documented, out of scope)
- The `communities/{id}/posts` block has its own looser counter-only rule
  (`likedBy`/`likeCount`) — not the ranking-critical main `posts` collection; left
  unchanged to avoid scope creep. Flagged for a follow-up if desired.
- With no Cloud Functions on Spark, per-request ±1 is the strongest client-side
  bound; true rate-limiting (many small writes) needs server compute later.

### DEPLOY STATUS
Local draft only. Deploying this rules change to `postgram-51dc3` requires your
explicit approval — it tightens existing update permissions and must be rolled out
deliberately.

---

## 12. PHASE 5 — DELIVERED (2026-12-23, NOT deployed)

Test pass (journey / security / performance) + deployment & ML-migration docs.
No production write.

### Added files
- **`test/feed_analytics_test.dart`** (new) — 5 tests: analytics snapshot derived
  metrics (CTR, avg position, negative-feedback rate, empty-feed rate, candidate
  filter rate) + the "not tracked (null) vs real 0" distinction, and TopContent CTR.
- **`test/feed_ranking_perf_test.dart`** (new) — 3 tests: correctness-under-load
  (rank+diversify preserves the full 1500-item set; diversity invariant holds at
  1200 items across 4 authors; reel interleave never drops items). Labeled a
  functional guard, NOT a device latency benchmark.
- **`rules-tests/feed_events.rules.test.mjs`** — +2 security tests (17–18):
  open/search/profile_visit types writable by actor; stranger cannot read another
  user's behavioral events.
- **`docs/FEED_RANKING_DEPLOYMENT.md`** (new) — runbook: what to deploy, pre-deploy
  gate, dry-run, deploy order (indexes first), post-deploy smoke, rollback, admin
  claim setup, Spark retention limits, residual items.
- **`docs/FEED_RANKING_ML_MIGRATION.md`** (new) — no-rewrite upgrade path: feature
  store already collected, Stage A learned weights → pluggable ranker → shadow
  scoring → A/B → promote with rule fallback; where the model runs under Spark
  (on-device / `server/` / Blaze-gated Functions); guardrails preserved.

### Final verification (actual output)
- `flutter test` on the 3 feed test files → **15/15 passed**
  (ranker 7, analytics 5, perf 3).
- `flutter analyze` on all changed lib files (Phases 1–4) → **No issues found!**
- emulator rules suite → **41/41 passed**
  (feed_events 18, counter_manipulation 10, existing messaging 13 — no regression).

### Overall system status
- **Live now (no deploy):** Phase-1 ranking (configurable weights, cold-start,
  discovery, engagement cap, diversity) — runs in the current app build.
- **Code-complete, dormant until rules deployed:** event tracking (impression/open/
  search/profile_visit/not_interested/hide), daily rollups, the `/feed-analytics`
  dashboard, and the Phase-4 counter-security hardening.
- **Not built (documented, out of scope):** following-vs-recommended + interest
  rollups, community-posts counter hardening, server-side ranking (needs Blaze or
  `server/`), real device latency benchmarks.

### Deploy gate
Every production change here is **rules + indexes on `postgram-51dc3`** and is
**NOT deployed**. See `docs/FEED_RANKING_DEPLOYMENT.md` §2–4. Awaiting your
explicit approval.
