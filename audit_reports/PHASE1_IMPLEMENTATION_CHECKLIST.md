# PHASE 1 — CONSOLIDATED IMPLEMENTATION CHECKLIST (design-only; no repo changes)

Runbook to port live Cloud Functions → Node server endpoints (Spark-compatible).
Ties together the drafted snippets: `errors.ts`, `gift_catalog.ts`, `gifts.ts`,
`viewers.ts`, `routes.ts`, `cleanup.ts`, `auth.ts`, `index.ts` wiring, Dart client.
**This is an execution plan, not applied code.** Actual edits need explicit go-ahead.

---

## 0. Pre-flight (before any edit)

1. **Concurrent-session re-verify** (persistent multi-orchestrator hazard): for every target file, check `mtime` and `git status`. **Halt** if a file was modified < 60 min ago or shows `M` from another session — re-read the exact region before each edit, isolate own hunks, stage only task files.
2. **Branch** off current HEAD; keep the change set to the files in §2/§3 only.
3. **Backup**: files are git-tracked → VCS is the revert path (no manual copy needed).
4. Confirm `functions/liveStreaming.js`, `firestore.rules`, `firestore.indexes.json` are the current versions (grounding for the verbatim copy).
5. **Do NOT** touch rules/indexes and **do NOT** run `firebase deploy` (no functions to deploy on Spark).

---

## 1. Dependency graph (drives apply order)

```
auth.ts  ─┐
errors.ts ─┼─> gift_catalog.ts ─> gifts.ts ─┐
           │                                 ├─> routes.ts ─> index.ts (mount)
           └─> viewers.ts ───────────────────┤
                 cleanup.ts (independent)  ──┘  (index.ts timer)
Dart: app_constants ─> live_stream_repository ─> live_stream_viewer_screen
```

Apply leaf-ward: a file must not import one that doesn't exist yet.

---

## 2. SERVER apply order (`server/`)

| # | File | Action | Depends on | Snippet | Gate after |
|---|---|---|---|---|---|
| S1 | `src/auth.ts` | CREATE (extract `index.ts:18-56`) | firebase-admin | `PHASE1B_auth_snippet.md` | `tsc --noEmit` |
| S2 | `src/index.ts` | EDIT: import `{verifyFirebaseToken,isProduction,authMode}`; delete `:18-56`; fix `/ready` `:127` | S1 | same | `tsc --noEmit` |
| S3 | `src/live/errors.ts` | CREATE | — | `PHASE1B_errors_catalog_snippet.md` | `tsc --noEmit` |
| S4 | `src/live/gift_catalog.ts` | CREATE | S3 | same | `tsc --noEmit` |
| S5 | `src/live/gifts.ts` | CREATE | S3,S4 | `PHASE1B_gifts_snippet.md` | `tsc --noEmit` |
| S6 | `src/live/viewers.ts` | CREATE | S3 | `PHASE1B_viewers_snippet.md` | `tsc --noEmit` |
| S7 | `src/live/cleanup.ts` | CREATE | firebase-admin | `PHASE1B_cleanup_snippet.md` | `tsc --noEmit` |
| S8 | `src/live/routes.ts` | CREATE | S1,S3,S5,S6 | `PHASE1B_routes_snippet.md` | `tsc --noEmit` |
| S9 | `src/index.ts` | EDIT: `app.use('/api/live', liveRoutes)` after `:110`; `startLiveCleanupTimer()` + initial pass near `:399`; `stopLiveCleanupTimer` in shutdown `:426` | S7,S8 | routes+cleanup docs | `tsc --noEmit` |
| S10 | `functions/liveStreaming.js` | EDIT (optional, same PR or later): re-export shared logic OR leave in-tree as future Blaze wrapper. **No behavior change; do not delete yet** (rollback path). | — | blueprint §7 | — |

**Server build/deploy note:** `Dockerfile` compiles `src/` via `tsc`; after S1–S9 run `npm run build` so `dist/` matches. Committed `dist/` is currently in sync with `src/` — keep it so.

---

## 3. CLIENT apply order (`lib/`)

| # | File | Action | Depends on | Snippet | Gate after |
|---|---|---|---|---|---|
| C1 | `lib/core/config/app_constants.dart` | EDIT: add `useLiveServerEndpoints` flag + `liveApiBaseUrl` getter | — | dart doc §1 | `flutter analyze` file |
| C2 | `lib/features/live/repositories/live_stream_repository.dart` | EDIT: add `LiveApiException`, `_livePost`, route `joinStream`/`leaveStream`/`sendGift`, add `heartbeatLive` | C1 | dart doc §2 | `flutter analyze` file |
| C3 | `lib/features/live/screens/live_stream_viewer_screen.dart` | EDIT: `_heartbeatTimer` field, `_startHeartbeat`/`_stopHeartbeat`, start after viewer join (`:214-216`), stop in `_leaveCurrentStream`/`dispose`, pause/resume in `didChangeAppLifecycleState`; add `app_constants` import if absent | C2 | dart doc §3 | `flutter analyze` file |

**Flag default = OFF** in C1 (`defaultValue: false`) so shipping C1–C3 alone changes nothing until the server is live + flag flipped.

---

## 4. Tests to add (same PR)

- **Server** (`server/test/*.test.cjs`, `node --test`, wired in `package.json:8`):
  - `live_gifts.test.cjs` — duplicate idempotencyKey short-circuit; insufficient balance; self-gift; private; `allowGifts=false`; admin `gift_catalog` override (active/points).
  - `live_viewers.test.cjs` — join→count 1; heartbeat keeps `lastSeenAt`; leave→0 peak kept; concurrent 2 uids; `runStaleViewerCleanup` reaps only `lastSeenAt<=cutoff`.
  - `live_routes.test.cjs` — 401 without Bearer; 429 over per-uid limit; 409 mapping for `failed-precondition`.
- **Client**: update `test/live_tab_direct_join_test.dart` + `test/live_summary_and_scheduled_start_test.dart` to stub the HTTP path (inject a fake `http.Client` / repository seam) for BOTH flag states, and assert `LiveApiException` mapping. Add a constructor `http.Client?` seam to `LiveStreamRepository` if none exists.
- **Rules**: `cd rules-tests && npm test` must stay **green** (rules unchanged; confirms client still cannot forge counts/gifts).

---

## 5. Verification gates (run in order; capture output as proof)

**Server:**
```
cd server
npx tsc --noEmit        # 0 errors after each S-step
npm run build           # dist regenerates, in sync with src
npm test                # node --test; new live tests pass; existing call/live_p2p/turn_auth stay green
```

**Client:**
```
flutter analyze lib/features/live lib/core/config/app_constants.dart   # 0 new issues in touched files
dart analyze lib                                                        # 0 errors in lib/ (test/ has ~56 pre-existing — do NOT claim 0 there)
flutter test test/live_tab_direct_join_test.dart test/live_summary_and_scheduled_start_test.dart
```

**Rules (unchanged, must remain green):**
```
cd rules-tests && npm test
```

**Separate pre-existing vs introduced** analyzer findings in the report; only own-diff issues block the gate.

---

## 6. Functional verification (needs a running server + device)

Only after S1–S9, C1–C3, and a real VPS deploy:
1. Build client with `--dart-define=SIGNALING_URL=https://<vps> --dart-define=USE_LIVE_SERVER_ENDPOINTS=true`.
2. Device A hosts; Device B/C join → **`viewerCount` increments in real time** via the existing Firestore snapshot (no client write).
3. B heartbeats (foreground) > 5 min → NOT reaped; B backgrounds/kills → reaped ≤ 5 min (count drops).
4. B sends a gift → sender wallet debited, host credited, `gifts`+`chat` fan-out appear; retry same `idempotencyKey` → `duplicate:true`, no double debit.
5. Private stream: non-invited uid `/join` → 403.
6. Unauth token → 401; gift spam → 429.

> Until a VPS + `SIGNALING_URL` exist, these are **device-verified later**, not now. Report as "code-complete, not yet deployed/verified".

---

## 7. Rollout & rollback

- **Rollout:** deploy server (flag OFF in client = inert, same as today) → dev build flag ON against VPS → verify §6 → default flag ON → soak 1–2 weeks.
- **Rollback (one line):** set `USE_LIVE_SERVER_ENDPOINTS=false` → client returns to the `httpsCallable` branch (kept in C2). Server endpoints stay harmless.
- **Cleanup after soak (no dead code):** delete the `else _functions.httpsCallable(...)` branches in `joinStream`/`leaveStream`/`sendGift`/`heartbeatLive` and the flag; slim `functions/liveStreaming.js` to re-export the shared module (or mark not-deployed).

---

## 8. Out of scope for Phase 1 (do not fix here)

- SFU/mediasoup activation (Live still P2P) — **Phase 2**.
- `SIGNALING_URL`/TURN applied to Live peers, host-ownership check on `live:host`, `/api/live/notify` streamId ownership + rate limit — recommended same-PR hardening but separable; call out separately.
- `live_*` analytics events + watch-time store — **Phase 3/4**.
- Recommendation engine — **Phase 3**.

---

## 9. Definition of done (Phase 1)

On Firebase **Spark**, only the VPS + `SIGNALING_URL` define: join/leave/gift/heartbeat/cleanup run through `server/src/live/*`, `viewerCount` and gifts work via admin-bypassing writes reflected in the existing Firestore snapshot, `tsc`+`npm test`+`flutter analyze`+`dart analyze lib`+`rules-tests` all green, flag-ON verified on device, rollback branch present. No Blaze, no `functions` deploy, no rules/index changes.

---

## 10. Est. touched-file surface (for the changed-files report)

Server: `auth.ts`(new), `index.ts`(edit), `live/{errors,gift_catalog,gifts,viewers,cleanup,routes}.ts`(new ×6).
Client: `app_constants.dart`, `live_stream_repository.dart`, `live_stream_viewer_screen.dart` (edit ×3).
Tests: ~3 server + 2 client (edit/new).
Optional same-PR: `functions/liveStreaming.js` (edit), `/api/live/notify` hardening (edit).
