# audit_calls.md — Calls module (READ-ONLY)

Genuine Firestore data layer + genuine `flutter_webrtc` + socket.io client + a real TypeScript signaling/SFU/TURN server in `server/`. **Nothing call-connect/media/ringing is provable statically → all NEEDS-RUNTIME-TEST.**

## Status table
| Screen | Route | Reachable | Status |
|---|---|---|---|
| CallsHubScreen | /calls (`app_router:1355`) | Y | **COMPLETE** (real Firestore history; launches /calls/new) |
| CallHistoryScreen | /calls/history (`:1359`) | Y (hub:37; missed-call notif) | **COMPLETE** (merges `calls` + legacy `users/{uid}/call_history`) |
| CallPermissionsScreen | /calls/permissions (`:1363`) | Y | **COMPLETE** (permission_handler only, no backend) |
| CallSettingsScreen | /calls/settings (`:1367`) | Y | **COMPLETE** (real Firestore prefs/privacy) |
| BlockedCallersScreen | /calls/settings/blocked (`:1371`) | Y | **COMPLETE** (real Firestore blocked_callers) |
| CallParticipantsScreen | /calls/participants (`:1375`) | Y (group_call:671) | **COMPLETE** (live reads calls/{id}) |
| GroupCallScreen | /calls/group (`:1415`), /groups/:groupId/call (`:1687`) | Y | **CODE-COMPLETE / NEEDS-RUNTIME-TEST** (real WebRTC mesh + socket + Firestore fallback) |
| IncomingCallScreen | /calls/incoming (`:1394`) | via socket/Firestore, NOT OS push | **NEEDS-RUNTIME-TEST** (foreground-only ringing; no CallKit/VOIP) |
| ActiveCallScreen | /calls/active (`:1402`), /calls/:callId (`:1426`) | legacy alias | **DELEGATE-WRAPPER** → video_calling OneToOneCallScreen (`:416`) |

## Key verified findings (file:line)
- **VERIFIED — ActiveCallScreen is not a real call screen.** `active_call_screen.dart:389-424` is a `StatelessWidget` returning `OneToOneCallScreen` (`:416`); real 1:1 WebRTC lives in `features/video_calling/one_to_one_call_screen.dart`. `/calls/active` & `/calls/:callId` are legacy aliases converging on the same screen.
- **VERIFIED — signaling OFF by default.** `AppConstants.defaultSignalingUrl = String.fromEnvironment('SIGNALING_URL', defaultValue:'')` (`app_constants.dart:6-8`, confirmed); `SignalingClient.connect()` throws "Calling is disabled: the signaling server URL is not configured…" when empty (`signaling_client.dart:79-86`). No `SIGNALING_URL` baked into any build config. → socket path always fails in a default build; app falls back to Firestore signaling.
- **Firestore-signaling fallback is real** (not stub) for 1:1 + group: `one_to_one_call_screen.dart:49,263,316-317,342`, `group_call_screen.dart:195,225,264-400`. ICE has public Google STUN + public metered.ca TURN fallbacks when `STUN_URL`/`TURN_URL` unset (`app_constants.dart:21-60`) — unreliable for prod NAT traversal.
- **VERIFIED — no incoming-call OS wake.** grep `callkit|voip|pushkit|flutter_callkit` → zero hits. Incoming rings only via (1) socket `call:incoming` → `incoming_call_service.dart:100` (needs SIGNALING_URL, disabled), or (2) `_globalIncomingCallProvider` Firestore poll of `calls` where `participantUids` contains me + `status=='ongoing'` + `startedAt` within 60s (`app.dart:23-50,169-187`). → a **locked/backgrounded device cannot be rung**; FCM creates a missed-call notification (`call_repository.dart:404-442`) but is not wired to launch IncomingCallScreen for a live call.
- **VERIFIED — separate `features/call_history` module is orphaned.** No route registered to it in `app_router.dart`; only its model is imported (`call_repository.dart:10-11`) to map legacy docs. Its cubit/service/repository are unreferenced; the live history screen is `calls/CallHistoryScreen`.
- **Rules OK (no write-without-rule).** `calls/{callId}` create `callerUid==auth && auth in participantUids && 2..8 && canCallUser` (`firestore.rules:2228-2252`); update restricted to `status/endedAt/durationSeconds` from ongoing `:2254-2272`; delete caller-only `:2274`; subcollections `signals` `:2294-2298`, `active_peers` self-only `:2324-2334`, `group_signals`/`candidates` `:2340-2352`. `call_privacy/policy` `:622-656`, `blocked_callers` owner-only `:660-664`, `preferences` owner-only `:614-618`.
- **Indexes present:** `firestore.indexes.json:3-30` `(participantUids CONTAINS, startedAt DESC)` + `(participantUids CONTAINS, status ASC)` — match `streamCallHistory` (`call_repository.dart:34-38`) + ongoing queries.
- **No mock/TODO/fake WebRTC.** `group_webrtc_service.dart:206-247` uses genuine `createPeerConnection`/`getUserMedia`/`onTrack`/ICE; disposal complete (`group_webrtc_service.dart:322-341`, `group_call_screen.dart:598-619`). Local-preview blur/grayscale `applyCallPreviewEffect` applied to LOCAL tile only (`group_call_screen.dart:982`) — no fake remote effect.
- **Theme:** mostly palette; minor semantic hex (`call_history_screen.dart:23` `_missedColor 0xFFEF4444`, `active_call_screen.dart:37-38` accept/decline colors).

## Verdict
Architecturally real, not a mock: genuine Firestore calls CRUD, genuine flutter_webrtc, genuine socket.io client, complete server/ TS backend, correct rules + indexes. **But out-of-the-box it does not place working calls** — SIGNALING_URL defaults empty (`connect()` throws), so it relies on the Firestore fallback + public STUN/metered TURN; and incoming calls only ring while the app is foregrounded (no CallKit/VOIP). Treat "call connects / media flows / device rings when closed" as NEEDS-RUNTIME-TEST / effectively non-working without a deployed signaling server + TURN + live devices. Duplication is benign: ActiveCallScreen→OneToOneCallScreen alias; `features/call_history` module orphaned (no route).
