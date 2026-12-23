# audit_video_calling.md — Video Calling module (READ-ONLY)

Holds the **real 1:1 call UI**. All connect/ring/media is NEEDS-RUNTIME-TEST.

## Status table
| Screen | Route | Reachable | Status |
|---|---|---|---|
| NewCallScreen | /calls/new (`app_router:1384`) | Y (calls_hub:142,309) | **COMPLETE** (contact picker + real call-doc create; no media surface) |
| OneToOneCallScreen | /call/:callId (`:1736`) | Y (new_call:106, chat_detail:450, calls_hub:411, notification:463, accept:181) | **NEEDS-RUNTIME-TEST** (real WebRTC + dual signaling) |

## Key verified findings (file:line)
- **This is the single real 1:1 implementation.** `calls/ActiveCallScreen` delegates here (`active_call_screen.dart:416`). `NewCallScreen._startCall`→`callRepository.startCall` writes `calls/{id}` `status:ongoing` (`new_call_screen.dart:97-104`→`call_repository.dart:205-272`)→pushes `/call/:callId` (`:106`).
- **Dual signaling, both real (not stub).** Socket path: `SignalingClient` (`one_to_one_call_screen.dart:38`), emits initiate/accept/offer/answer/ice/end (`signaling_client.dart:245-261,453`) with server counterpart `server/src/signaling/call_signaling.ts:36-99`. Firestore fallback: `_usingFirestoreSignaling` after 3s socket timeout (`:256-263`), writes/reads `calls/{callId}/signals/session` (`:342-458`), ICE to `callerCandidates`/`calleeCandidates` (`:188-198,437-457`).
- **VERIFIED signaling OFF by default:** `SIGNALING_URL` empty (`app_constants.dart:6-8`), `connect()` throws "Calling is disabled…" (`signaling_client.dart:79-86`) → default build uses the Firestore fallback; socket needs `--dart-define=SIGNALING_URL=…` + deployed server.
- **flutter_webrtc real:** `webrtc_service.dart` `getUserMedia:71,236`, `createPeerConnection:89`, `onTrack:109-130`, offer/answer/setRemote/addCandidate/ICE-restart `:139-198`. UI: remote `RTCVideoView` `:915-919`, local PiP `:943-961` (mirrored front cam), controls gated on `_ready` `:1051-1062` (no empty onPressed), `PopScope(canPop:false)` `:905-909`.
- **Full state machine:** Preparing/Ringing/Connecting/Connected/Interrupted/Reconnecting/ended (`:39,112,223,243,251,494,133-167,574-613`).
- **Rules OK:** writes hit `calls/{callId}` + `signals/*` covered (`firestore.rules:2224-2358`, `:2294-2318`). Note: `_persistCallEnd`/`_inviteParticipant` also write `conversations/*` (`:643-652,744-755`) — governed by messaging rules (see audit_messaging unread gap), not calls rules.
- **Quality:** thorough disposal (`one_to_one_call_screen.dart:659-689`; `webrtc_service.dart:296-336`), mounted guards on every async setState, null-safe (`currentUser?.uid ?? ''`), `clearCallHandlers()` preserves onIncomingCall (`signaling_client.dart:454-472`). Only `Future.delayed` = legit reconnect backoff (`:532`).
- **THEME FAIL:** `OneToOneCallScreen` hardcodes a dark palette, ignores `context.palette` — `Colors.black` `:911`, `0xFF1A162B:786`, `0xFF7C3AED:870`, `0xFF1F1B33:977`, `Colors.white*/red` throughout. Intentional for video chrome but not theme-driven. NewCallScreen is theme-aware (`:157-158`).

## Cross-module call-stack map (VERIFIED)
One 1:1 feature split across three folders (NOT three parallel impls):
- **`features/video_calling/`** = 1:1 **UI** only (new_call_screen, one_to_one_call_screen).
- **`features/voice_calling/`** = 1:1 **media/signaling engine** + app glue, **NO screens** (barrel `voice_calling.dart:11` re-exports video_calling's OneToOneCallScreen): `signaling_client.dart`, `webrtc_service.dart`, `incoming_call_service.dart`, `call_ringtone_service.dart`.
- **`features/calls/`** = hub/history/settings + **group** stack (`group_webrtc_service.dart`) + delegate/ringing screens (`active_call_screen.dart`).
Naming is confusing (engine in "voice_calling", UI in "video_calling", delegates in "calls") — consolidation candidate, but not functional duplication. Group + Live are genuinely separate stacks.

## Verdict
Statically sound, non-mock, disciplined: real Firestore call-doc creation, real socket.io + real Firestore-signaling fallback, real flutter_webrtc, complete lifecycle, thorough disposal, covered rules + indexes. **Not provably functional without infrastructure** — signaling is OFF by default (empty `SIGNALING_URL`), so the default path is the Firestore fallback; TURN is public/metered; connect/ring/ICE/media render are all NEEDS-RUNTIME-TEST (needs deployed server + TURN + 2 devices). One real defect: `OneToOneCallScreen` hardcodes dark hex instead of `context.palette`.
