# audit_live.md — Live Streaming module

Data layer real (Firestore). Streaming is real code but **P2P + needs a server**; all media/realtime/gift fan-out is NEEDS-RUNTIME-TEST. `live_extra_screens.dart` contains exactly two public Screen classes: GoLiveScreen (`:33`), LiveScheduleScreen (`:1812`).

## SECURITY REMEDIATION (2026-12-22) — Phase 1–4 complete

All three verified HIGH vulnerabilities (rtc_peers open double-match, gift points minting, viewerCount manipulation) plus chat validation are remediated. Emulator-verified: **23/23 live-streaming security tests + 13/13 regression tests pass**; `flutter analyze lib/features/live` 0 errors/warnings (58 pre-existing `prefer_const` infos, mostly `live_overlays.dart`); `node --check` on functions OK. **NOT deployed to production** (rules, functions, wallet schema — all pending explicit approval; Spark plan blocks Cloud Functions deploy anyway).

### A. rtc_peers overlapping match — FIXED (EMULATOR VERIFIED)
- **Root cause:** broad `match /rtc_peers/{peerId} { allow read, create, update, delete: if isAuthenticated(); }` OR-unioned with the scoped block; Firestore ORs overlapping matches → open rule won → any signed-in user could read/overwrite/delete any stream's SDP/ICE.
- **Fix:** broad block removed (grep: only one `match /rtc_peers/{viewerUid}` remains, `firestore.rules:2917`). Scoped rules: viewer creates/updates only own doc (`viewerUid == request.auth.uid` + `canAccessStream()`, key allowlists, SDP schema-validated `isValidSdp`); host writes only `offer`/`status`/`updatedAt`; `hostCandidates` create host-only, `viewerCandidates` create viewer-own; delete owner-or-host. SDP ≤64KB, ICE candidate ≤2KB, sessionId ≤128 enforced.
- **Tests:** RTC-1..RTC-8 (authorized host/viewer, unrelated user, unauthenticated, forged identity, offer overwrite, cross-stream/private).

### B. Gift points minting — FIXED (rules EMULATOR VERIFIED; function STATICALLY VERIFIED — NEEDS-INFRASTRUCTURE to deploy)
- **Root cause:** client wrote `gifts` docs with arbitrary `points`, no wallet debit/balance check (`sendGift` old `:601-636`, old rules `:2774-2784`).
- **Fix:** `gifts`, `gift_idempotency`, `wallets/{uid}(+/transactions)` and `gift_catalog` are now server-only (`allow write: if false`) in `firestore.rules:2892-2905, 2989-3005`. Trusted `sendLiveGift` HTTPS Callable (`functions/liveStreaming.js`, exported via `functions/index.js:973`): authoritative catalog lookup (hardcoded TRUSTED_GIFT_CATALOG + optional `gift_catalog/{id}` overrides, client points strictly ignored), Firestore transaction atomically debits sender wallet + creates debit/credit ledger txns + credits host wallet (`earningsBalance`/`totalEarned`) + creator lifetime ledger + gift event + fan-out chat line, with idempotency-key doc (8–128 chars, owner-checked) blocking replays; validates stream is live/allowGifts/public and blocks host self-gifting. Dart `LiveStreamRepository.sendGift` (`:626-660`) calls the callable with generated idempotencyKey; gift animation/realtime fan-out preserved (gift + chat docs written by the function).
- **Tests:** GIFT-1..GIFT-4 (forged points, host direct create, wallet read/write isolation, idempotency closure). Function logic unit-testable via exported `processSendLiveGift` but not emulator-covered (emulator here is rules-only).
- **Deploy blocker:** Firebase Spark plan — Callable/Scheduled Functions cannot deploy without Blaze. Until deployed, **sending gifts will fail at runtime** (function not found). Needs-INFRASTRUCTURE.

### C. viewerCount/peakViewers manipulation — FIXED (EMULATOR VERIFIED)
- **Root cause:** `allow update: if isAuthenticated() && affectedKeys().hasOnly(['viewerCount','peakViewers'])` — any auth could set arbitrary values.
- **Fix:** counts now server-authoritative. Rules (`firestore.rules:2821-2847`): create must start at 0; host update cannot touch `viewerCount`/`peakViewers` (sole exception: scheduled→live transition at 0); `viewers/{uid}` presence docs server-only. Trusted Callables `joinLiveStream`/`leaveLiveStream`/`heartbeatLiveViewer` do transactional, idempotent count updates (duplicate join refreshes `lastSeenAt` only, leave floors at 0, `peakViewers` never decreased) and `cleanupStaleLiveViewers` scheduled function (every 5 min, stale = 5 min heartbeat) removes dead sessions. Dart `joinStream`/`leaveStream` (`live_stream_repository.dart:486-500`) call the Callables.
- **Tests:** VIEW-1..VIEW-5. Scheduled cleanup also NEEDS-INFRASTRUCTURE (Blaze) to deploy.

### D. Live chat validation — FIXED (EMULATOR VERIFIED)
- **Root cause:** no text bound/type validation/rate limit.
- **Fix:** `firestore.rules:2862-2887` chat create: exact key allowlist, `userId == auth.uid`, username ≤64, photoUrl ≤1024, non-empty trimmed text ≤500, `kind in ['message','emoji','follow']` (forged `gift` kind denied — gift fan-out is server-only), `sentAt == request.time`, `allowComments`/host check, 1-msg/second rate limit via atomically-batched `chat_rate/{uid}` doc (`getAfter` == `request.time`); update/delete denied. Dart `sendChatMessage` (`:508-551`) validates and commits msg+rate in one batch.
- **Tests:** CHAT-1..CHAT-6 (valid, empty/oversized, spoofed userId/forged kind/extra fields, allowComments=false, rate-limit/spam, unauthenticated).

### Regression safety
Pre-existing messaging/conversation unread-counter suite still **13/13 PASS** (`rules-tests/firestore.rules.test.mjs`), confirming unrelated permissions intact.

### Evidence
- `firebase emulators:exec --only firestore --project demo-postgram "node live_streaming.rules.test.mjs"` → `23/23 live streaming rules tests passed.`
- `firebase emulators:exec --only firestore --project demo-postgram "node firestore.rules.test.mjs"` → `13/13 rules tests passed.`
- `flutter analyze lib\features\live` → 58 issues, all `info`-level `prefer_const` (pre-existing; none in security-changed paths).
- `node --check functions/liveStreaming.js functions/index.js` → OK.

### Classification
- rtc_peers fix: EMULATOR VERIFIED
- gift/wallet rules + chat + viewer rules: EMULATOR VERIFIED
- sendLiveGift/join/leave/heartbeat/cleanup function logic: STATICALLY VERIFIED, NEEDS-INFRASTRUCTURE (Spark plan blocks deploy; runtime gift flow NEEDS-RUNTIME-TEST after deploy)
- Remaining risks: functions not deployed (gifts/join/leave will fail at runtime until deploy or a rules-only interim); `wallets` docs must be provisioned for gift senders (no wallet top-up flow exists yet — gift sending has no funded source: document as open product gap); rules file not deployed to prod; CRLF/LF churn in `firestore.rules` noted by git.


## Status table
| Screen | Route | Reachable | Status |
|---|---|---|---|
| LiveStreamsScreen | /live (`app_router:883`) | Y (nav tab `responsive_shell.dart:92,159,215`) | **COMPLETE** (live-tab shell; embeds viewer) |
| LiveStreamViewerScreen | /live/:liveId (`:911`) | Y (notifications, swipe) | **NEEDS-RUNTIME-TEST** (real RTC watch + real chat/gift) |
| GoLiveScreen | /live/go (`:889`), /live/:liveId→'go' (`:905`) | Y (live tab, viewer, schedule) | **NEEDS-RUNTIME-TEST** (real createStream + startBroadcast) |
| LiveScheduleScreen | /live/schedule (`:894`) | Y (live tab menu) | **COMPLETE** |
| LiveSummaryScreen | /live-summary (`:1553`) | Y (from GoLive end) | **PARTIAL** (replay aspirational) |
| LiveInviteGuestsScreen | /live-invite-guests (`:1558`) | Y (GoLive broadcast) | **PARTIAL** (invite real; co-host WebRTC absent) |

## Key verified findings (file:line)
- **Repository real Firestore** (`live_streams` + `chat`/`gifts`/`invites`/`rtc_peers`): createStream `live_stream_repository.dart:54-94`, goLive `:97`, heartbeat `:203`, endStream `:215`, join/leave `:493-507`, sendChatMessage `:514`, sendGift batch `:601-636`, streamViewers from `rtc_peers` `:559-597`. No mock layer.
- **WebRTC real but P2P mesh, SFU NOT wired.** `live_webrtc_service.dart` `createPeerConnection:683`, `getUserMedia:182`, one RTCPeerConnection per viewer (host uploads N copies) `:34,48`, offer/answer/ICE `:311-340,459-490`. App emits `live:host/watch/relay-*` → `server/src/sfu/live_p2p_signaling.ts:48-106`; the mediasoup SFU (`server/src/sfu/live_streaming_signaling.ts`) is never called from the live path (only unused `live:resume-consumer` `signaling_client.dart:420`).
- **VERIFIED signaling OFF by default** → Firestore P2P signaling fallback (`_tryConnectSocket:121-128` → `_usingFirestoreSignaling=true:148`); `SIGNALING_URL` empty (`app_constants.dart:6-8`).
- **VERIFIED SECURITY — `rtc_peers` open double-match (HIGH) → FIXED (see remediation section above; EMULATOR VERIFIED).**
- **VERIFIED SECURITY — gift/coin abuse (HIGH) → FIXED (rules EMULATOR VERIFIED; sendLiveGift function NEEDS-INFRASTRUCTURE/Spark).** Old behavior: client-supplied `points` written directly with no wallet debit.
- **VERIFIED SECURITY — fake popularity (HIGH) → FIXED (EMULATOR VERIFIED).** Old behavior: any-auth could set `viewerCount`/`peakViewers` arbitrarily; now server-authoritative via join/leave Callables.
- **Chat validation (MEDIUM) → FIXED (EMULATOR VERIFIED):** key allowlist, ≤500 chars, kind whitelist, 1 msg/s rate limit.
- **TikTok widgets are NOT fake (good news vs the flagged risk).** `TikTokLiveChat` renders real Firestore `chat`/`gifts` (`live_tiktok_chat.dart:197-300,83-85` fed by `live_stream_providers.dart:42-57`); no canned messages/usernames/viewer numbers. Only "fake" = legitimate optimistic local gift preview `username:'You',id:'local_…'` (`:425-436`). Gift/emoji overlays are real animation components (`live_gift_burst.dart:32-68`, `live_emoji_rain.dart:122-177`).
- **OVERCLAIMS (mock-ish):** (1) "Green Screen / Background Blur / AR / Makeup" effects map to `original` (no-op) or a `ColorFilter.matrix` tint (`live_tiktok_effects.dart:353-374`) — they do NOT blur/chroma-key/AR and do not alter the outgoing RTP track (`live_effects.dart:344-374`). (2) "Replay will appear once processed" (`live_summary_screen.dart:206-208`) but there is **no recording/streamUrl** (model field never written). (3) guest co-hosting is invite-notification only — `_allowGuests` toggle (`live_extra_screens.dart:1141`) is **not persisted** (not in createStream field lists `:68-91,446-459`) and no co-host WebRTC exists.
- **Dead/unused overlays:** `live_overlays.dart` implements ~19 overlay widgets but only 3 are instantiated (liveBadge, viewerCounter, lowerThird — `live_stream_viewer_screen.dart:232-262`, `live_extra_screens.dart:304-329`); GoalBar/Countdown/Pip/MultiCam/SplitScreen/ScreenShare/SocialHandle/StreamStarting-Ending/AnimatedBackground/AnimatedNameTag are unused (`:473,644,936,1083,1548,1678,1853,1976,2133,2219,2343`).
- **Dead action:** GoLive setup-screen "Invite guests" guarded by `if (_live && …)` inside the **not-live** scaffold (`live_extra_screens.dart:912-913`, after early return `:893`).
- **States:** all screens have loading/error/empty (`live_streams_screen.dart:117-156`; viewer connecting/mediaReady/ended/retry `:337-460,805-885`; GoLive preview/live/ending `:893-988`; schedule `:1887-1933`; summary `:103-116`; invite `:207-274`).
- **Theme:** hardcoded hex in LiveStreamsScreen `:13-19`, Viewer `:30-32`, Summary `:21-24`, Invite `:27-30`; mixed in GoLive (`_violet:30` + palette `:668,790`) and Schedule (`:1854,2055`).
- **Quality:** strong disposal (viewer `live_stream_viewer_screen.dart:462-485`, GoLive `live_extra_screens.dart:583-600`, webrtc bounded `pc.close().timeout(5s)` `live_webrtc_service.dart:778,793` + serialized session queue `:133-137`), generation-token guards against stale async joins (`live_stream_viewer_screen.dart:78,169,342,414`), mounted guards pervasive, no hardcoded uid.
- **Indexes present (adequate):** 5 `live_streams` composites (`firestore.indexes.json:32,50,68,780,794`) match streamLiveNow/streamScheduled/getHostHistory; `streamByHost` auto-served.
- **Duplication:** 4 parallel WebRTC stacks (`live_webrtc_service.dart`, `calls/group_webrtc_service.dart`, `voice_calling/webrtc_service.dart`, `video_calling/one_to_one_call_screen.dart` inline) all sharing SignalingClient + AppConstants.defaultIceServers.

## Verdict
Data layer is real and production-grade (discovery, schedule, go-live lifecycle, presence, chat, gifts, invites, summary metrics, correct indexes); TikTok-style widgets are genuinely Firestore-backed (no fake viewers/chat — the flagged risk is clean). The three VERIFIED security holes + chat validation are now remediated and emulator-tested (see top section); nothing deployed to production. Still open: **(1) functions deploy blocked by Spark plan** (gifts/join/leave fail at runtime until deployed), **(2) streaming is P2P-only out-of-box** (SIGNALING_URL empty → Firestore fallback; mediasoup SFU not wired) and media flow is NEEDS-RUNTIME-TEST; **(3) overclaims** — Green-Screen/Blur/AR/Makeup are cosmetic tints/no-ops, "Replay" unimplemented, guest co-hosting is notify-only, ~15 overlay widgets dead. UI polish, SFU migration and dead-code cleanup deliberately NOT started (security-first task scope).
