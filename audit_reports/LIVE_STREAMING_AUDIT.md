# POSTGRAM — LIVE STREAMING & RECOMMENDATION SYSTEM AUDIT

**Mode:** READ-ONLY audit. No code, database, config, or production service was modified.
**Date:** 2026-12-23
**Method:** Full inspection of `lib/features/live/**`, `server/src/**`, `functions/liveStreaming.js`, `firestore.rules`, `firestore.indexes.json`, `rules-tests/`, pubspec, and project docs. Every claim below is cited to `file:line` + function/match name. Confirmed code is separated from dead/stub code. No secrets reproduced.

> TL;DR: The Live **UI + Firestore data backbone + P2P WebRTC + rules + indexes** are real and solid. But three things are **not what the UI/docs imply**: (1) the **mediasoup SFU is dead for Live** — Live runs on a **P2P mesh** host→N viewers; (2) there is **no recommendation engine** — discovery is `orderBy(startedAt desc)` + a client "followed-first, then shuffle"; (3) on the current **Firebase Spark plan the server-authoritative join/leave/gift/counter subsystem is inert** (Cloud Functions can't deploy), so **`viewerCount` is stuck at 0 and gifts do not work** until Blaze + `firebase deploy --only functions`.

---

## A. Current Architecture (host start → viewer watch)

1. **Host starts** — `GoLiveScreen._startLive` (`lib/features/live/screens/live_extra_screens.dart:364-519`) → `LiveStreamRepository.createStream` (`.../repositories/live_stream_repository.dart:64-104`) writes a `live_streams/{id}` doc (status `live` or `scheduled`), then `LiveWebRTCService.startBroadcast` (`.../services/live_webrtc_service.dart:140-223`) does real `getUserMedia` and begins a **25 s host heartbeat** writing `heartbeatAt` (`:103-119`).
2. **Signaling** — dual-path with fallback (`live_webrtc_service.dart:121-148`): Socket.IO first, **Firestore as automatic fallback**. Because `AppConstants.defaultSignalingUrl` = `String.fromEnvironment('SIGNALING_URL', defaultValue: '')` (`lib/core/.../app_constants.dart:8-10`) defaults **empty**, out-of-the-box every Live silently uses **Firestore-relayed signaling** (`live_streams/{id}/rtc_peers/{viewerUid}` docs carrying offer/answer/ICE — `live_webrtc_service.dart:255-494`).
3. **Media** — `flutter_webrtc` `RTCPeerConnection`, **P2P mesh**: host creates **one peer per viewer** (`_viewerPeers`, `addTrack` per peer, `createOffer` `:311-320,582-590`). Viewer answers with a single host peer (`:479-482`). **No SFU producer/consumer in the shipped path.** Host upload bandwidth grows linearly with viewer count.
4. **Viewer joins** — tab `/live` (`app_router.dart:879-881`) renders a vertical `PageView` that **auto-joins** streams (`live_streams_screen.dart:164-184`). Discovery = `streamLiveNow()` query (`live_stream_repository.dart:275-283`) → `_freshLive()` heartbeat filter (`:288-327`) → `prioritizeLiveStreams()` client ordering (`live_stream_providers.dart:73-99`).
5. **Engagement** — chat + reactions + gifts stream from Firestore subcollections (`chat`, `gifts`); viewer count is read from `stream.viewerCount` written by Cloud Functions `joinLiveStream`/`leaveLiveStream`.
6. **End** — `_endLive` (`live_extra_screens.dart:521-549`) → `endBroadcast` + `endStream` (status `ended`) → summary screen.

---

## B. Technology Inventory (confirmed)

| Layer | Technology | Status | Evidence |
|---|---|---|---|
| WebRTC client | `flutter_webrtc ^1.6.3` | **USED** (P2P) | pubspec; `live_webrtc_service.dart:6,671-686` |
| Signaling client | `socket_io_client ^3.1.6` | Configured, **effectively dead by default** (empty URL) | `signaling_client.dart:4,131`; `app_constants.dart:8-10` |
| Signaling fallback | Firestore `rtc_peers` | **USED** | `live_webrtc_service.dart:255-494` |
| SFU | `mediasoup ^3.15.5` (Node) | **DEAD for Live** (used only by group calls) | `server/src/sfu/live_streaming_signaling.ts` never called by live client |
| TURN | coturn, HMAC ephemeral creds | Implemented server-side, **not applied to Live P2P peers** | `server/src/turn/turn_auth.ts:44-68`; `index.ts:131-148` |
| STUN | Google public | USED (fallback) | `app_constants.dart:29,43-45` |
| Public TURN fallback | Open Relay (hardcoded) | Debug-only / flag-gated | `app_constants.dart:34-40,53-69` |
| DB | Firestore `live_streams` + subcollections `chat`, `chat_rate`, `gifts`, `gift_idempotency`, `viewers`, `rtc_peers`, `invites` | **USED** | `live_stream_repository.dart:49-50`; `firestore.rules:2767-2987` |
| Server logic | Cloud Functions `functions/liveStreaming.js` | Code-complete, **NOT deployable on Spark** | `functions/liveStreaming.js:407-511` |
| Push | FCM via Node `/api/live/notify` (Spark workaround) | Implemented | `server/src/index.ts:178-276` |
| Video | `video_player`, `record`, `camera` | present | pubspec |
| RTMP / HLS / DASH / LiveKit / Agora / ZEGO / Cloudinary | — | **NOT used** for Live | not referenced in live path |

---

## C. Existing Algorithm (exact, honest)

**There is no recommendation/ranking engine.** The full "algorithm" is:

1. Firestore query (`live_stream_repository.dart:275-283`):
   `where(status==live) AND where(isPrivate==false) ORDER BY startedAt DESC LIMIT 50`
2. Heartbeat freshness filter (`:288-327`): drop streams whose `heartbeatAt` is > 90 s stale; re-emit every 20 s.
3. Client ordering `prioritizeLiveStreams` (`live_stream_providers.dart:73-99`): 3 buckets — `followed.shuffle()` → `others.shuffle()` → `own` last.
4. Feed stabilization `_resolveOrderedStreams` (`live_streams_screen.dart:63-99`): keep order, drop ended, append new.

**Signals used:** follow graph, `startedAt` freshness, host heartbeat (filter only).
**Signals NOT used:** watch-time, engagement, gifts, creator popularity, viewer count, interests, region, negative feedback, diversity, personalization beyond "followed-first", trending, cold-start. The `category` field exists but is never used to filter/diversify.
The existing feed ranker (`lib/features/feed/repositories/feed_ranker.dart`) and `EventTracker` are **not reused for Live** (grep of `lib/features/live` for these = zero).

This is a **manually-sorted list**, not AI. It must not be described as a recommendation system.

---

## D. Feature Status Matrix

| Feature | Status | Evidence |
|---|---|---|
| Start Live | IMPLEMENTED | `live_extra_screens.dart:364-519`; `live_webrtc_service.dart:140-223` |
| End Live | IMPLEMENTED | `live_extra_screens.dart:521-549`; repo `:225-230` |
| Mic mute/unmute | IMPLEMENTED | `live_webrtc_service.dart:79-86` |
| Camera enable/disable (video off) | NOT IMPLEMENTED | only audio tracks toggled; `hasLocalVideo` read-only `:75` |
| Front/back switch | IMPLEMENTED | `live_webrtc_service.dart:88-101` |
| Screen share | NOT IMPLEMENTED | no `getDisplayMedia`; overlay button is empty stub `live_overlays.dart:1955-1958` |
| Viewer join/leave | IMPLEMENTED (code) / **INERT on Spark** | repo `:486-500` → CF `joinLiveStream/leaveLiveStream` |
| Real-time viewer count | IMPLEMENTED (code) / **stuck at 0 on Spark** | `liveStreaming.js:304-400`; rules forbid client write `firestore.rules:2829-2837` |
| Live comments | IMPLEMENTED | repo `:508-575`; rules rate-limited `:2862-2887` |
| Reactions (emoji) | IMPLEMENTED | `live_stream_viewer_screen.dart:494-505` |
| Likes | PARTIAL (UI only) | local `_likesCount++` + emoji chat, **no persisted counter** `:511-532` |
| Virtual gifts | IMPLEMENTED (code) / **fail on Spark** | CF `sendLiveGift` `liveStreaming.js:407`; rules `gifts write:false` `:2892-2895` |
| Host role | IMPLEMENTED | `live_extra_screens.dart:476,725-731` |
| Moderator role | NOT IMPLEMENTED | no moderator concept anywhere |
| Multiple hosts / co-host | NOT IMPLEMENTED | strictly 1-host→N-viewer `live_webrtc_service.dart:34` |
| Guest invitations | PARTIAL | invite doc+notif written `:463-478`, but tap joins as **viewer**, not co-host `notifications_screen.dart:344` |
| Live notifications | IMPLEMENTED | `notifyFollowersLive` repo `:125-173` + Node `/api/live/notify` |
| Follow-based discovery | IMPLEMENTED | `live_stream_providers.dart:61-99` |
| Public Live | IMPLEMENTED | repo `:279` |
| Private Live | PARTIAL | hidden from discovery only; no client join-gate; relies on rules/CF `:341-360` |
| Followers / Close Friends tiers | UI ONLY | collapse to single `isPrivate=true` `live_extra_screens.dart:385,1105-1106` |
| Live replay / recording | UI ONLY | `saveReplay` bool stored, no recording/URL/playback `live_summary_screen.dart:205-210` |
| Report / block / moderation | NOT IMPLEMENTED | none in live screens/widgets; admin center not live-aware |
| Network interruption / reconnect | IMPLEMENTED | viewer timeout + auto-reconnect + manual `live_stream_viewer_screen.dart:388-460,840-857` |
| Background / foreground | PARTIAL | viewer resumes on `AppLifecycleState.resumed` `:325-334`; host has no lifecycle observer |
| Admin monitoring / management | NOT IMPLEMENTED | `deleteStream` exists repo `:249-268`, no admin UI calls it |

---

## E. Data Visibility (analytics / events)

**None of the 14 requested `live_*` analytics events exist anywhere in the repo** (`live_impression`, `live_view_start`, `live_watch_duration`, `live_join`, `live_leave`, `live_like`, `live_comment`, `live_share`, `live_follow_creator`, `live_gift`, `live_replay`, `live_skip`, `live_not_interested`, `live_report`) — all **NOT FOUND**.

- Firebase Analytics (`firebase_analytics ^12.0.0`) is wired **only** for automatic screen-view breadcrumbs (`app_router.dart:339-341`); **zero custom `logEvent`** in `lib/`.
- The Firestore `EventTracker` (`lib/core/analytics/event_tracker.dart`) is **feed-only** (allowlist `impression/view/open/not_interested/hide/profile_visit/search` `:37-55`), instantiated only by the feed (`feed_provider.dart:29,334-350`) — never imported by `lib/features/live/**`.
- **Watch-time / viewer-duration: not measured, not stored.** Server stores `viewers/{uid}` `joinedAt`/`lastSeenAt` (`liveStreaming.js:347-353`) but nothing computes the delta. `heartbeatLiveViewer` CF is **defined but never called** by the client → `lastSeenAt` only updates on re-join → `cleanupStaleLiveViewers` (5-min) would reap still-watching viewers, so counts decay even after Blaze.
- What IS persisted reliably (server timestamps): chat docs, gift ledger (`gifts`, `wallets` transactions `live_gift_debit/credit` — these are Firestore fields, **not** analytics events), join/leave counts.

**Net:** no engagement analytics pipeline for Live; no admin-facing live metrics beyond per-stream summary (`live_summary_screen.dart:150-196`).

---

## F. Security & Performance Findings

### CRITICAL
- **C1 — Spark-plan blocker:** Cloud Functions (`joinLiveStream`, `leaveLiveStream`, `sendLiveGift`, `heartbeatLiveViewer`, `cleanupStaleLiveViewers`) require **Blaze**. On Spark they can't deploy; rules forbid client fallbacks (`firestore.rules:2829-2837,2892-2895,2991-2999`). Result: **`viewerCount` permanently 0, gifts/monetization non-functional.** (The team already worked around this for *notifications* by moving FCM to the Node server — `server/src/index.ts:169-172`.)
- **C2 — No host authorization on the Live P2P path.** `live:host` accepts any authenticated uid for any unused `streamId` with **no `live_streams` doc / ownership / BAN / age check** (`server/src/sfu/live_p2p_signaling.ts:48-61`). `live:watch` lets any uid join any session (`:63-73`). The only ownership check lives in the **dead** SFU path (`live_streaming_signaling.ts:43-50`). → stream-id squatting / impersonation.

### HIGH
- **H1 — `/api/live/notify` push-abuse:** trusts caller `uid` as host, does **not verify `streamId` ownership**, is **not rate-limited**, blasts up to 500 followers per call (`server/src/index.ts:178-276`).
- **H2 — P2P mesh does not scale:** host encodes one stream per viewer (`live_webrtc_service.dart:311,582`); no SFU, no per-session viewer cap (`live_p2p_signaling.ts:39,69`) → host bandwidth + server memory DoS risk.
- **H3 — TURN not applied to Live peers:** ephemeral HMAC TURN creds exist (`turn_auth.ts:44-68`) but the Live P2P peer config uses only STUN (`app_constants.dart`) → Live fails across symmetric NAT.

### MEDIUM
- **M1 — Silent error swallowing** throughout `live_webrtc_service.dart` (`catch (_)` around getUserMedia, addTrack, setRemoteDescription, snapshot onError `:312,343,583,618,778,278,345,428`) → invisible failures.
- **M2 — Mixed time types:** `heartbeatAt` written as ISO string (`live_webrtc_service.dart:110`) while other writes use `serverTimestamp()`; `_isFresh` parses only `String` (`:323-327`) → a serverTimestamp heartbeat would read as stale.
- **M3 — SFU input validation missing** on `live:produce/consume/create-transport` (`live_streaming_signaling.ts:106,156,179`) — latent, path unused.
- **M4 — `ANNOUNCED_IP` defaults `127.0.0.1`** (`live_streaming_signaling.ts:112`) → SFU/group ICE broken in prod unless set.

### LOW
- **L1 — `server/lib/.../live_webrtc_service.dart`** is a self-admitted mock (empty `{}` DTLS/RTP params, "simplified flow for this demonstration" `:64-70`) — misleading, not built.
- **L2 — Dead/unused:** `LiveStreamStatus.cancelled` never written; `thumbnailUrl`/`streamUrl` never written; `updatePeakViewers` no-op (`:247`); `ViewerCounterOverlay` labels "Peak:" but shows current count (`live_overlays.dart:911`).
- **L3 — No region pinning** on live CFs (default `us-central1`).

### Positives (verified)
- Firestore rules are **sound and test-covered** (`rules-tests/live_streaming.rules.test.mjs`): viewerCount/gifts/wallets locked, chat rate-limited (`chat_rate` + `validChatRateLimit` `:2811-2816`), `rtc_peers` scoped to owner/host with SDP/ICE schema validation (no cross-user peer access `:2917-2986`).
- Gift/wallet integrity is genuinely server-authoritative (idempotency, balance check, atomic txn) — `liveStreaming.js:89-302`.
- Composite index for the discovery query **exists** (`firestore.indexes.json:31-48`).
- Socket-level Firebase token auth enforced (`index.ts:318-327`).

---

## G. Comparison with Facebook / YouTube / TikTok (public concepts only)

| Area | Postgram (verified) | Public competitor concept | Gap |
|---|---|---|---|
| Streaming infra | P2P mesh host→N viewers | FB/YT/TikTok use RTMP ingest → transcode → **CDN/HLS-DASH** (huge concurrent scale) | No ingest/transcode/CDN; P2P caps at a handful of viewers |
| Live discovery | recency + followed-first + shuffle | TikTok/FB: personalized **For-You Live** feed from engagement signals | No personalization |
| Recommendation/ranking | none (manual sort) | ranking models on watch-time, engagement, creator affinity | No scoring/features |
| Real-time engagement | chat/gifts persisted; likes ephemeral; **no analytics events** | full event pipelines feeding ranking | No event collection loop |
| Personalization | "followed hosts first" only | per-user learned affinity | Absent |
| Moderation | none live-specific | AI + human moderation, auto-flag, age/region gates | Absent |
| Analytics | screen-view breadcrumbs only | rich live dashboards | Absent |
| Scalability | host-bandwidth-bound P2P, SFU dead | SFU/CDN offload | Critical |

(Competitor internals are publicly-documented concepts, not verified private implementations.)

---

## H. Recommended Postgram Live Architecture (startup-realistic)

Given the confirmed stack (Flutter + Firebase Spark + an existing mediasoup Node server) and the free-tier constraint:

1. **Media tier — activate the SFU you already have.** Wire the real client to the existing `live_streaming_signaling.ts` (mediasoup) instead of P2P mesh, and add a Dart mediasoup `Device` (or move media to the Node server's SFU properly). This removes the host-bandwidth wall. Self-host on a VPS (the `server/` Dockerfile already targets this) — **no Firebase paid plan needed** for media.
2. **Signaling — set `SIGNALING_URL` at build** (`--dart-define`) so Socket.IO is the primary path; keep Firestore only as degraded fallback. Apply the existing **ephemeral TURN** creds to Live peers.
3. **Server-authoritative actions — move off Cloud Functions.** Because Spark blocks CFs, port `joinLiveStream`/`leaveLiveStream`/`sendLiveGift`/`cleanupStaleLiveViewers` to **endpoints on the Node server** (which already uses `firebase-admin` and already hosts `/api/live/notify`). This is the same Spark workaround the team already chose for notifications. Keep the gift/wallet transaction logic verbatim (it is well-built).
4. **Discovery/ranking — staged.** Phase A: add a real analytics event pipeline (reuse/extend `EventTracker` for `live_*`). Phase B: score candidates on freshness + viewer velocity + engagement + creator popularity + affinity. Phase C: personalization/diversity once data exists.
5. **Moderation/safety — add host authorization on the live path, report/block, and a live-aware admin monitor.**

---

## I. Implementation Roadmap

**Phase 1 — Critical fixes (make it actually work on free tier)**
- Port live join/leave/gift/cleanup from Cloud Functions → Node server endpoints (Spark) [C1].
- Add host-ownership verification on `live:host` against `live_streams` doc [C2].
- Secure `/api/live/notify`: verify `streamId` ownership + rate-limit [H1].
- Set `SIGNALING_URL` + apply ephemeral TURN to Live peers [H3].
- Surface swallowed errors to the user [M1]; fix `heartbeatAt` type consistency [M2].

**Phase 2 — Reliable Live streaming**
- Wire client to mediasoup SFU (replace P2P mesh) or add per-session viewer caps + graceful degrade [H2].
- Set `ANNOUNCED_IP` / fix SFU init handling [M4]; add SFU input validation [M3].
- Implement video-off toggle, real screen share, proper background/foreground handling for host.

**Phase 3 — Recommendation & discovery**
- Define `live_*` candidate retrieval + a scoring function (freshness, viewer velocity, engagement, creator popularity, affinity).
- Add category/interest filtering + diversity; cold-start exposure boost for new streams.

**Phase 4 — Analytics & personalization**
- Emit + persist `live_impression/view_start/watch_duration/join/leave/like/comment/share/gift/skip/not_interested/report`; dedupe; reliable durations (wire a live heartbeat).
- Per-viewer watch-time store; admin live dashboard.
- Personalized ranking from the collected features.

**Phase 5 — Advanced ML recommendations**
- Only after enough event volume: learned models (two-tower / gradient-boosted ranking), online re-rank, safety/quality signals.

---

## Honest status one-liner
Live is **visually complete and data-plumbed**, but **not production-functional on the current plan** (Spark blocks the authoritative functions), **not scalable** (P2P, SFU dead), **not secure at the host layer** (no live-path authz), and **has no recommendation engine** (manual sort). The rules, indexes, gift integrity, and reconnection UX are the genuinely strong parts.
