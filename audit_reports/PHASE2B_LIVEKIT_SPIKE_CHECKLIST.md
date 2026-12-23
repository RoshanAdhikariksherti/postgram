# PHASE 2 / OPTION B — LiveKit FEASIBILITY-SPIKE CHECKLIST (design-only; no repo changes)

Purpose: a **bounded, throwaway verification** run *before* any Phase 2 Option B
integration code is written. It answers one question: *can `livekit_client` resolve, build,
and carry a real device room on this project's actual six targets?* If it passes → Option B
is unblocked. If it fails → keep the P2P live path (or revisit Option A).

**This is a spike, not a feature branch.** Nothing here modifies `postgram`'s `pubspec.yaml`,
`lib/`, `server/`, or platform configs. All experiments run in a **separate throwaway Flutter
project** (or a `git stash`-ed scratch clone). The postgram repo stays clean.

---

## 0. Known facts (grounded this turn — do not re-derive)

- `postgram` pins **Dart `>=3.8.0 <4.0.0`**, **Flutter `>=3.32.0`** (`pubspec.yaml:7-8`) —
  far above LiveKit's floor (`flutter 3.3.0+`, iOS min `12.1`). **No version-floor blocker.**
- `postgram` pins **`flutter_webrtc: ^1.6.3`**.
- `permission_handler: ^11.1.0` already present (`pubspec.yaml:27`) → LiveKit's bluetooth/
  headset recommendation is already satisfied.
- `livekit_client` current = **2.16.0**, official platforms = **Android, iOS, Linux, macOS,
  web, Windows** (all six, confirmed from pub.dev metadata). This is the headline advantage
  over Option A's `mediasoup_client_flutter`.
- `livekit_client` dependencies include **`flutter_webrtc`, `dart_webrtc`, `livekit_ffi`** →
  the **#1 spike risk** is a `flutter_webrtc` version conflict with the repo's `^1.6.3`.
- LiveKit requires **`LiveKitClient.initialize()` once at startup, before any WebRTC API**
  (sets WARP / zero-playout / FlexFEC field trials). postgram already initialises
  flutter_webrtc elsewhere → **init-order interaction must be checked.**
- LiveKit renders via its **`VideoTrackRenderer(track)`** widget, not raw
  `RTCVideoRenderer`/`RTCVideoView` → the render layer is **not** 100% drop-in; note it.
- LiveKit ships **`ConnectionCheck`** (`checkWebsocket` / `checkWebRTC` / `checkTURN`) —
  use it for the device-room step instead of hand-rolled probes.

---

## 1. Time-box & scope guard

- [ ] Time-box the spike (e.g. ≤ 1 focused session). Stop on first hard blocker and record it.
- [ ] Do the work in a **new** project: `flutter create lk_spike` (same Flutter SDK as postgram).
      **Never** add `livekit_client` to postgram's `pubspec.yaml` during the spike.
- [ ] Record the exact `flutter --version` / Dart SDK used, so results are reproducible.
- [ ] Success = the §2–§4 gates pass on **the targets postgram actually ships**. Partial
      platform coverage is a decision input, not an automatic pass.

---

## 2. Gate A — dependency resolution on all six targets (cheapest, do first)

Run in `lk_spike` (mirror postgram's pins so the conflict test is real):

- [ ] `flutter pub add livekit_client` → note the resolved version (expect `^2.16.0`).
- [ ] Add `flutter_webrtc: ^1.6.3` to the spike too, then `flutter pub get`.
      **Pass = pub resolves both without a version-conflict error.**
- [ ] If pub reports a `flutter_webrtc` conflict, capture the exact constraint
      `livekit_client` requires and record the delta vs `^1.6.3`. Decide:
      - [ ] Can postgram bump `flutter_webrtc` to the livekit-required range? (Check the
            repo's own `flutter_webrtc` API usage still compiles — it is used by voice/group/
            live P2P today, so a bump is a real regression surface, not free.)
      - [ ] Or is a `dependency_overrides` needed? (Fragile — flag it; do NOT ship overrides.)
- [ ] `dart pub deps` → confirm no duplicate/incompatible WebRTC engine.
- [ ] Web target note: `livekit_client` on web pulls `dart_webrtc`/`flutter_web_plugins`;
      confirm `flutter build web` resolves (no native FFI needed on web).

**Gate A result:** ☐ pass ☐ pass-with-bump ☐ conflict-no-fix → if no fix, spike stops → keep P2P.

---

## 3. Gate B — build/link per platform (native libs are the risk)

A package can resolve but fail to *build* (FFI, native libs, toolchain). Build the spike app
for each target postgram ships. Record pass/fail + first error per row.

- [ ] **Android** — `flutter build apk --debug` (NDK fetches `livekit_ffi`/webrtc AARs).
- [ ] **iOS** — `flutter build ios --no-codesign`. Check the spike Podfile sets
      `platform :ios, '12.1'` (LiveKit min); note pod install time.
- [ ] **web** — `flutter build web`.
- [ ] **Windows** — `flutter build windows`. Needs **Visual Studio 2019+ C++ desktop**
      workload; confirm `livekit_ffi` DLLs link. (postgram ships `windows/`, so this matters.)
- [ ] **macOS** — `flutter build macos` (if a Mac is available; else mark untested).
- [ ] **Linux** — `flutter build linux` (if a Linux host is available; else mark untested).
- [ ] For any target that **cannot be built in this environment**, mark **"untested here —
      must verify in CI/on-device"**, do NOT mark pass. (Honesty rule.)

**Gate B result:** ☐ all-buildable ☐ some-buildable-rest-untested ☐ a-shipped-target-fails.

---

## 4. Gate C — one real device room (proof it carries media)

Stand up a **throwaway** LiveKit server, connect a publisher + subscriber, confirm two-way media.

### 4.1 Throwaway server (do NOT touch the postgram VPS/server)
- [ ] `docker run -p 7881:7881 -p 7882:7882 -p 50000-51000:50000-51000/udp livekit/livekit-server --dev`
      (`--dev` auto-generates a key/secret for the spike; TLS off → use a LAN/tailscale host or
      a self-signed `wss` for a quick check).
- [ ] Generate a **test token** for `identity=host1`, `room=spike`, `canPublish:true` and one
      for `identity=view1`, `room=spike`, `canPublish:false` (use `livekit-server-sdk` in a
      one-off script, or LiveKit's CLI — never in postgram).

### 4.2 Spike client (two devices/emulators, or one desktop + one mobile)
- [ ] Call `LiveKitClient.initialize()` **before** `runApp` / any other WebRTC use.
      **Check:** does it conflict with postgram's existing flutter_webrtc init? (Reproduce
      postgram's init order in the spike if unsure.)
- [ ] Publisher: `Room().connect(url, token)` → `localParticipant.setCameraEnabled(true)` +
      `setMicrophoneEnabled(true)`.
- [ ] Subscriber: connect with the subscribe-only token; attach the remote
      `VideoTrack` via **`VideoTrackRenderer(track)`**; confirm you see + hear the publisher.
- [ ] **Negative check:** the subscribe-only client must be **unable** to publish
      (`setCameraEnabled` should fail / grant denied) → proves the server-side grant model.
- [ ] Run `ConnectionCheck(url, token)`: `checkWebsocket()`, `checkWebRTC()`, `checkTURN()` →
      all pass on the device's network.
- [ ] **The whole point of an SFU:** publish from device A, join 3–5 subscribers, confirm A's
      **uplink stays ~flat** (one encoded stream) vs the P2P mesh where it scales with viewers.
      Capture a screenshot/log of A's send bitrate.
- [ ] Churn: kill the publisher → subscribers get `RoomDisconnectedEvent` /
      participant-left cleanly (no stuck tile). Reconnect → resume.
- [ ] Note the render-layer delta: postgram's live viewer screen uses `RTCVideoView`;
      LiveKit wants `VideoTrackRenderer` → this is a **UI change to plan**, not free.

**Gate C result:** ☐ media-works-on-mobile ☐ works-desktop-too ☐ grant-enforced ☐ uplink-flat ☐ churn-clean.

---

## 5. Gate D — token-mint + auth fit (design assumption check)

Confirms the §3 blueprint (`/api/live/token`, identity=uid, host grant from Firestore) is real:

- [ ] In a scratch Node script, `new AccessToken(key, secret, {identity, ttl}).addGrant({room, canPublish})`
      → produces a token the throwaway server accepts.
- [ ] Confirm `livekit-server-sdk` installs on the **Node version the server container uses**
      (`node:22` per the Dockerfile).
- [ ] Confirm the grant shape (`canPublish`, `canPublishData`, `canUpdateOwnMetadata`) matches
      the blueprint's host/viewer split.

**Gate D result:** ☐ mint-works ☐ grant-shape-confirmed.

---

## 6. Decision matrix (record the outcome)

| Outcome | Meaning | Next step |
|---|---|---|
| A+B+C+D pass on **all** shipped targets | Option B fully viable | Proceed to Phase 2 Option B integration (blueprint §3–§5), keep P2P fallback |
| Pass on mobile, **desktop untested** | Likely fine but unproven on Windows/macOS/Linux | Ship behind flag for mobile first; verify desktop in CI before default-on |
| **A fails** (flutter_webrtc conflict, no clean bump) | Repo-wide WebRTC pin is the blocker | Re-evaluate: bump `flutter_webrtc` repo-wide (regression risk) vs Option A vs stay P2P |
| **B fails** on a shipped target (build/link) | Native lib/toolchain gap | Fix toolchain, or drop that target, or pivot to Option A / LiveKit Cloud |
| **C fails** (no media / TURN blocked) | Infra/network, not the SDK | Fix `use_external_ip`/ports/TURN; retest — do not conclude SDK is the cause |

---

## 7. What the spike explicitly does NOT do

- No change to postgram `pubspec.yaml`, `lib/`, `server/`, `functions/`, rules, or platform
  configs. (A pass only *authorises* those edits; it does not make them.)
- No production LiveKit deployment (throwaway `--dev` server only).
- No E2EE / screen-share / cert-pinning validation (out of scope for the media-transport spike).
- No performance tuning — Gate C only proves the uplink-flat property qualitatively.

---

## 8. Evidence to capture (so the pass is real, not assumed)

- [ ] `flutter --version` + Dart SDK.
- [ ] `dart pub deps` output showing resolved `livekit_client` + `flutter_webrtc` versions.
- [ ] Per-platform build command + result line (pass/first-error) from Gate B.
- [ ] Gate C: publisher send-bitrate with 1 vs 4 subscribers (the flat-uplink proof).
- [ ] `ConnectionCheck` results (websocket / webrtc / turn).
- [ ] Screenshots of the subscriber rendering the publisher via `VideoTrackRenderer`.
- [ ] The recorded decision-matrix row.

---

## 9. Definition of done (spike)

A written pass/fail per Gate A–D on the targets postgram actually ships, with the §8 evidence,
and a §6 decision. The postgram repo is unchanged. Only on a **Gate A + B + C pass** does Phase 2
Option B integration begin; otherwise the current P2P live path stays and the blocker is logged.
