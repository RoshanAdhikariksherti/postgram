# PHASE 1 — MASTER INDEX (design-only; no repo changes)

Single entry point for the Postgram **Live Phase 1** work: porting the live Cloud
Functions (`joinLiveStream`/`leaveLiveStream`/`sendLiveGift`/`cleanupStaleLiveViewers`)
to the Node signaling server so Live becomes functional on the **Firebase Spark**
plan, plus the C2/H1 security fixes.

**Status of everything here: DESIGN ONLY.** No `lib/`, `server/src/`, `functions/`,
`firestore.rules`, or `firestore.indexes.json` file was modified. Actual edits need an
explicit go-ahead, then follow `PHASE1_IMPLEMENTATION_CHECKLIST.md`.

---

## 1. Document inventory

| # | File | Type | What it holds |
|---|---|---|---|
| 0 | `LIVE_STREAMING_AUDIT.md` | Audit | Full read-only findings: architecture, tech inventory, feature matrix, security, competitor gap, roadmap. **Source of the Phase 1 problem statement.** |
| 1 | `PHASE1_LIVE_FUNCTIONS_TO_SERVER.md` | Design rationale | Why the port works on Spark, endpoint contracts, client change surface, migration/rollback, risks. |
| 2 | `PHASE1B_BLUEPRINT.md` | Blueprint (Option B) | Chosen approach: shared `server/src/live/` module, `functions/` slimmed to future-Blaze wrapper. Module layout + contracts. |
| 3 | `PHASE1B_errors_catalog_snippet.md` | Snippet ×2 | `live/errors.ts` (`LiveHttpError` + code→HTTP) and `live/gift_catalog.ts` (`TRUSTED_GIFT_CATALOG`, `resolveAuthoritativeGift`, `IDEMPOTENCY_KEY_RE`) — verbatim from `liveStreaming.js:10-81`. |
| 4 | `PHASE1B_gifts_snippet.md` | Snippet | `live/gifts.ts` — `processSendLiveGift` atomic transaction verbatim (`liveStreaming.js:89-301`). |
| 5 | `PHASE1B_viewers_snippet.md` | Snippet | `live/viewers.ts` — `processJoinLiveStream` / `processLeaveLiveStream` / `processHeartbeatLiveViewer` verbatim (`:304-399,428-455`). |
| 6 | `PHASE1B_cleanup_snippet.md` | Snippet | `live/cleanup.ts` — `runStaleViewerCleanup` + `startLiveCleanupTimer` verbatim (`:459-511`). |
| 7 | `PHASE1B_routes_snippet.md` | Snippet | `live/routes.ts` — Bearer auth + per-UID rate limiter + `/join` `/leave` `/heartbeat` `/gift`. |
| 8 | `PHASE1B_auth_snippet.md` | Snippet | `auth.ts` — `verifyFirebaseToken` extracted from `index.ts:18-56` (dev fallback + prod guard). |
| 9 | `PHASE1B_dart_client_snippet.md` | Snippet | `app_constants.dart` flag + `live_stream_repository.dart` (`_livePost`, join/leave/sendGift/heartbeat) + `live_stream_viewer_screen.dart` heartbeat timer. |
| 10 | `PHASE1B_security_hardening_snippet.md` | Snippet | C2 `live:host` ownership check + H1 `/api/live/notify` ownership + rate limit. |
| 11 | `PHASE1_IMPLEMENTATION_CHECKLIST.md` | Runbook | File-by-file apply order, tests, verification gates, rollout/rollback, DoD, changed-file surface. |

---

## 2. Apply order (from the checklist, condensed)

### 2a. Server (`server/`) — dependency-leaf-first
```
S1  src/auth.ts            (new)   — doc 8
S2  src/index.ts           (edit)  — import auth, delete :18-56, fix /ready   — doc 8
S3  src/live/errors.ts     (new)   — doc 3
S4  src/live/gift_catalog.ts(new)  — doc 3
S5  src/live/gifts.ts      (new)   — doc 4
S6  src/live/viewers.ts    (new)   — doc 5
S7  src/live/cleanup.ts    (new)   — doc 6
S8  src/live/routes.ts     (new)   — doc 7
S9  src/index.ts           (edit)  — app.use('/api/live', liveRoutes) + startLiveCleanupTimer   — docs 7,6
S10 src/sfu/live_p2p_signaling.ts (edit) + src/index.ts (edit) — C2 authorizeHost   — doc 10
S11 src/index.ts           (edit)  — H1 /api/live/notify ownership + rate limit — doc 10
S12 functions/liveStreaming.js     (optional) — re-export shared module / mark not-deployed (keep rollback) — doc 2
```
After S1–S11: `cd server && npx tsc --noEmit` → `npm run build` (regenerate `dist/`) → `npm test`.

### 2b. Client (`lib/`)
```
C1  core/config/app_constants.dart          (edit) — flag + liveApiBaseUrl        — doc 9
C2  features/live/repositories/live_stream_repository.dart (edit) — _livePost + 4 methods + heartbeatLive — doc 9
C3  features/live/screens/live_stream_viewer_screen.dart   (edit) — heartbeat timer — doc 9
```
Flag default **OFF** → shipping C1–C3 alone changes nothing until server is live + flag flipped.
After C1–C3: `flutter analyze <touched files>` → `dart analyze lib` → `flutter test test/live_*`.

### 2c. Tests (same PR)
- Server: `server/test/live_gifts.test.cjs`, `live_viewers.test.cjs`, `live_routes.test.cjs`, `live_p2p.test.cjs` (C2 deny/allow) — `node --test`.
- Client: update `test/live_tab_direct_join_test.dart`, `test/live_summary_and_scheduled_start_test.dart` to stub HTTP for both flag states (add an `http.Client?` seam to the repository).
- Rules (unchanged, must stay green): `cd rules-tests && npm test`.

---

## 3. Verification gates (green before "done")

| Gate | Command | Pass condition |
|---|---|---|
| Server types | `cd server && npx tsc --noEmit` | 0 errors |
| Server build | `npm run build` | `dist/` in sync with `src/` |
| Server tests | `npm test` | new live tests pass; existing call/live_p2p/turn_auth stay green |
| Client types (touched) | `flutter analyze lib/features/live lib/core/config/app_constants.dart` | 0 new issues |
| Client types (whole) | `dart analyze lib` | 0 errors in `lib/` (do NOT claim 0 for `test/` — ~56 pre-existing) |
| Client tests | `flutter test test/live_tab_direct_join_test.dart test/live_summary_and_scheduled_start_test.dart` | pass |
| Rules | `cd rules-tests && npm test` | green (rules untouched; client still can't forge) |
| Functional (device, post-deploy) | build with `--dart-define=SIGNALING_URL=https://<vps> --dart-define=USE_LIVE_SERVER_ENDPOINTS=true` | join/leave count live; gift atomic + idempotent; heartbeat keeps active viewer; reaper drops stale; private→403; no-token→401; spam→429 |

---

## 4. Cross-references (findings → fixes)

| Audit finding (doc 0) | Phase 1 fix | Where |
|---|---|---|
| **C1** Spark blocks CFs → counts 0, gifts dead | port to admin-bypassing Node endpoints | docs 1,2,4,5,7 |
| **C2** no host authz on `live:host` | injected `authorizeHost` Firestore check | doc 10 |
| **H1** `/api/live/notify` un-authz + no rate limit | streamId ownership + `rateLimitHttp(5,60s)` | doc 10 |
| heartbeat unwired → counts decay after 5 min | client `heartbeatLive` timer + `/heartbeat` | docs 5,9 |
| `viewerCount`/gifts must stay server-authoritative | copied `process*` checks verbatim | docs 4,5,6 |

**Out of scope (deferred, per doc 11 §8):** SFU activation (H2), TURN-on-live-peers (H3),
per-session viewer caps, `live_*` analytics + watch-time store (Phase 3/4), recommendation
engine (Phase 3).

---

## 5. Invariants that MUST NOT change during apply

- **No Blaze, no `firebase deploy --only functions`.**
- **No `firestore.rules` / `firestore.indexes.json` edits**; `rules-tests` stay green.
- **Single live Firestore snapshot stays the source of truth** — server writes `viewerCount`/`gifts`/`chat` via admin; the client only reads via existing snapshot streams (no new polling).
- **Gift/wallet integrity checks copied verbatim** (idempotency, balance, self-gift, private, live-status, allowGifts) — admin bypasses rules so the code is the only guard.
- **No silent failure** — server logs route errors; client surfaces gift errors via the existing snackbar (`LiveApiException.toString() => message`).
- **Rollback branch kept** (`useLiveServerEndpoints=false` → `httpsCallable`) until soak, then delete (no dead code).

---

## 6. Definition of done (Phase 1)

On Firebase **Spark**, only the VPS + `SIGNALING_URL` define: join/leave/gift/heartbeat/cleanup
run through `server/src/live/*`, `viewerCount` + gifts work via admin writes reflected in the
existing snapshot, C2 + H1 closed, all §3 gates green, flag-ON verified on device, rollback
branch present. **Design is complete; implementation is gated on an explicit go-ahead.**
