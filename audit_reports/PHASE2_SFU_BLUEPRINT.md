# PHASE 2 BLUEPRINT — Activate the mediasoup SFU for Live (design-only; no repo changes)

Goal: stop Live from running on host→N-viewer P2P mesh; route media through the
existing mediasoup SFU so one host upload fans out to many viewers.

**Status: DESIGN ONLY.** No `lib/`, `server/src/`, `functions/`, rules, config, or
`pubspec.yaml` was modified. Actual work needs an explicit go-ahead.

---

## 1. Ground-truth correction (read this first)

The Phase 1 audit slightly overstated SFU usage. Re-verified against the client:

- **The mediasoup SFU is 100% unused by the shipped app — for Live AND group calls.**
  - `server/src/sfu/live_streaming_signaling.ts` (283 lines) is a complete SFU live path (host `live:start`→`live:produce`, viewer `live:join`→`live:consume`, `live:create-transport`/`connect-transport`/`resume-consumer`, cleanup, **Firestore host authz at `:48`**) — wired in `index.ts:315` but the client never emits these events.
  - `lib/features/calls/services/group_webrtc_service.dart` is **also P2P mesh** (`createOffer`/`addTrack` per peer + `sendGroupOffer/Answer/Ice` relay, `:97-134,216-234`) — it does NOT call the SFU `group:produce/consume` either.
- **The client SFU scaffolding is dead code:** `signaling_client.dart` defines `startLive` (`:378`), `joinLive` (`:382`), `createLiveTransport` (`:384`), `connectLiveTransport` (`:389`), `produceLive` (`:399`), `consumeLive` (`:414`), `resumeLiveConsumer` (`:429`) and group equivalents (`:341,356`) — **zero callers** in `lib/`.
- **There is no Dart mediasoup `Device` anywhere.** `flutter_webrtc` exposes only `RTCPeerConnection`; mediasoup needs a Device that turns a local `MediaStreamTrack` into `rtpParameters` for `produce` and consumes via `rtpParameters` — which the SFU server expects (`live_streaming_signaling.ts:164,194`). The old `server/lib/.../live_webrtc_service.dart` stub admitted this ("Real Mediasoup integration requires a 'Device' class equivalent in Dart", empty `{}` params).

**Consequence:** Phase 2 is **not** flipping the client onto existing SFU events. It requires adding a **mediasoup client engine** to Flutter and driving the existing (compatible) server signaling with it. The socket plumbing exists; the media-engine plumbing does not.

---

## 2. Architecture decision

| Option | What | Pros | Cons | Verdict |
|---|---|---|---|---|
| **A. `mediasoup_client_flutter`** (pub.dev) + drive existing server SFU events | Add the package; write a `LiveSfuService` that uses its `Device`/`Transport`/`Producer`/`Consumer`; map onto the current `live:*` socket events | Reuses the 283-line server SFU already built + host-authz; no new infra | New native dep (must resolve offline / `flutter pub get` + NDK build); must match server's custom event names via an adapter | **Recommended** |
| **B. Self-hosted LiveKit** | Replace media layer with LiveKit server + `livekit_client` Flutter SDK (first-class, maintained) | Least custom signaling; robust SFU + simulcast + TURN built in | Discards the mediasoup work; new server to deploy/scale; bigger change | Fallback if A's dependency can't build in this env |
| **C. Hand-roll a Dart Device on `flutter_webrtc`** | Implement DTLS/SRTP RTP-parameter negotiation manually | No new package | High effort, fragile, easy to get RTP mapping wrong | Not recommended |

Proceed with **A**, keep the current P2P path as a fallback (§5), and note **B** as the escape hatch if `mediasoup_client_flutter` fails to build (this org has had offline/native-build issues before).

---

## 3. Server-side readiness + required fixes (with refs)

The SFU server is close to usable but has Phase-1-flagged gaps that MUST be fixed before it can carry Live:

1. **`ANNOUNCED_IP`** — `live_streaming_signaling.ts:112` defaults to `127.0.0.1`; set the VPS public IP via env or ICE is unreachable. (Also `group_call_signaling.ts:148`.)
2. **mediasoup worker init is fire-and-forget** — `index.ts:289` `sfu.initialize().catch(...)`. On failure `isReady()` false and `live:start` returns `'SFU Router unavailable'` (`:52`). Add a readiness gate + retry; surface SFU-down to clients so they can fall back to P2P.
3. **Single worker** — `mediasoup_server.ts:20` one worker = one core. For concurrency, spawn `os.cpus().length` workers and round-robin routers (Phase-2b scale item; not blocking first ship).
4. **No input validation on SFU handlers** — `live:produce`/`live:consume`/`live:create-transport` pass `kind`/`rtpParameters`/`rtpCapabilities`/`direction` straight to mediasoup (`:106,156,179`). Add shape/type checks (the P2P path has `readSdp`/`readIce`; mirror that discipline).
5. **No per-stream viewer cap** — `stream.viewers` grows unbounded (`:82-86`); add a max (e.g. 500) + reject.
6. **`live:consume` rtpCapabilities trust** — `router.canConsume` is checked (`:190`), good; keep it.
7. **Simulcast / bandwidth** — router codecs are VP8+opus single-layer (`mediasoup_server.ts:44-61`); add simulcast/SVC later for adaptive quality. Not blocking.
8. **Cleanup on host disconnect** — `handleCleanup`/`closeStream` (`:255-282`) already close transports + `removeRouter`; verify no leaked routers under churn.

Server event contract the client must satisfy (unchanged, already correct):
- `live:start {streamId,title}` → `{rtpCapabilities}` (Device.load input)
- `live:join {streamId}` → `{rtpCapabilities, producers[], title, hostUid}`
- `live:create-transport {streamId,direction}` → `{id,iceParameters,iceCandidates,dtlsParameters}`
- `live:connect-transport {streamId,transportId,dtlsParameters}` → `{success}`
- `live:produce {streamId,transportId,kind,rtpParameters}` → `{id}`; broadcasts `live:new-producer`
- `live:consume {streamId,transportId,producerId,rtpCapabilities}` → `{id,producerId,kind,rtpParameters}`
- `live:resume-consumer {streamId,consumerId}` → `{success}`

---

## 4. Client-side design — `LiveSfuService` (new, behind flag)

A new service next to `live_webrtc_service.dart`, built on `mediasoup_client_flutter`
`Device`, reusing the existing `SignalingClient` socket (the dead `*Live` methods get
real callers). Illustrative skeleton (design only):

```dart
// lib/features/live/services/live_sfu_service.dart  (DESIGN — not created)
import 'package:mediasoup_client_flutter/mediasoup_client_flutter.dart'; // NEW dep
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:postgram/features/voice_calling/services/signaling_client.dart';

class LiveSfuService {
  late final Device _device;
  Transport? _sendTransport;            // host
  final Map<String, Transport> _recvTransports = {}; // viewer
  final Map<String, Producer> _producers = {};
  final Map<String, Consumer> _consumers = {};
  MediaStream? _localStream;
  RTCTrackEvent? _remoteTrack;          // viewer sink -> renderer

  Future<void> loadDevice(Map<String, dynamic> routerRtpCapabilities) async {
    _device = Device();
    await _device.load(
      deviceRtpCapabilities: RtpCapabilities.fromMap(routerRtpCapabilities),
      deviceRtpParameters: null, // client computes
    );
  }

  // ---- HOST ----
  Future<void> startHost(String streamId, MediaStream local) async {
    _localStream = local;
    final t = await _signal.createLiveTransport(streamId, 'send'); // -> id/ice/dtls
    _sendTransport = await _device.createSendTransport(t);
    _sendTransport!.onConnect = (p) => _signal.connectLiveTransport(streamId, p.id, p.dtlsParameters);
    _sendTransport!.onProduce = (kind, rtp) => _signal.produceLive(streamId, _sendTransport!.id, kind, rtp);
    for (final track in local.getAudioTracks()) {
      final p = await _sendTransport!.produce(track: track); _producers[p.id] = p;
    }
    for (final track in local.getVideoTracks()) {
      final p = await _sendTransport!.produce(track: track); _producers[p.id] = p;
    }
  }

  // ---- VIEWER ----
  Future<void> watch(String streamId) async {
    final info = await _signal.joinLive(streamId);                 // producers[]
    await loadDevice(info['rtpCapabilities']);
    final t = await _signal.createLiveTransport(streamId, 'recv');
    final recv = await _device.createRecvTransport(t);
    recv.onConnect = (p) => _signal.connectLiveTransport(streamId, p.id, p.dtlsParameters);
    for (final prod in (info['producers'] as List)) {
      final c = await recv.consume(
        producerId: prod['producerId'],
        rtpCapabilities: _device.rtpCapabilities,
      );
      await _signal.resumeLiveConsumer(streamId, c.id);
      _consumers[c.id] = c;
      c.onTrack = (e) { _remoteTrack = e; onRemote?.call(e.streams.first); };
    }
  }
}
```

Notes:
- `SignalingClient.createLiveTransport/connectLiveTransport/produceLive/consumeLive/resumeLiveConsumer/startLive/joinLive` already exist (`:378-432`) — they become the transport layer; wire them to return parsed acks (they use `emitWithAck`, matching the server `callback(...)` style).
- `mediasoup_client_flutter` internally uses the same `flutter_webrtc` engine, so renderers (`RTCVideoRenderer`) keep working; the viewer's `onTrack` stream feeds the existing renderer in `live_stream_viewer_screen.dart`.
- Reuse `TurnCredentialsService.resolveIceServers()` (already used by group/voice) for the transport ICE — but mediasoup WebRtcTransport ICE comes from the **server** (`iceCandidates`), so TURN is a server-side coturn concern (Phase 1 H3), not client iceServers here.

---

## 5. Coexistence & rollout (flag + fallback)

- New flag `AppConstants.useLiveSfu` (`bool.fromEnvironment('USE_LIVE_SFU', defaultValue:false)`).
- Host `startBroadcast`: if `useLiveSfu` and SFU `isReady()` → `LiveSfuService.startHost`; else fall back to the current P2P `LiveWebRTCService`. Viewer likewise.
- Server signals SFU readiness on connect (extend `live:host-ready`/`live:join` ack with `sfuReady`), so the client auto-degrades to P2P if the SFU worker failed.
- Ship behind flag; soak on device; then default on; then remove the P2P live path (no dead code) once SFU is proven — or keep P2P as an explicit degraded mode (decide with user).

---

## 6. Networking prerequisites (must exist before SFU works)

1. VPS with **public IP** + `ANNOUNCED_IP` set; `RTC_MIN_PORT/RTC_MAX_PORT` UDP range open in the firewall (`mediasoup_server.ts:14-23`).
2. **coturn** reachable for fallback relay (Phase 1 H3) — mediasoup clients still need outbound UDP; TURN applies to the browser/mobile ICE if symmetric NAT.
3. mediasoup native worker binary must run in-container: the Dockerfile uses `node:22-alpine`; mediasoup prebuilt workers are glibc-based and **historically fail on musl** — likely need `node:22-slim` (Debian) + build toolchain, or pin a musl build. **Verify early** — this is the single biggest feasibility risk for Option A's server side.

---

## 7. Verification gates

**Static (this env):**
- `cd server && npx tsc --noEmit && npm run build && npm test` (add `live_streaming_signaling` unit tests with a mocked router; none exist today).
- `flutter pub get` (confirms `mediasoup_client_flutter` resolves) → `flutter analyze lib/features/live` → `dart analyze lib` (0 in `lib/`).
- Windows build sanity: `flutter build windows --release` (mediasoup_client_flutter platform support must include the target; **check the package's supported platforms** — many are Android/iOS/Web only; **desktop/Windows support is a real risk**).

**Runtime (device — NOT verifiable here, disclose as such):**
- 1 host + N viewers: host uploads ONE encoded stream; server fans out consumers; host uplink ~constant as viewers grow (the whole point vs P2P).
- Viewer join latency, no audio/video, mute/unmute, camera flip, reconnect after SFU drop → P2P fallback.
- Measure concurrent-viewer ceiling + CPU/bandwidth per stream.

---

## 8. Risks & rollback

| Risk | Mitigation |
|---|---|
| `mediasoup_client_flutter` doesn't build / no target-platform support (esp. Windows/desktop) | **Gate the whole phase on a 1-hour spike** to `flutter pub get` + build a hello-SFU. If it fails → pivot to Option B (LiveKit) or keep P2P+cap. |
| mediasoup worker fails on alpine/musl | switch base image to Debian-slim + toolchain; test in CI before rollout |
| SFU single-machine concurrency ceiling | multi-worker (§3.3), then horizontal SFUs with a router→node map (later) |
| Signaling mismatch (custom event names vs package defaults) | thin adapter in `SignalingClient` (already event-shaped) |
| Regression on working P2P live | flag + auto-fallback (§5); never delete P2P until SFU proven on device |

Rollback = set `USE_LIVE_SFU=false` → app uses the existing P2P path unchanged.

---

## 9. Effort surface (planning estimate, not a promise)

- **New dep:** `mediasoup_client_flutter` (pubspec) — feasibility-gated.
- **Client:** `live_sfu_service.dart` (new), `signaling_client.dart` (wire the dead `*Live` methods to return acks), `live_webrtc_service.dart` + host/viewer screens (flag branch + fallback), `app_constants.dart` (flag).
- **Server:** `live_streaming_signaling.ts` (validation + caps + readiness), `mediasoup_server.ts` (multi-worker), `index.ts` (readiness gate), Dockerfile (base image), new SFU tests.
- **Infra:** VPS UDP ports, `ANNOUNCED_IP`, coturn, non-musl image.

---

## 10. Definition of done (Phase 2)

Live media flows host→SFU→viewers via `mediasoup_client_flutter` driving the existing
`live:*` signaling, with SFU-readiness auto-fallback to P2P, input validation + viewer caps
+ correct `ANNOUNCED_IP`, all static gates green, and **device-verified** that host uplink
stays flat as viewer count grows. Until a device run, every SFU claim is "code-complete,
not device-verified".

---

## 11. Honest recommendation

Phase 2 is a **medium-large, dependency-risky build**, not a config flip — because the SFU
has never had a client. Before writing code, run the §7 **feasibility spike** on
`mediasoup_client_flutter` for the actual target platforms (Android + iOS + Windows). If the
package lacks a needed platform, prefer **Option B (LiveKit)** over hand-rolling a Device.
This ordering protects the working P2P live path and the no-dead-code rule.
