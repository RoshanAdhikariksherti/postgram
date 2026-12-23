# PHASE 4 BLUEPRINT — Live Recommendation Engine (design-only; no repo changes)

Goal: replace the Live tab's non-personal ordering — `streamLiveNow()` =
`orderBy(startedAt desc)` (`live_stream_repository.dart:280`) + `prioritizeLiveStreams`
followed-shuffle/others-shuffle (`live_stream_providers.dart:73-99`) — with a real ranked feed
driven by the **`LiveRanker`** (Phase 3) + **`watchedHosts` affinity**, so live streams surface on
watch-time/engagement/personal-affinity instead of recency + randomness.

**Status: DESIGN ONLY.** No `lib/`, `server/`, rules, or indexes modified. Phase 4 is
**client-side ranking over already-collected data** — it adds **no Cloud Functions** (Spark-safe)
and, importantly, **no `firestore.rules` / index changes of its own** (it only *reads* the Phase 3
stores). It therefore sidesteps the rules-deploy hazard entirely; the only rules dependency is
Phase 3 having shipped first.

---

## 1. Ground-truth — the exact surface Phase 4 replaces (re-verified)

- **Query:** `streamLiveNow()` (`live_stream_repository.dart:275-283`) → `status==live`,
  `isPrivate==false`, `orderBy('startedAt', desc)`, `limit(50)`, then `_freshLive` re-filters by
  host `heartbeatAt` freshness (`:288-309`). Phase 4 keeps this query; ranking is applied to the
  ≤50 returned docs.
- **Ordering:** `prioritizeLiveStreams` (`live_stream_providers.dart:73-99`) — followed (shuffled)
  → others (shuffled) → own-last. Called from **two** places in `live_streams_screen.dart`:
  initial order (`:70`) and newly-appended streams (`:88`).
- **Stable-order UX (must preserve):** `_resolveOrderedStreams` (`live_streams_screen.dart:63-99`)
  freezes the order after first load and only **appends** new streams — "viewer-count updates never
  jump the active page" (`:61-62,81`). **A naive re-rank on every snapshot would break the live
  swipe UX.** Phase 4 plugs into the *same two* call sites, not the stability logic.
- **Free signals (already on the `live_streams` doc — zero extra reads):** `viewerCount` (`:22`),
  `peakViewers` (`:32`), `startedAt` (`:24`), `category` enum `forYou/gaming/music/lifestyle/
  sports/education` (`:5,19`), `hostUid`, `allowGifts`. → freshness, current-popularity, and a
  **topic-affinity axis** come for free.
- **Store signals (Phase 3, need reads):** per-stream watch-time/likes/chats/follows/shares/gifts
  → `live_analytics/{streamId}`; personalization → `live_watch/{uid}_{streamId}`.
- **Affinity precedent:** the feed builds `AffinityProfile` from the viewer's own history
  (`feed_provider.dart:369,414` `_engagedHashtags()`; `feed_repository.dart:176-179`). Phase 4
  mirrors this to build `watchedHosts` + `categoryAffinity`.
- **Ranker precedent:** `FeedRanker`/`FeedRankingConfig` (`feed_ranker.dart`) is pure, config-driven,
  "zero extra reads, trivially unit-testable" (`:105-106`). `LiveRanker` (Phase 3 §8) copies this.

---

## 2. Data flow

```
liveNowProvider (≤50 live streams, free fields)  ─┐
liveFollowingUidsProvider (followed hosts)         ├─▶ rankedLiveNowProvider
liveWatchedHostsProvider (recent watched hosts)    │     ├─ getAll(live_analytics/*)   [1 batch read]
liveCategoryAffinityProvider (category weights)   ─┘     └─ LiveRanker.rank(streams, analytics, affinity, now, rng, config)
                                                          │
live_streams_screen._resolveOrderedStreams ◀──────────────┘  (replaces prioritizeLiveStreams at :70 and :88,
                                                              keeps the append-only stability logic)
```

---

## 3. Ranking inputs (signal → source → read cost)

| Signal | Source | Cost | Notes |
|---|---|---|---|
| liveAgeHours (freshness) | `live_streams.startedAt` | free | decay denominator |
| currentViewers | `live_streams.viewerCount` | free | live momentum |
| peakViewers | `live_streams.peakViewers` | free | popularity prior |
| followedHost | `liveFollowingUidsProvider` | free (existing) | strong boost |
| watchedHost (seen before) | `live_watch` recent → Set<uid> | 1 query | personalization (the audit's missing signal) |
| categoryAffinity | `live_watch` categories → weights | 1 query (reuse) | topic match vs `stream.category` |
| watchSeconds / avgWatch | `live_analytics/{id}` | 1 `getAll` batch | velocity numerator |
| likes/chats/follows/shares | `live_analytics/{id}` | same batch | engagement |
| giftPoints | `live_analytics` (server-folded) | same batch | monetization prior |

`getAll` for ≤50 ids is **one round-trip**, not per-stream queries → bounded, Spark-cheap.

---

## 4. `LiveRanker` — concrete (mirrors `FeedRanker`, pure)

```dart
// lib/features/live/repositories/live_ranker.dart — DESIGN ONLY
class LiveRankingConfig {
  const LiveRankingConfig({
    this.halfLifeHours = 0.75,     // live is ephemeral → short half-life (≈45 min)
    this.watchWeight = 1.0,        // watchSeconds per active viewer
    this.likeWeight = 0.5, this.chatWeight = 1.5,
    this.followWeight = 6.0,       // a follow from a live room = strongest retention proxy
    this.shareWeight = 4.0, this.giftWeight = 0.05,
    this.viewerWeight = 2.0,       // current viewers (momentum), from the free field
    this.followedHostBoost = 1.8,  // affinity multiplier
    this.watchedHostBoost = 1.35,  // re-watching a known host
    this.categoryMatchBoost = 1.15,this.maxCategoryBoost = 0.6,
    this.coldStartViewers = 3, this.coldStartBoost = 1.4, // few-viewer fresh streams still surface
    this.engagementCap = 500.0,    // never let one mega-stream dominate
    this.jitter = 0.12,
    this.maxConsecutiveSameHost = 1,
  });
  static const LiveRankingConfig defaults = LiveRankingConfig();
  final double halfLifeHours, watchWeight, likeWeight, chatWeight, followWeight,
      shareWeight, giftWeight, viewerWeight, followedHostBoost, watchedHostBoost,
      categoryMatchBoost, maxCategoryBoost, coldStartBoost, engagementCap, jitter;
  final int coldStartViewers, maxConsecutiveSameHost;
}

class LiveAffinityProfile {
  const LiveAffinityProfile({
    this.followedHosts = const <String>{},
    this.watchedHosts = const <String>{},
    this.categoryAffinity = const <LiveStreamCategory, double>{},
  });
  final Set<String> followedHosts;
  final Set<String> watchedHosts;
  final Map<LiveStreamCategory, double> categoryAffinity; // weight per category (0..1)
  bool get isEmpty => followedHosts.isEmpty && watchedHosts.isEmpty && categoryAffinity.isEmpty;
}

class LiveAnalytics {                 // one row from live_analytics/{id}
  const LiveAnalytics({required this.watchSeconds, required this.views,
    required this.likes, required this.chats, required this.follows,
    required this.shares, required this.giftPoints, required this.longWatches});
  final int watchSeconds, views, likes, chats, follows, shares, giftPoints, longWatches;
  static const empty = LiveAnalytics(watchSeconds: 0, views: 0, likes: 0, chats: 0,
      follows: 0, shares: 0, giftPoints: 0, longWatches: 0);
}

class LiveRanker {
  const LiveRanker._();

  static double score(LiveStreamModel s, LiveAnalytics a, LiveAffinityProfile affinity,
      DateTime now, math.Random rng, {LiveRankingConfig config = LiveRankingConfig.defaults}) {
    final liveAgeH = now.difference(s.startedAt).inMinutes / 60.0;
    final avgWatch = a.views > 0 ? a.watchSeconds / a.views : 0.0; // seconds/viewer (quality)

    var engagement = avgWatch * config.watchWeight
        + a.likes * config.likeWeight
        + a.chats * config.chatWeight
        + a.follows * config.followWeight
        + a.shares * config.shareWeight
        + a.giftPoints * config.giftWeight
        + s.viewerCount * config.viewerWeight;         // free momentum
    // engagement cap so one viral room can't own the tab:
    final capped = config.engagementCap > 0
        ? math.min(engagement + 1.0, config.engagementCap) : engagement + 1.0;

    var score = capped * math.pow(0.5, liveAgeH / config.halfLifeHours).toDouble();

    // cold-start: a fresh room with few viewers still gets a floor
    if (s.viewerCount <= config.coldStartViewers && config.coldStartBoost > 1.0) {
      score = math.max(score, config.coldStartBoost);
    }

    // affinity (multipliers, mirroring FeedRanker)
    if (affinity.followedHosts.contains(s.hostUid)) {
      score *= config.followedHostBoost;
    } else if (affinity.watchedHosts.contains(s.hostUid)) {
      score *= config.watchedHostBoost;
    }
    final catW = affinity.categoryAffinity[s.category];
    if (catW != null && catW > 0) {
      score *= 1.0 + (catW * config.categoryMatchBoost).clamp(0.0, config.maxCategoryBoost);
    }

    // exploration jitter (wider when the viewer has no affinity yet)
    final j = affinity.isEmpty ? config.jitter * 1.5 : config.jitter;
    score *= 1.0 + (rng.nextDouble() - 0.5) * 2.0 * j;
    return score;
  }

  static List<LiveStreamModel> rank(
      List<LiveStreamModel> streams, Map<String, LiveAnalytics> analytics,
      LiveAffinityProfile affinity, DateTime now, math.Random rng,
      {LiveRankingConfig config = LiveRankingConfig.defaults}) {
    final scored = {for (final s in streams)
      s: score(s, analytics[s.id] ?? LiveAnalytics.empty, affinity, now, rng, config: config)};
    final ranked = [...streams]..sort((a, b) => scored[b]!.compareTo(scored[a]!));
    return diversify(ranked, config);                 // same host-run-length idea as feed
  }

  static List<LiveStreamModel> diversify(List<LiveStreamModel> ranked, LiveRankingConfig config) {
    // identical algorithm to FeedRanker.diversify, keyed on hostUid and maxConsecutiveSameHost.
    // (omitted for brevity — reuse the feed implementation shape)
    return ranked;
  }
}
```

---

## 5. Affinity providers (mirror `feed_provider._engagedHashtags`)

```dart
// lib/features/live/providers/live_stream_providers.dart — DESIGN ONLY additions

/// Hosts the viewer has watched recently (personalization) — the signal the audit
/// said was entirely missing. Actor-owned `live_watch` rows, most-recent first.
final liveWatchedHostsProvider = Provider<Future<Set<String>>>((ref) async {
  final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
  if (uid == null || uid.isEmpty) return const <String>{};
  final snap = await FirebaseFirestore.instance
      .collection('live_watch')
      .where('viewerUid', isEqualTo: uid)
      .orderBy('lastWatchedAt', descending: true)
      .limit(60)
      .get();
  return snap.docs.map((d) => (d.data()['hostUid'] as String?) ?? '').where((h) => h.isNotEmpty).toSet();
});

/// Category weights from the same recent rows (topic affinity), normalised 0..1.
final liveCategoryAffinityProvider = Provider<Future<Map<LiveStreamCategory, double>>>((ref) async {
  final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
  if (uid == null) return const {};
  final snap = await FirebaseFirestore.instance
      .collection('live_watch').where('viewerUid', isEqualTo: uid)
      .orderBy('lastWatchedAt', descending: true).limit(60).get();
  final counts = <LiveStreamCategory, int>{};
  for (final d in snap.docs) {
    final cat = LiveStreamCategory.values.firstWhere(
        (e) => e.name == d.data()['category'], orElse: () => LiveStreamCategory.forYou);
    counts[cat] = (counts[cat] ?? 0) + 1;
  }
  final max = counts.values.fold<int>(1, math.max);
  return counts.map((k, v) => MapEntry(k, v / max));
});
```
> **Schema note:** `live_watch` currently stores `hostUid` (Phase 3 §5.2). To derive
> `categoryAffinity` client-side it must also carry the stream `category` — add `category` to the
> `live_watch` write in Phase 3 §4 and to the §6 `hasOnly` allowlist. Flag this as a **small Phase 3
> amendment** (one extra field), not a Phase 4-only change, so the rules stay in lock-step.

---

## 6. Efficient analytics fetch (one batch, bounded)

```dart
// DESIGN ONLY — batch-read live_analytics for the candidate ids (1 round-trip)
final liveAnalyticsForNowProvider =
    Provider<Future<Map<String, LiveRankerAnalytics>>>((ref) async {
  final streams = ref.watch(liveNowProvider).valueOrNull ?? const [];
  if (streams.isEmpty) return const {};
  final refs = streams.map((s) =>
      FirebaseFirestore.instance.collection('live_analytics').doc(s.id)).toList();
  final snaps = await FirebaseFirestore.instance.getAll(refs);   // getAll, not N queries
  final out = <String, LiveRankerAnalytics>{};
  for (final d in snaps.where((d) => d.exists)) {
    out[d.id] = LiveAnalytics.fromDoc(d);   // watchSeconds/views/likes/.../giftPoints
  }
  return out;
});
```
**Alternative (scale, later):** fold the ranking counters onto the `live_streams` doc itself via the
Phase 1 admin endpoints (which already write there), so `streamLiveNow` returns everything and the
recommender is **zero-extra-read** like `FeedRanker`. Requires a rules amendment to allow those
server-only fields; defer until read volume is a proven problem.

---

## 7. Integration — replace `prioritizeLiveStreams` at the *same* two call sites (preserve stability)

```dart
// live_streams_screen.dart — DESIGN ONLY (replaces the two prioritizeLiveStreams calls)
// Keep _resolveOrderedStreams' append-only stability; only change HOW order is computed.

if (!_hasInitializedOrder || _orderedStreamIds.isEmpty) {
  final ranked = await _rankStreams(streams, affinity, analytics);   // LiveRanker.rank
  _orderedStreamIds = ranked.map((s) => s.id).toList();
  _hasInitializedOrder = true;
  return ranked;
}
// ... kept order unchanged ...
if (added.isNotEmpty) {
  final rankedNew = await _rankStreams(added, affinity, analytics);  // rank ONLY the new ones
  keptIds.addAll(rankedNew.map((s) => s.id));
}
```
```dart
// DESIGN ONLY — single seam so the flag can fall back to the old order
Future<List<LiveStreamModel>> _rankStreams(
    List<LiveStreamModel> streams, LiveAffinityProfile affinity,
    Map<String, LiveAnalytics> analytics) async {
  // own stream still goes last (preserve current UX rule):
  final others = streams.where((s) => s.hostUid != _currentUid).toList();
  final own = streams.where((s) => s.hostUid == _currentUid).toList();
  if (!AppConstants.useLiveRecommendation) {
    return prioritizeLiveStreams(streams: streams, followingUids: affinity.followedHosts,
        currentUid: _currentUid, random: _random);   // exact today's behavior
  }
  return [...LiveRanker.rank(others, analytics, affinity, DateTime.now(), _random), ...own];
}
```
The **own-stream-last** rule and the **freeze-then-append** stability are inherited unchanged —
Phase 4 only swaps the comparator inside them.

---

## 8. Cold-start / graceful degradation (critical for safe shipping)

Phase 4 ships **before** `live_analytics` has meaningful data. The ranker must therefore degrade to
today's behavior, not to garbage:

- **No analytics rows yet** → `LiveAnalytics.empty` → engagement term collapses to
  `viewerCount*viewerWeight` + the cold-start floor → ranking ≈ current-viewers + freshness +
  affinity. That is *already better* than `startedAt`+shuffle, and never worse (own-last + followed
  boost retained via `followedHostBoost`).
- **No `live_watch` history (new user)** → `LiveAffinityProfile.isEmpty` → wider jitter (exploration,
  same as feed `:207-209`) → discovery across categories.
- **Feature flag OFF** → byte-for-byte `prioritizeLiveStreams` (§7). The old function is **kept**
  until the ranked path is device-proven (no-dead-code rule → delete after soak).

---

## 9. Flag + rollout + rollback

- **Flag** `AppConstants.useLiveRecommendation` (`bool.fromEnvironment('USE_LIVE_RECOMMENDATION',
  defaultValue:false)`). Default OFF → the tab uses today's shuffle order unchanged.
- **Order:** Phase 3 (collect) must be live + accumulating **before** flipping Phase 4 on, else the
  ranker runs on empty analytics (safe per §8, but pointless). Recommend: ship Phase 3, soak to build
  data, then enable Phase 4 behind the flag for a cohort.
- **Rollback** = flag OFF → `prioritizeLiveStreams`. No rules/index to revert (Phase 4 adds none).
- **A/B / tuning** = `LiveRankingConfig` is injectable (like `FeedRankingConfig`); tune weights per
  cohort without touching ranking logic.

---

## 10. Verification gates

**Static:**
- `flutter analyze lib/features/live` → 0 new issues; `dart analyze lib` → 0 in `lib/` (`test/`
  ~56 pre-existing — do not claim 0 there).
- **Unit tests (pure, no Firestore):** `LiveRanker.score/rank` — followed > unfollowed; watched-host
  boost; category match; engagement cap holds; cold-start floor lifts a 1-viewer fresh stream;
  diversity run-length; empty-affinity → exploration. Mirror the existing ranker tests.
- **Provider tests:** `liveWatchedHostsProvider`/`liveCategoryAffinityProvider`/
  `liveAnalyticsForNowProvider` against a fake `FirebaseFirestore` (FakeFirestore or injected seam);
  assert `getAll` is **one** batch (not N reads).
- **Screen test:** `live_streams_screen` — with flag OFF uses `prioritizeLiveStreams`; with flag ON
  uses `LiveRanker`; **stability preserved** (a viewer-count snapshot does not reorder the active
  page).

**Runtime (device, post-deploy):**
- Followed + recently-watched hosts surface in the top ~5 on tab open.
- A stream the viewer watched long rises vs an equal-viewer stream they never watched.
- New user (no history) sees varied categories (exploration), not a dead leaderboard.
- Swipe order is stable across live viewer-count updates (no jump).

---

## 11. Out of scope (deferred)

- **Phase 5** — online learning / re-ranking the *current* page mid-session (conflicts with the
  stable-swipe UX; needs an explicit "refresh feed" gesture), server-side model, BigQuery ETL,
  per-user embedding affinity.
- **Feedback-loop debias** — ranking on watch-time amplifies what's already watched (filter bubble);
  mitigate with the existing exploration boost + periodic fresh-stream floor; full debias is Phase 5.
- Cross-device / logged-out personalization (events are actor-owned; anonymous ranking stays
  popularity+freshness only).

---

## 12. Definition of done (Phase 4)

The Live tab is ordered by `LiveRanker.rank` over `live_streams` (free fields) + batch-read
`live_analytics` + `watchedHosts`/`categoryAffinity` from `live_watch`, replacing
`prioritizeLiveStreams` at both call sites while **preserving own-stream-last and the
freeze-then-append stability**; it degrades to today's order when analytics/affinity are absent;
behind `useLiveRecommendation` (default OFF) with the old path retained until device-proven; all
static gates green incl. a one-`getAll`-read assertion; no rules/index changes introduced by Phase 4.

---

## 13. Changed-file surface (for the eventual report)

- `lib/features/live/repositories/live_ranker.dart` (new — or promoted from the Phase 3 stub).
- `lib/features/live/providers/live_stream_providers.dart` (edit — affinity + analytics providers;
  keep `prioritizeLiveStreams` as the fallback).
- `lib/features/live/screens/live_streams_screen.dart` (edit — `_rankStreams` seam at `:70,88`).
- `lib/features/live/models/` (edit — a small `LiveAnalytics` DTO + `fromDoc`).
- `lib/core/config/app_constants.dart` (edit — `useLiveRecommendation` flag).
- **Phase 3 amendment:** add `category` to the `live_watch` write + its rules `hasOnly` (§5 note).
- Tests: LiveRanker units, provider units (getAll-count), screen order/stability test.

---

## 14. Honest caveats

1. **Staleness vs stability tension:** the tab freezes order for UX; a ranked order therefore
   reflects affinity **at first load**, not continuously. Mid-session re-rank is deliberately Phase 5
   (needs a user-initiated refresh). Newly-appended streams *are* ranked live (§7).
2. **Read cost:** one `live_watch` query + one `getAll(live_analytics)` per tab build. Bounded by
   `limit(60)`/`limit(50)`, but it is **more reads than today's zero** — cache the affinity per
   session and only refetch `live_analytics` on a new candidate batch, not every heartbeat tick.
3. **Cold-start is real:** watch-time needs Phase 3 running first; until then ranking leans on
   viewerCount/followed/category (§8) — better than shuffle, but not yet "learned".
4. **Feedback loop:** watch-time ranking is self-reinforcing; the exploration boost + cold-start
   floor are the built-in mitigations, not a full fix.
5. **Gift points source:** `live_analytics.giftPoints` must be populated by the **server** gift path
   (Phase 1 `sendLiveGift` / §D3), not client-tracked, to avoid inflation — confirm that fold exists
   before weighting `giftWeight > 0`.
6. **Concurrent-churn hazard** (repo reality): the working tree has heavy parallel edits — before
   applying, re-verify `live_stream_providers.dart` / `live_streams_screen.dart` mtime + isolate
   only these hunks, per the standing pre-flight rule.
