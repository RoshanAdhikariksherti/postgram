# PHASE 3 BLUEPRINT — Live Analytics Event Pipeline + Watch-Time Store (design-only; no repo changes)

Goal: give Live the behavioural data it has **zero** of today, so a real recommender
(Phase 4) can rank live streams on watch-time + engagement instead of the current
`orderBy(startedAt desc)` + client shuffle (`live_stream_providers.dart:73-99`).

**Status: DESIGN ONLY.** No `lib/`, `server/`, `firestore.rules`, or `firestore.indexes.json`
was modified. Unlike Phase 1 (rules untouched), **Phase 3 inherently requires rules + index
additions** — they are listed explicitly in §6/§7 so the change surface is honest, not hidden.

---

## 1. Ground-truth (re-verified this turn — reuse, do not reinvent)

- A production **`EventTracker` already exists** (`lib/core/analytics/event_tracker.dart`, 426
  lines) and is Spark-friendly (client writes, no Cloud Functions). It provides:
  - `events` **append-only log** — fields `type, actor(uid), targetId, contentType, sessionId,
    ts(serverTimestamp), context` (`:309-318`).
  - **Batching** (`batchLimit: 40`, one `WriteBatch`), **per-session impression dedup**
    (`_sessionImpressions` `:113,128`), **allowlist drop** (`:183`), **no silent failure**
    (re-queue on error `:354-355`).
  - **Durable aggregates**: `post_analytics/{id}` and `reel_analytics/{id}` folded per event
    (`_reelAggregate` `:380-405` — impressions/views/completions/replays/skips/notInterested/
    profileVisits/**watchSeconds**), plus `feed_rollups/{day}` (`:245-276`).
  - Reel methods already implement the exact watch-time pattern Live needs:
    `reelWatchDuration(id, seconds, {duration, completed})` → `watch_duration` event →
    `reel_analytics.watchSeconds` increment (`:142-159,396-401`).
  - Provider `eventTrackerProvider` (`:424`).
- **`FeedRanker` already exists** (`lib/features/feed/repositories/feed_ranker.dart`) — pure,
  config-driven (`FeedRankingConfig`), `AffinityProfile{followedAuthors, engagedHashtags,
  videoAffinity}`, engagement×recency-decay + cold-start floor + unfollowed-discovery boost +
  engagement cap + jitter + author-diversity re-rank. This is the template for a `LiveRanker`.
- **Rules** (`firestore.rules`):
  - `events` create allowlist (`:3713`) = `['impression','view','open','not_interested','hide',
    'profile_visit','search','completion','replay','skip','watch_duration']` — **no live_* types**,
    but **`contentType` is NOT constrained** (`:3711` only checks keys exist). ← the key lever.
  - `reel_analytics` (`:3759-3779`) = mirror template; read gated on
    `reels/{id}.creatorId == auth.uid`; writes `hasOnly([...counters...])`.
  - Gift events are **already server-authoritative** (`:2993`, `sendLiveGift`) — do not re-count
    gifts client-side.
- **FirebaseAnalytics**: an `analyticsObserver` exists (`app_router.dart:341-343`) but logs
  **screen views only**; none of the 14 planned `live_*` events are emitted anywhere (audit).

**Implication:** Phase 3 is mostly **extension of existing machinery**, not a new subsystem.

---

## 2. Core design decisions

### D1 — Reuse the `events` log with `contentType:'live'`, split by ranking vs marketing
Because the `events` rule does **not** constrain `contentType`, the ranking-critical watch-time +
engagement can be captured **today with existing type names** (`view`, `watch_duration`,
`completion`, `impression`, `profile_visit`, `search`) tagged `contentType:'live'` — **zero rules
change** for the watch-time core. Only genuinely new live verbs (like, chat, gift-counted, share,
exit, follow_from_live, quality) need either (a) a small allowlist addition, or (b) Firebase-only.

### D2 — Two-layer watch-time store
- **Per-stream aggregate** `live_analytics/{streamId}` (mirror of `reel_analytics`) → the
  **popularity/velocity** signal (watchSeconds, unique viewers, likes, chats, follows, shares,
  exits, avgWatch, peakViewers).
- **Per-viewer personalization** `live_watch/{uid_streamId}` → the **affinity** signal the audit
  flagged missing ("who watched which host / topic, how long, when"). Feeds `AffinityProfile`.

### D3 — Client writes (Spark), except gift (server) — never double-count
Behavioural events go through `EventTracker` (client). **Gifts are excluded** from client tracking
for ranking because they are already durable server-side (`:2993`); the pipeline only *reads* the
gift count into `live_analytics` via the existing server write, or a lightweight server fold.

### D4 — Foreground-only watch-time, tied to the Phase 1 heartbeat cadence
`liveWatchDuration` is measured in the foreground (like reels). It shares the **90s heartbeat**
rhythm introduced in Phase 1 (`/api/live/heartbeat`), but the two are different:
heartbeat = server-authoritative presence (`viewerCount`); watch-duration = client behavioural
signal. Emit watch-time on the same `Timer.periodic` so an actively-watching viewer accrues
`watchSeconds` and a backgrounded one stops (lifecycle pause already handled).

---

## 3. Live event vocabulary (the "14 live_* events")

| Live event | Firestore `events.type` | `contentType` | Rules change? | Durable fold |
|---|---|---|---|---|
| stream_impression | `impression` | live | **no** | live_analytics.impressions |
| stream_view_start | `view` | live | **no** | live_analytics.views |
| stream_watch_time | `watch_duration` | live | **no** | live_analytics.watchSeconds + live_watch.cumulativeSeconds |
| stream_watched_long (≥N min) | `completion` | live | **no** | live_analytics.completions |
| host_profile_visit | `profile_visit` | live | **no** | live_watch + live_analytics.profileVisits |
| stream_like | **`live_like`** (new) | live | **yes** (allowlist +1) | live_analytics.likes |
| stream_chat | **`live_chat`** (new) | live | **yes** | live_analytics.chats |
| stream_follow_from_live | **`live_follow`** (new) | live | **yes** | live_analytics.follows |
| stream_share | **`live_share`** (new) | live | **yes** | live_analytics.shares |
| stream_exit | **`live_exit`** (new) | live | **yes** | live_analytics.exits + live_watch.sessions |
| stream_reconnect | `live_reconnect` | live | Firebase-only (optional) | — |
| stream_quality | `live_quality` | live | Firebase-only (optional) | — |
| gift_sent | — (server) | — | **no** (already `:2993`) | server → live_analytics.giftCount/Points |
| gift_received | — (server) | — | **no** | server-side |

Only **6 new Firestore type names** are needed (`live_like/chat/follow/share/exit` + optional
`reconnect/quality` kept Firebase-only). This keeps the rules delta small and auditable; the
watch-time core (the actual recommender fuel) needs **no rules change at all** (D1).

---

## 4. `EventTracker` extension — design snippet (illustrative, NOT written to repo)

```dart
// lib/core/analytics/event_tracker.dart — DESIGN ONLY additions
// Reuse the existing batching/dedup/flush; add a live vocabulary + two folds.

class LiveEventType {
  const LiveEventType._();
  // ranking-critical, reuse existing allowed names via contentType:'live':
  static const impression = FeedEventType.impression;      // 'impression'
  static const view       = FeedEventType.view;            // 'view'
  static const watchDur   = FeedEventType.watchDuration;   // 'watch_duration'
  static const longWatch  = FeedEventType.completion;      // 'completion' (>=N min)
  static const profileVisit = FeedEventType.profileVisit;  // 'profile_visit'
  // new verbs (require the §6 allowlist addition):
  static const like  = 'live_like';
  static const chat  = 'live_chat';
  static const follow= 'live_follow';
  static const share = 'live_share';
  static const exit  = 'live_exit';
  // Firebase-only (marketing/BigQuery), NOT written to the events log:
  static const reconnect = 'live_reconnect';
  static const quality   = 'live_quality';

  static const Set<String> newAllowed = <String>{like, chat, follow, share, exit};
}

extension LiveTracking on EventTracker {
  void liveImpression(String streamId, {int? position, String? source}) {
    if (streamId.isEmpty) return;
    if (!_sessionImpressionsLiveAdd(streamId)) return; // reuse dedup set (see note)
    logEvent(LiveEventType.impression, streamId, 'live',
        context: {'position': position, 'source': source});
  }

  void liveViewStart(String streamId, String hostUid) =>
      logEvent(LiveEventType.view, streamId, 'live', context: {'hostUid': hostUid});

  /// THE watch-time core. [seconds] = foreground playback since the last tick
  /// (drive from the Phase 1 90s heartbeat timer). Folds into BOTH the stream
  /// aggregate and the viewer's personal watch store.
  void liveWatchDuration(String streamId, String hostUid, int seconds) {
    if (streamId.isEmpty || seconds <= 0) return;
    logEvent(LiveEventType.watchDur, streamId, 'live',
        context: {'seconds': seconds, 'hostUid': hostUid});
  }

  void liveLongWatch(String streamId) =>
      logEvent(LiveEventType.longWatch, streamId, 'live');

  void liveLike(String streamId)  => logAndFlush(LiveEventType.like,  streamId, 'live');
  void liveChat(String streamId)  => logAndFlush(LiveEventType.chat,  streamId, 'live');
  void liveFollow(String streamId, String hostUid) =>
      logAndFlush(LiveEventType.follow, streamId, 'live', context: {'hostUid': hostUid});
  void liveShare(String streamId) => logAndFlush(LiveEventType.share, streamId, 'live');
  void liveExit(String streamId, int totalSeconds) =>
      logAndFlush(LiveEventType.exit, streamId, 'live', context: {'seconds': totalSeconds});
}
```

Inside `flush()` add, next to the existing reel/post branch (`:323-347`):
```dart
// DESIGN ONLY — third aggregate branch
if (e.contentType == 'live') {
  final agg = _liveAggregate(e);
  if (agg != null) {
    batch.set(_firestore.collection('live_analytics').doc(e.targetId),
      {...agg.map((k, v) => MapEntry(k, FieldValue.increment(v))),
       'updatedAt': FieldValue.serverTimestamp()},
      SetOptions(merge: true));
  }
  // personalization: fold watch seconds into the viewer's own store
  if (e.type == FeedEventType.watchDuration) {
    final s = e.context?['seconds'];
    if (s is num && s > 0) {
      batch.set(_firestore.collection('live_watch').doc('${uid}_${e.targetId}'),
        {'viewerUid': uid, 'streamId': e.targetId,
         'hostUid': e.context?['hostUid'],
         'cumulativeSeconds': FieldValue.increment(s),
         'lastWatchedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true));
    }
  }
}
```
```dart
// DESIGN ONLY — mirror of _reelAggregate
static Map<String, num>? _liveAggregate(_PendingEvent e) => switch (e.type) {
  FeedEventType.impression      => const {'impressions': 1},
  FeedEventType.view            => const {'views': 1},
  FeedEventType.completion      => const {'longWatches': 1},
  FeedEventType.watchDuration   => (e.context?['seconds'] is num && (e.context!['seconds'] as num) > 0)
      ? {'watchSeconds': e.context!['seconds']} : null,
  'live_like'                   => const {'likes': 1},
  'live_chat'                   => const {'chats': 1},
  'live_follow'                 => const {'follows': 1},
  'live_share'                  => const {'shares': 1},
  'live_exit'                   => const {'exits': 1},
  _ => null,
};
```
Notes:
- `FeedEventType.allowed` (`:55-67`) must gain the 5 new names so `logEvent` doesn't drop them
  (client-side guard) — pairs with the §6 rules allowlist.
- Reuse the existing `_sessionImpressions` dedup set (impression dedup already works for any id).
- `_cleanContext` (`:409`) already clamps strings to 64 + primitives only → `hostUid`, `source`
  fit; no PII added.

---

## 5. Watch-time store schemas

### 5.1 `live_analytics/{streamId}` (per-stream, folded from the log)
```
impressions, views, longWatches, watchSeconds,       // core engagement/velocity
likes, chats, follows, shares, exits,                 // live verbs
updatedAt                                             // serverTimestamp
```
`viewerCount` / `peakViewers` stay on `live_streams` (Phase 1 server writes) — **do not** duplicate
them here; the recommender reads both docs.

### 5.2 `live_watch/{viewerUid}_{streamId}` (per-viewer, personalization)
```
viewerUid, streamId, hostUid,
cumulativeSeconds,   // atomic increment (watch-time)
lastWatchedAt        // serverTimestamp
```
Doc id = `${uid}_${streamId}` → one row per viewer×stream, idempotent merge. To rank "For You"
live, the recommender reads the viewer's recent `live_watch` rows (by `lastWatchedAt`) to build
`watchedHosts` + topic affinity, mirroring `AffinityProfile.followedAuthors`.

---

## 6. Rules changes (REQUIRED — the honest delta vs Phase 1)

`firestore.rules`:
1. **Extend the `events` allowlist** (`:3713`) with the 5 new live verbs:
   ```
   ... , 'watch_duration', 'live_like', 'live_chat', 'live_follow', 'live_share', 'live_exit'];
   ```
   (Watch-time core needs none of these — D1 — so if you want a **zero-rules-change** Phase 3a,
   ship only impression/view/watch_duration/completion/profile_visit and defer the 5 verbs to 3b.)
2. **New `live_analytics/{streamId}`** block — mirror `reel_analytics` (`:3759-3779`), read gated
   on the **stream host**:
   ```
   match /live_analytics/{streamId} {
     allow read: if isModerationAdmin()
       || (isAuthenticated() && get(/databases/$(database)/documents/live_streams/$(streamId))
             .data.hostUid == request.auth.uid);
     allow create: if isAuthenticated()
       && request.resource.data.keys().hasOnly(['impressions','views','longWatches','watchSeconds',
            'likes','chats','follows','shares','exits','updatedAt']);
     allow update: if isAuthenticated()
       && request.resource.data.diff(resource.data).affectedKeys()
            .hasOnly(['impressions','views','longWatches','watchSeconds','likes','chats',
                      'follows','shares','exits','updatedAt']);
     allow delete: if isModerationAdmin();
   }
   ```
3. **New `live_watch/{id}`** block — strictly actor-owned, append/increment only, no cross-read:
   ```
   match /live_watch/{watchId} {
     allow read: if isModerationAdmin()
       || (isAuthenticated() && resource.data.viewerUid == request.auth.uid);
     allow create: if isAuthenticated()
       && request.resource.data.viewerUid == request.auth.uid
       && request.resource.data.keys().hasAll(['viewerUid','streamId','cumulativeSeconds'])
       && request.resource.data.keys().hasOnly(['viewerUid','streamId','hostUid',
            'cumulativeSeconds','lastWatchedAt']);
     allow update: if isAuthenticated()
       && resource.data.viewerUid == request.auth.uid
       && request.resource.data.diff(resource.data).affectedKeys()
            .hasOnly(['cumulativeSeconds','lastWatchedAt','hostUid','streamId','viewerUid']);
     allow delete: if false;   // append-only; pruning is a server/TTL concern
   }
   ```
4. `rules-tests/` — add cases: viewer can increment own `live_watch` but not another's; a non-host
   cannot read a stream's `live_analytics`; `events` write with a non-allowlisted live type is
   rejected.

---

## 7. Index changes (`firestore.indexes.json`)

- `live_watch` — composite for the recommender read: `(viewerUid ASC, lastWatchedAt DESC)` (a
  single-field `viewerUid` + `lastWatchedAt` order). If queried by `hostUid` for host analytics,
  add `(hostUid ASC, lastWatchedAt DESC)`.
- `live_analytics` — no composite needed if read by doc id (`streamId`); add one only if the
  dashboard does a top-N query (e.g. `watchSeconds DESC` where a status field exists) — prefer
  reading the already-indexed `live_streams` for top-N and `live_analytics` by id.
- `events` — already has 2 indexes; live events reuse them (queries are by `actor`/`targetId`),
  no new index unless the dashboard aggregates by `contentType=='live'` (then add
  `(contentType ASC, ts DESC)`).

---

## 8. Recommendation read path (feeds Phase 4) — `LiveRanker` design

Mirrors `FeedRanker` exactly (pure, config, affinity). Illustrative:
```dart
// lib/features/live/repositories/live_ranker.dart — DESIGN ONLY
class LiveRankingConfig {
  final double halfLifeHours;      // freshness of the broadcast (startedAt)
  final double watchWeight;        // watchSeconds per active viewer
  final double likeWeight; final double chatWeight; final double shareWeight;
  final double followWeight;       // strongest retention proxy
  final double giftWeight;         // monetization signal (server-sourced)
  final double followedHostBoost;  // affinity (multiplier)
  final double watchedHostBoost;   // seen this host before (from live_watch)
  final double coldStartBoost;     // fresh stream, few viewers
  final double engagementCap;      // never let one mega-stream dominate
  final double jitter;
}

// score(stream, liveAnalytics, myLiveWatch, affinity, now, rng, config):
//   velocity = (watchSeconds/max(viewers,1)*config.watchWeight
//              + likes*likeWeight + chats*chatWeight + follows*followWeight
//              + shares*shareWeight + giftPoints*giftWeight)
//   capped   = min(velocity+1, engagementCap)
//   decay    = 0.5 ^ (liveAgeHours / halfLifeHours)
//   base     = capped * decay
//   cold     = viewers < K ? max(base, coldStartBoost) : base
//   affinity = followedHost ? *followedHostBoost
//            : watchedHosts.contains(hostUid) ? *watchedHostBoost : *unfollowedDiscovery
//   jitter   = * (1 + (rng-0.5)*2*jitter)
```
`AffinityProfile` gains `watchedHosts` (Set<uid>) built from the viewer's recent `live_watch`
rows — the personalization signal the audit said was entirely missing. Phase 4 wires `LiveRanker`
into the live tab, **replacing** the `orderBy(startedAt desc)` + shuffle at
`live_stream_providers.dart:73-99`.

**Phase 3 scope boundary:** Phase 3 = **collect + store** the signals (+ the pure `LiveRanker`
+ unit tests). Phase 4 = **use** it in the live tab / For You and tune weights. This keeps the
data foundation shippable and testable before it changes what users see.

---

## 9. FirebaseAnalytics forwarding (marketing / BigQuery side)

The 14 `live_*` names should ALSO be sent to `FirebaseAnalytics.logEvent` (the Firestore log is
the ranking source of truth; Firebase is the funnel/retention dashboard + BigQuery export). Add a
thin `LiveAnalyticsService` that calls `FirebaseAnalytics.instance.logEvent('live_view_start', …)`
etc., invoked beside the tracker calls. Keep it **non-fatal** (wrap in try/catch; a Firebase
failure must never block the Firestore write path). The existing `analyticsObserver` only does
screen views, so these are explicit calls.

---

## 10. Dashboard

`feed_analytics_screen.dart` already reads `feed_rollups` + `reel_analytics`. Add a **Live**
section reading `live_analytics/{streamId}` (host view) and `live_watch` aggregates (platform
view). No new screen needed; extend the existing analytics surface.

---

## 11. Spark + privacy constraints (unchanged from the existing tracker)

- **No Cloud Functions** — every event is a client write, same as reels. Gift stays server-side.
- **Privacy-aware** — only the fixed field set (`type, actor, targetId, contentType, sessionId,
  ts, context`), `context` clamped to primitives/≤64 chars, no location/contact/free-text.
  Watch-time is behavioural, not identity-sensitive; `live_watch` is actor-owned + admin-read.
- **No double-count** — impressions deduped per session (`_sessionImpressions`); watchSeconds are
  increments of measured foreground time, not wall-clock.

---

## 12. Verification gates

**Static:**
- `flutter analyze lib/core/analytics lib/features/live` → 0 new issues.
- `dart analyze lib` → 0 errors in `lib/` (`test/` has ~56 pre-existing — do not claim 0 there).
- `cd rules-tests && npm test` → **must go green with the NEW rules** (§6) + new test cases; this
  is the gate that proves a client can't forge another viewer's watch-time or read foreign analytics.
- `firebase emulators:exec --only firestore "cd rules-tests && npm test"` if testing locally.
- Unit tests for `EventTracker` live methods (batching, dedup, `live_analytics` + `live_watch`
  folds, allowlist drop) and `LiveRanker` (purity, cap, cold-start, affinity) — mirror the
  existing ranker tests.

**Runtime (device, post-deploy):**
- Watch a live stream 5 min foreground → `live_analytics/{id}.watchSeconds` grows,
  `live_watch/{uid_id}.cumulativeSeconds` grows; background → stops growing.
- Like/chat/follow/share/exit → counters increment once; exit records once per session.
- Gift → count appears via the server path only (no client double count).
- Recommender (Phase 4) reads `live_watch` recent rows → followed/watched hosts rank higher.

---

## 13. Rollout & rollback

- **Flag** `AppConstants.useLiveAnalytics` (`bool.fromEnvironment('USE_LIVE_ANALYTICS',
  defaultValue:false)`). OFF → tracker emits nothing live-specific (today's behavior).
- Deploy **rules first** (§6/§7) so the widened allowlist + new collections exist before the
  client writes; then flip the flag.
- **Rollback** = flag OFF (client stops writing live events); the collections/rules stay harmless.
  Rules are additive (new blocks + 5 allowlist entries) → safe to leave in place.
- **No dead code**: once proven, the flag can be removed and the live methods always-on.

---

## 14. Out of scope (deferred)

- **Phase 4** — actually ranking the live tab with `LiveRanker` + tuning + A/B.
- Server-side aggregation / BigQuery scheduled queries / retention pruning of `live_watch`
  (TTL) — operational, later.
- E2EE / cross-device identity for watch-time — not needed.

---

## 15. Definition of done (Phase 3)

On Firebase **Spark**: live impressions/view/watch-time/long-watch/profile_visit are captured
through the existing `EventTracker` (`contentType:'live'`) and folded into `live_analytics/{id}`
+ `live_watch/{uid}_{id}`; the 5 live verbs are gated by the widened `events` allowlist; the 14
`live_*` names forward to FirebaseAnalytics (non-fatal); a pure `LiveRanker` + extended
`AffinityProfile.watchedHosts` exist and are unit-tested; `rules-tests` green with the new rules;
all static gates green; device-verified watch-time accrues foreground-only. **No Cloud Functions,
no Blaze.** Design complete; implementation gated on explicit go-ahead.

---

## 16. Changed-file surface (for the eventual report)

- `lib/core/analytics/event_tracker.dart` (edit — `LiveEventType`, live methods, `_liveAggregate`,
  `live_watch` fold, allowlist).
- `lib/features/live/repositories/live_ranker.dart` (new).
- `lib/features/live/services/live_analytics_service.dart` (new — Firebase forwarding).
- `lib/features/live/screens/live_stream_viewer_screen.dart` + host screen (edit — call sites +
  reuse the Phase 1 heartbeat timer for watch-duration ticks).
- `lib/core/config/app_constants.dart` (edit — flag).
- `firestore.rules` (edit — allowlist +5, `live_analytics`, `live_watch` blocks).
- `firestore.indexes.json` (edit — `live_watch` composite).
- `rules-tests/` (edit — new cases).
- `lib/features/feed/screens/feed_analytics_screen.dart` (edit — Live section).
- Tests: EventTracker live + LiveRanker units.

---

## 17. Honest caveats

1. **This phase DOES change rules/indexes** (unlike Phase 1). The watch-time core alone needs a
   new `live_analytics` + `live_watch` block; the 5 extra verbs need the allowlist. If you want a
   minimal first step, ship **Phase 3a** = watch-time core only with existing type names + the two
   new collection blocks, and defer the verb allowlist to **3b**.
2. **Watch-time is behavioural, not server-authoritative** — a malicious client can inflate its own
   `live_analytics` contributions (bounded by batching/dedup, and it only affects its own writes +
   the aggregate it increments). Reels already accept this tradeoff; a hardened version would fold
   aggregates server-side (Phase 4/infra).
3. **Dedup set reuse** — `_sessionImpressions` is shared across content types today; live and reel
   ids must not collide (they are distinct Firestore ids, so safe, but note it).
4. **Cost** — more client writes = more Firestore ops; batching (already in place) + the 90s
   heartbeat cadence bound it. Consider sampling watch ticks if volume is a concern.
