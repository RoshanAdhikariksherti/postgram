# PHASE 2 — OPTION B BLUEPRINT: Self-hosted LiveKit as the Live SFU (design-only; no repo changes)

Goal: replace the host→N-viewer P2P mesh for Live media with a real SFU, using a
**self-hosted LiveKit server** driven by the first-class `livekit_client` Flutter SDK.
This is the escape hatch from Option A (`mediasoup_client_flutter`) if that package fails
to build or lacks target-platform support (see `PHASE2_SFU_BLUEPRINT.md` §8, §11).

**Status: DESIGN ONLY.** No `lib/`, `server/src/`, `functions/`, `pubspec.yaml`,
`package.json`, rules, or config was modified. Actual work needs an explicit go-ahead.

---

## 0. Why LiveKit is the *fallback*, and what changes vs Option A

| Dimension | Option A (mediasoup, existing server) | Option B (LiveKit, new service) |
|---|---|---|
| Server code reuse | Reuses `live_streaming_signaling.ts` (283 lines) + socket `live:*` events | **Does NOT reuse them** — LiveKit has its own WSS signaling; the socket `live:*` SFU path stays unused |
| Client dep | `mediasoup_client_flutter` (3rd-party, thin, spotty desktop) | `livekit_client` (official, maintained, **Android/iOS/Web/Windows/macOS/Linux**) |
| TURN (Phase 1 H3) | coturn wired separately, not applied to live peers | **Built into LiveKit** (`turn:` block, static-auth-secret) → solves live ICE relay for free |
| Infra | mediasoup worker inside the existing Node container (musl risk) | A **second service** (official `livekit/livekit-server` image) on the VPS |
| Simulcast / adaptive quality | hand-add later | built-in |
| Effort | wire client to existing events | stand up service + mint tokens + client Room |

**Core architectural point:** LiveKit replaces **only the media transport**. It does **not**
touch chat, gifts, wallets, `viewerCount`, or the Phase 1 server endpoints. Those stay on
Firestore + `server/src/live/*` exactly as designed. LiveKit carries video/audio; the app's
business layer is unchanged. This keeps Option B **additive and reversible**.

---

## 1. Ground-truth (re-verified this turn)

- No LiveKit dependency exists: `pubspec.yaml` has `flutter_webrtc: ^1.6.3`,
  `socket_io_client: ^3.1.6`, `http`, `firebase_auth` — **no `livekit_client`**.
  `server/package.json` has `mediasoup: ^3.15.5`, `socket.io` — **no `livekit-server-sdk`**.
- All six platform folders are present (`android ios linux macos web windows`), so desktop
  IS a shipped target. This is precisely the case where `livekit_client` is safer than
  `mediasoup_client_flutter` (whose Windows/desktop support is the Option-A risk).
- Auth already centralised: `io.use` middleware verifies the Firebase ID token from
  `socket.handshake.auth.token` and stores `socket.data.uid` (`index.ts:318-327`). HTTP
  endpoints reuse `verifyFirebaseToken(authHeader.slice(7))` (`index.ts:140,184`). The
  LiveKit token endpoint will follow the **same** Bearer pattern.
- Host authorization already exists on the SFU path at `live_streaming_signaling.ts:48`
  (`live_streams/{id}.hostUid === uid`) — the same Firestore check is reused to decide the
  LiveKit **grant** (publish vs subscribe-only).

---

## 2. Architecture

```
Flutter client                         Node signaling server (existing)        LiveKit server (NEW)
──────────────                         ────────────────────────────────        ────────────────────
host: Firebase token  ──POST /api/live/token──▶ verify uid + Firestore hostUid
                                              mint LiveKit AccessToken(identity=uid,
                                                  room=streamId, canPublish)  ──JWT──┐
viewer: Firebase token ─POST /api/live/token──▶ verify uid, grant subscribe-only     │
                                                                                     ▼
host: livekit_client Room.connect(wss://vps:7881, jwt) ── publish camera+mic ──▶ LiveKit SFU
viewer: Room.connect(wss, jwt) ── subscribe tracks ◀────────────────────────────┘
chat / gifts / viewerCount / heartbeat : UNCHANGED (Firestore + /api/live/* from Phase 1)
```

- **Room name = `streamId`.** One LiveKit room per live stream.
- **Identity = Firebase `uid`.** LiveKit participant identity is the uid (never client-supplied).
- **Grants minted server-side only** — the client can never self-issue publish rights.
- The existing socket.io connection stays alive for chat presence / P2P fallback; media moves
  to LiveKit's own WSS.

---

## 3. Server integration (`server/`) — NEW token endpoint + SDK

### 3.1 New dependency
`livekit-server-sdk` (npm) — provides `AccessToken`. No media runs in the Node process; it is
a pure JWT-minting library.

### 3.2 Env (new)
```
LIVEKIT_URL=wss://<vps-host>:7881      # client connects here (also used as issuer/audience)
LIVEKIT_API_KEY=<generated>
LIVEKIT_API_SECRET=<generated, ≥32 chars>
LIVEKIT_TOKEN_TTL=3600                  # seconds; live streams can outlast a token → refresh (§6)
```
`isProduction` guard (mirror `auth.ts` prod-guard style): refuse to boot the LiveKit path if
`LIVEKIT_API_SECRET` is missing/short in production.

### 3.3 `POST /api/live/token` — design snippet (illustrative, NOT written to repo)
```ts
// server/src/live/livekit_token.ts — DESIGN ONLY
// Mints a LiveKit access token bound to the verified Firebase uid and the
// Firestore-authoritative host role. Reuses the Phase 1 Bearer auth shape.
import { AccessToken } from 'livekit-server-sdk';
import admin from 'firebase-admin';
import { LiveHttpError } from './errors.js';

const LIVEKIT_URL = process.env.LIVEKIT_URL ?? '';
const LIVEKIT_API_KEY = process.env.LIVEKIT_API_KEY ?? '';
const LIVEKIT_API_SECRET = process.env.LIVEKIT_API_SECRET ?? '';
const TTL = Number(process.env.LIVEKIT_TOKEN_TTL || 3600);

export interface LiveKitTokenResult { url: string; token: string; canPublish: boolean; }

export async function mintLiveKitToken(
  uid: string,
  body: { streamId?: unknown },
): Promise<LiveKitTokenResult> {
  if (!LIVEKIT_URL || !LIVEKIT_API_KEY || !LIVEKIT_API_SECRET) {
    throw new LiveHttpError('failed-precondition', 'LiveKit is not configured.');
  }
  const streamId = typeof body?.streamId === 'string' ? body.streamId.trim() : '';
  if (!streamId || !/^[a-zA-Z0-9_-]{1,128}$/.test(streamId)) {
    throw new LiveHttpError('invalid-argument', 'streamId is required.');
  }

  // Firestore is the authority on who hosts a stream (same rule as the SFU path,
  // live_streaming_signaling.ts:48). A non-host viewer gets subscribe-only.
  const doc = await admin.firestore().collection('live_streams').doc(streamId).get();
  if (!doc.exists) {
    throw new LiveHttpError('not-found', 'Live stream not found.');
  }
  const d = doc.data();
  if (d?.status !== 'live' && d?.status !== 'scheduled') {
    throw new LiveHttpError('failed-precondition', 'Stream is not live.');
  }
  const isHost = d?.hostUid === uid;

  const at = new AccessToken(LIVEKIT_API_KEY, LIVEKIT_API_SECRET, {
    identity: uid,          // server-authoritative identity
    ttl: TTL,
  });
  at.addGrant({
    room: streamId,
    roomJoin: true,
    canPublish: isHost,                 // viewers: subscribe-only
    canPublishData: isHost,             // host may push data-channel (e.g. stream meta)
    canUpdateOwnMetadata: true,
  });

  return { url: LIVEKIT_URL, token: await at.toJwt(), canPublish: isHost };
}
```
Mount (same router style as Phase 1 `routes.ts`, after Bearer auth):
```ts
liveRoutes.post('/token', rateLimitUid(30, 60_000),
  handle((uid, b) => mintLiveKitToken(uid, b)));
```

### 3.4 Optional webhook (Phase 2b, not blocking)
`POST /api/livekit/webhook` (verify `Authorization` JWT signed with `LIVEKIT_API_SECRET`)
handles `room_started` / `room_finished` / `participant_joined` to mirror authoritative
`viewerCount`/`status` into Firestore. Useful because LiveKit knows real presence. Defer
unless the Phase 1 heartbeat/reaper proves insufficient.

---

## 4. Client integration (`lib/`) — `livekit_client`

### 4.1 New dependency
`livekit_client: ^2.x` (pin after the feasibility spike). Note: `livekit_client` depends on
`flutter_webrtc` internally, so the existing `RTCVideoRenderer` usage stays compatible.

### 4.2 `LiveLivekitService` — design skeleton (illustrative, NOT created)
```dart
// lib/features/live/services/live_livekit_service.dart — DESIGN ONLY
import 'package:livekit_client/livekit_client.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';

class LiveLivekitService {
  Room? _room;
  EventsListener? _roomListener;

  /// Fetch a server-minted token (never self-issued), then connect.
  Future<void> connect({
    required String apiUrl,     // https://<vps>
    required String streamId,
    required bool asHost,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in first.');
    final token = await user.getIdToken();
    final res = await http.post(
      Uri.parse('$apiUrl/api/live/token'),
      headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
      body: jsonEncode({'streamId': streamId}),
    );
    if (res.statusCode >= 400) throw Exception('livekit token failed: ${res.body}');
    final data = jsonDecode(res.body) as Map<String, dynamic>;

    final room = Room();
    await room.connect(data['url'] as String, data['token'] as String,
        // LiveKit handles ICE/TURN internally; no client iceServers needed here.
        );
    _room = room;

    if (asHost) {
      // Host publishes camera + mic. reuse the app's existing quality map.
      await room.localParticipant?.setCameraEnabled(
        enabled: true, options: CameraCaptureOptions(...)); // facing/quality from settings
      await room.localParticipant?.setMicrophoneEnabled(enabled: true);
    } else {
      // Viewer: render each subscribed remote track into the existing renderer.
      _roomListener = room.createListener()
        ..on<RoomEvent.trackSubscribed>((event) async {
          final track = event.participant.tracks[event.publication.sid]?.track;
          if (track is VideoTrack) onRemoteVideo?.call(track);
          if (track is AudioTrack) await track.play();
        });
    }
  }

  void Function(VideoTrack track)? onRemoteVideo;

  Future<void> disconnect() async {
    _roomListener?.close();
    await _room?.disconnect();
    _room = null;
  }
}
```

### 4.3 Screen wiring (host + viewer)
- `live_stream_viewer_screen.dart` / host broadcast screen: behind a new flag
  `AppConstants.useLiveLivekit`, choose `LiveLivekitService` (media) **instead of**
  `LiveWebRTCService` (P2P). Chat/gift/join/leave calls are unchanged (they already go to
  `/api/live/*` + Firestore snapshots from Phase 1).
- `VideoTrack` → `RTCVideoRenderer` via `track.render()` / `renderer.srcObject` — the same
  renderer the UI already mounts, so the video widget tree is untouched.
- Token refresh: LiveKit tokens expire (`ttl`). On `RoomEvent.reconnecting` with an auth
  failure, or a timer at `ttl-60s`, re-`POST /api/live/token` and `room.updateToken(...)`.

---

## 5. Networking / infra (must exist before LiveKit works)

1. **LiveKit server container** on the VPS: `docker run livekit/livekit-server` with a
   `livekit.yaml`. Single-node needs **no Redis**.
2. **Ports** (open in firewall):
   - `7881/tcp` — client WSS signaling + HTTP API.
   - `7883/tcp` — optional (TCP fallback / webhook if same host).
   - `50000-60000/udp` — RTC media (narrow via `rtc.port_range_start/end`; can be a single
     port with `rtc.port` if the firewall is tight).
   - `3478/udp` + TLS — only if using LiveKit's **embedded TURN** (`turn:` block).
3. **`ANNOUNCED_IP`** equivalent: set `rtc.use_external_ip: true` or explicitly
   `rtc.node_ip`/`rtc.bootstrap_retry_*` so SDP advertises the public IP (same class of bug as
   the mediasoup `127.0.0.1` default in Phase 2 §3.1).
4. **TLS**: `livekit_client` requires `wss://` in production; put LiveKit behind the existing
   reverse proxy (same host as `SIGNALING_URL`) on a subdomain or path, or terminate TLS in
   LiveKit with a cert.
5. **TURN (H3 win)**: enable `turn:` with `static_auth_secret` — LiveKit then serves TURN to
   mobile clients automatically, closing the Phase 1 "TURN creds ready but never applied to
   live peers" gap for the LiveKit media path.

Example `livekit.yaml` (design reference, NOT written to repo):
```yaml
rtc:
  tcp_port: 7881
  port_range_start: 50000
  port_range_end: 51000
  use_external_ip: true
keys:
  <LIVEKIT_API_KEY>: <LIVEKIT_API_SECRET>
turn:
  enabled: true
  static_auth_secret: <TURN_SECRET>
room:
  maxParticipants: 1000        # per-stream cap (replaces the missing mediasoup viewer cap)
  emptyTimeout: 300
  departureTimeout: 20
```

---

## 6. Coexistence, rollout & rollback

- **Flag** `AppConstants.useLiveLivekit` (`bool.fromEnvironment('USE_LIVE_LIVEKIT',
  defaultValue: false)`). Default OFF → today's P2P behavior is byte-for-byte unchanged.
- **Selection at go-live:** host `startBroadcast` / viewer open → if `useLiveLivekit` AND
  `/api/live/token` returns a token → use `LiveLivekitService`; else **fall back** to the
  existing P2P `LiveWebRTCService`. Surface "SFU unavailable, using peer mode" in the UI.
- **Token TTL vs long streams:** mint with `ttl` ≥ expected max stream length OR implement
  `room.updateToken` refresh (§4.3). Refresh is the correct long-term answer — do it in 2b.
- **Rollback = one flag** (`USE_LIVE_LIVEKIT=false`) → app returns to P2P; the LiveKit service
  and token endpoint stay harmless. No Firestore/rules change to revert.
- **Do not delete the P2P live path** until LiveKit is device-verified at target scale.

---

## 7. Verification gates

**Feasibility spike FIRST (before any integration code) — the whole phase is gated on this:**
1. `flutter pub get` with `livekit_client` pinned → confirm it resolves for **android, ios,
   web, windows, macos, linux** (the actual shipped targets). If a target is unsupported →
   stop and reassess (this is the same gate that could kill Option A, but LiveKit is far more
   likely to pass).
2. Stand up LiveKit on a test host; connect one publisher + one subscriber from a real device;
   verify two-way media.

**Static (this env):**
- Server: `cd server && npx tsc --noEmit && npm run build && npm test` — add
  `livekit_token.test.cjs`: host gets `canPublish:true`, viewer `false`; unknown streamId → 404;
  non-live → 409; no-config → 412/`failed-precondition`.
- Client: `flutter analyze lib/features/live` → `dart analyze lib` (0 in `lib/`; `test/` has
  ~56 pre-existing — do not claim 0 there).

**Runtime (device — NOT verifiable here; disclose as such):**
- 1 host + N viewers: host uplink stays ~constant as viewers grow (the entire point vs P2P).
- Viewer join latency; mute/unmute; camera flip; background→foreground resume; token expiry →
  `updateToken` reconnect; kill host → viewers see `room_finished` / fall back gracefully.
- Measure concurrent-viewer ceiling + VPS CPU/bandwidth per stream.

---

## 8. Risks & mitigations

| Risk | Mitigation |
|---|---|
| Extra service to operate (RAM, uptime, upgrades) | Official image + healthcheck; LiveKit is well-maintained. Add to existing VPS compose. |
| `livekit_client` version drift / breaking API | pin exact version after the spike; wrap in `LiveLivekitService` so churn is one file. |
| Token TTL shorter than a long broadcast | `room.updateToken` refresh (§4.3) — required before default-on. |
| Desktop target unsupported (unlikely, but check) | §7 spike step 1 gates it; LiveKit has native desktop libs. |
| Firewall/UDP range blocked on the VPS | narrow port range; TCP fallback port; embedded TURN as last resort. |
| VPS bandwidth now = Σ viewer downlinks | that is the SFU tradeoff vs P2P host-uplink; size the VPS, add `room.maxParticipants`. |
| Regression on working P2P live | flag + auto-fallback (§6); never delete P2P until device-proven. |

---

## 9. Effort surface (planning estimate, not a promise)

- **New deps:** `livekit_client` (pubspec), `livekit-server-sdk` (server/package.json).
- **Client:** `live_livekit_service.dart` (new), host + viewer screens (flag branch + token
  refresh), `app_constants.dart` (flag + `livekitUrl`/`liveApiBaseUrl` reuse).
- **Server:** `live/livekit_token.ts` (new), mount on the Phase 1 live router, env + prod
  guard; optional `livekit_webhook.ts` (2b).
- **Infra:** LiveKit container + `livekit.yaml`, open 7881/tcp + UDP range, TLS, embedded TURN.
- **Tests:** server token unit; client HTTP-stub + a LiveKit connect/integration test.

---

## 10. Definition of done (Phase 2 / Option B)

Live media flows host→LiveKit→viewers via `livekit_client`, tokens minted server-side and
role-bound to the Firestore hostUid, chat/gifts/viewerCount unchanged on the Phase 1 path,
embedded TURN live, `useLiveLivekit` flag with automatic P2P fallback, all static gates green,
and **device-verified** that host uplink stays flat as viewers grow with token refresh working.
Until a device run, every claim is "code-complete, not device-verified".

---

## 11. Recommendation vs Option A

- **Choose Option B (LiveKit)** when: desktop/Windows must work, you want TURN + simulcast +
  reliability for less custom code, and you accept running one more container. Given this repo
  ships **all six platforms** and has had offline native-build pain, LiveKit is the **lower-risk
  default** for a real SFU.
- **Choose Option A (mediasoup)** when: you must reuse the existing `live_streaming_signaling.ts`
  and keep media inside the current Node process, and the `mediasoup_client_flutter` spike
  passes for every target.
- Both keep the P2P path as fallback and both leave the Phase 1 business layer (gifts/wallet/
  counts/chat) untouched. They are **interchangeable behind a flag** — the client `LiveSfuService`
  / `LiveLivekitService` seam and the `/api/live/token`-style minting endpoint make A→B or B→A a
  service swap, not a rewrite.

**Order of operations:** run the §7 LiveKit feasibility spike (pub-get for all targets + one
device room) **before** writing integration code. If it passes, Option B is the recommended
Phase 2 path; Option A becomes the "reuse existing server" alternative.
