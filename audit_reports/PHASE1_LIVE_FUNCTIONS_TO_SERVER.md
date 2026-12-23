# PHASE 1 DESIGN — Port Live Cloud Functions → Node Server Endpoints

**Mode:** DESIGN ONLY. No code, rules, or config changed. This is an implementation blueprint for `joinLiveStream`, `leaveLiveStream`, `sendLiveGift`, `cleanupStaleLiveViewers` (plus required companion `heartbeatLiveViewer`).

## 0. Why this works on Spark (the core insight)

- Cloud Functions (`functions/liveStreaming.js`) require the **Blaze** plan → cannot deploy on Spark → `viewerCount` stuck at 0, gifts/monetization dead, stale viewers never reaped.
- The **Node signaling server already runs on a free VPS** and already does exactly the two things the port needs:
  - `admin.initializeApp()` + `firebase-admin` Firestore (`server/src/index.ts:6,16`) — **admin SDK bypasses Firestore security rules**, so it can write `viewerCount`, `gifts`, `wallets`, `viewers` that the rules forbid clients to write (`firestore.rules:2829-2837,2843-2847,2892-2895,2991-2999`).
  - Firebase ID-token verification (`verifyFirebaseToken`, `index.ts:31-52`) + a Bearer-auth HTTP pattern already used by `/api/turn/credentials` (`:131-148`) and `/api/live/notify` (`:178-276`).
  - A `setInterval` background-job pattern already used by `cleanupExpiredChatData` (`:399-407`) — the exact shape needed for `cleanupStaleLiveViewers`.
- **The transaction logic is already decoupled from the Functions runtime.** `liveStreaming.js` exports pure `processSendLiveGift(firestore, FieldValue, uid, data)` `:89`, `processJoinLiveStream(firestore, FieldValue, Timestamp, uid, data)` `:304`, `processLeaveLiveStream(firestore, FieldValue, uid, data)` `:368`. The *only* runtime coupling is `throw new functions.https.HttpsError(code, msg)` inside them. → Port = thin HTTP wrapper + an error shim, **logic copied verbatim** (lowest risk, preserves gift idempotency/balance/atomicity exactly).

## 1. What stays UNCHANGED (critical — do not touch)

| Piece | Why it stays |
|---|---|
| `firestore.rules` live blocks (`:2767-2987`) | Admin bypasses them; they still protect against a malicious **client** forging counts/gifts. `rules-tests/live_streaming.rules.test.mjs` must keep passing. |
| `firestore.indexes.json` (`:31-48`) | Discovery query unchanged. |
| Client **read** streams: `streamLiveNow`, `streamChat`, `streamGiftEvents`, and `stream.viewerCount` snapshot (`live_stream_viewer_screen.dart:1144-1146`) | Server writes via admin → Firestore listeners push updates in real time. **Single live snapshot stream remains the source of truth** (user's hard rule). No client polling added. |
| Gift transaction body (`liveStreaming.js:112-301`) | Wallet debit/credit, idempotency, catalog authority — copy verbatim. |
| `sendGift` client contract: returns `Map` of `{ok,duplicate,giftId,giftDocId,transactionId,points,balanceAfter}` (`live_stream_repository.dart:626-646`) | Endpoint response must mirror this shape so downstream UI (gift burst, counter) is untouched. |

## 2. Error-model shim (the one real porting wrinkle)

The pure functions throw `functions.https.HttpsError(code, message)`. Two options:

- **Option A (fast):** add `firebase-functions` as a server dependency, import the *same* `HttpsError`, reuse `process*` verbatim, and add one Express error-middleware that maps `err.code`→HTTP status. Zero logic change.
- **Option B (clean, recommended):** move `process*` + `TRUSTED_GIFT_CATALOG` into a shared module (e.g. `server/src/live/live_gifts.ts`, `live_viewers.ts`) and replace `functions.https.HttpsError` with a local `LiveHttpError { httpStatus, code, message }`. Keeps `functions/` as a thin `onCall` wrapper for the future Blaze path (single source of truth for the logic).

**Code → HTTP mapping (mirror Functions semantics so the client can map back):**

| `HttpsError.code` | HTTP | Use |
|---|---|---|
| `unauthenticated` | 401 | missing/bad Bearer token |
| `permission-denied` | 403 | private stream, idempotency key owned by other user |
| `invalid-argument` | 400 | no `streamId`, bad `idempotencyKey` |
| `not-found` | 404 | stream doc missing |
| `failed-precondition` | 409 | not live, gifts disabled, insufficient balance, self-gift |
| `internal` | 500 | catalog misconfig |

Response body: `{ "error": { "code": "<code>", "message": "<msg>" } }` so the Dart client can reconstruct a `FirebaseFunctionsException`-like object.

## 3. Endpoint contracts (server)

All under `app.post(...)` with a shared `requireLiveAuth` middleware: read `Authorization: Bearer`, call `verifyFirebaseToken`, set `req.uid`, else 401. Reuse `express.json({limit:'128kb'})` (`index.ts:110`).

### 3.1 `POST /api/live/join`
- Body: `{ streamId }`
- Rate limit: `rateLimitHttp(N, 60_000)` — but **key by uid, not IP** (see §6). Suggested 60/min/uid.
- Handler: `processJoinLiveStream(admin.firestore(), admin.firestore.FieldValue, admin.firestore.Timestamp, uid, req.body)` → 200 `{joined, alreadyActive, viewerCount, peakViewers}`.
- Effects (already in logic): `viewers/{uid}` doc + `viewerCount++` + `peakViewers=max` on `live_streams/{id}` (`liveStreaming.js:326-364`).

### 3.2 `POST /api/live/leave`
- Body: `{ streamId }` → `processLeaveLiveStream(...)` → 200 `{left, viewerCount, peakViewers}`. Never lowers peak, floors at 0 (`:368-399`).

### 3.3 `POST /api/live/gift`
- Body: `{ streamId, giftId, idempotencyKey }` → `processSendLiveGift(...)` → 200 result (same shape as CF).
- **Stricter rate limit** (money): e.g. 20/min/uid. Reject if `idempotencyKey` fails `IDEMPOTENCY_KEY_RE` (`:95`).
- Client must send a **stable** idempotencyKey per user-tap and **retry the same key** on transient network failure → no double debit (the txn already short-circuits duplicates `:113-131`).

### 3.4 `POST /api/live/heartbeat` (required companion — see §5)
- Body: `{ streamId }` → if `viewers/{uid}` active, bump `lastSeenAt`; else re-run `processJoinLiveStream` (mirrors `heartbeatLiveViewer` `:428-455`).

### 3.5 `cleanupStaleLiveViewers` → background timer (not an endpoint)
- Add `setInterval(runStaleViewerCleanup, 5*60_000).unref()` next to the existing chat-cleanup timer (`index.ts:399-404`), copying `liveStreaming.js:459-511` verbatim.
- **Multi-replica safety:** the per-viewer `runTransaction` re-reads `status==='active'` and `lastSeenAt` before delete (`:486-492`); a second instance sees the doc gone → returns false. So running on every replica is idempotent. Still, prefer a single "cleanup leader" (env flag) to reduce Firestore reads.

## 4. Client changes (`live_stream_repository.dart`)

Replace the three `_functions.httpsCallable(...)` calls with HTTP to the same server, reusing the **already-proven** `sendLiveGoLivePush` pattern (`:179-209`): derive `baseUrl` from `AppConstants.defaultSignalingUrl` (`wss→https`), fetch `await user.getIdToken()`, `http.post` with `Authorization: Bearer`, `.timeout`.

- `joinStream` `:486` → `POST /api/live/join` (fire-and-forget; on error, log — but **do not silently swallow** per user rule; surface via a returned status the UI can show).
- `leaveStream` `:495` → `POST /api/live/leave`.
- `sendGift` `:626` → `POST /api/live/gift`; parse body; on `>=400` map `error.code`→ the same exceptions the UI already handles (balance/precondition), preserving the optimistic local echo + authoritative confirmation flow.
- Add a periodic heartbeat (see §5).
- **Do NOT remove `firebase_functions` dep yet** — other features use it; only the live call sites change. This keeps the diff scoped.

> Note: `joinLiveStream`/`leaveLiveStream` were already best-effort from the viewer screen; keep them non-fatal. `sendGift` must remain **awaited** (it returns the authoritative result the UI animates).

## 5. Correctness gap this MUST close (from audit)

The audit found `heartbeatLiveViewer` is **defined but never called** by the client (`live_stream_repository.dart` only writes host `heartbeatAt`, not per-viewer `lastSeenAt`). If we port `cleanupStaleLiveViewers` (5-min `lastSeenAt` cutoff) **without** a client heartbeat, cleanup will **reap still-watching viewers and decrement `viewerCount` after 5 min** → counts decay for long watches.

Required in Phase 1:
- Viewer screen starts a `Timer.periodic` (~every 60–120 s) calling `POST /api/live/heartbeat` while the stream is open and app is foregrounded; stop on dispose/background.
- This makes `viewerCount` accurate AND finally gives a real **presence signal** (foundation for later watch-time analytics).
- `lastSeenAt` uses server clock (`Timestamp.now()`), so client clock skew is irrelevant.

## 6. Security hardening folded into the port (opportunistic, low-cost)

1. **Per-uid rate limiting.** Current `rateLimitHttp` keys by `req.path + req.ip` (`index.ts:81`). Add a uid-keyed variant (`${req.path}:uid:${req.uid}`) for join/leave/gift/heartbeat so a shared NAT IP doesn't throttle a whole dorm, and one abuser can't spam.
2. **`/api/live/notify` ownership check + rate limit** (audit C2/H1): verify `live_streams/{streamId}.hostUid === uid` and `status==='live'` before the FCM blast, and add `rateLimitHttp`. Natural to do in the same PR since it's the same file.
3. **Input validation at the boundary:** coerce/trim `streamId`, reject non-strings (the `process*` helpers already `normalizeId` `:42-45`, but add an explicit 400 before entering a transaction).
4. **Admin means no rule safety net for server writes** → the server code is now the *only* guard. Keep every existing check (status live, private gate `:322`, allowGifts `:154`, self-gift `:160`, balance `:176`) — none may be dropped in the copy.

## 7. Config & deploy (no paid services)

- **Server:** needs Firestore enabled + ADC/`GOOGLE_APPLICATION_CREDENTIALS` for `firebase-admin` (already required for `/api/live/notify`). No new Google product. `ANNOUNCED_IP`/media env unaffected.
- **Client build:** set `--dart-define=SIGNALING_URL=https://<host>` (the same value that also fixes the signaling/TURN gaps). Endpoints derive base URL from it.
- **No `firebase deploy --only functions`.** `functions/liveStreaming.js` can remain in-tree (Option B keeps it as the future Blaze path) or be marked not-deployed.

## 8. Migration & rollback plan (zero-downtime, reversible)

1. Ship server endpoints **alongside** the existing CF code (CFs simply aren't deployed on Spark, so no conflict).
2. Add a client flag, e.g. `AppConstants.useLiveServerEndpoints` (compile-time `bool.fromEnvironment`), default **false**.
3. Flip to HTTP path in a debug/dev build against the VPS; verify join/leave/gift/heartbeat + cleanup against `rules-tests` expectations.
4. Default the flag **true**; keep the `httpsCallable` branch as a one-line rollback for weeks.
5. After soak, delete the dead `httpsCallable` branch (no dead code, per user rule) and, if going Option B, slim `functions/liveStreaming.js` to re-export the shared module.

## 9. Testing plan (server has `node --test` already — `package.json:8`)

- **Unit:** port the existing gift invariants — duplicate idempotencyKey short-circuit, insufficient-balance reject, self-gift reject, private-stream reject, catalog-override (`gift_catalog/{id}` active/points checks). Reuse the assertions encoded in `rules-tests/live_streaming.rules.test.mjs` as a checklist.
- **Integration (against `demo-` Firestore emulator or a scratch project):** join→count 1→heartbeat→leave→count 0→peak retained; concurrent joins from 2 uids; stale cleanup only removes `lastSeenAt<=cutoff`.
- **Client contract test:** `live_tab_direct_join_test.dart` / `live_summary_and_scheduled_start_test.dart` updated to stub HTTP instead of `httpsCallable`.
- **Non-destructive gate:** `flutter analyze` on changed live files; `dart analyze lib`; server `tsc --noEmit` + `npm test`.

## 10. Risks / edge cases

| Risk | Mitigation |
|---|---|
| Server down → join/gift fail | join/leave already best-effort; gift shows a visible error (no silent swallow); Firestore `viewerCount` simply won't tick while down (acceptable, same as today). |
| Double-debit on retry | idempotencyKey + txn short-circuit (`:113-131`); client must reuse the key per tap. |
| Multi-replica cleanup races | txn re-check makes it idempotent; optional leader flag. |
| Admin bypasses rules → a server bug writes bad data | the copied checks are the guard; add server-side unit tests mirroring the rules tests. |
| `functions.https.HttpsError` coupling | §2 shim (Option A dep or Option B refactor). |
| Client still points at CF if flag off | parallel-run + explicit flag; no half-state because CFs aren't deployed anyway. |
| Clock skew on `lastSeenAt` | server `Timestamp.now()` only. |

## 11. Effort / file surface (for planning, not a promise)

- **Server:** new `server/src/live/` module (2–3 files) + ~4 `app.post` + 1 `setInterval` + uid rate limiter in `index.ts`. Logic copied from `liveStreaming.js`.
- **Client:** `live_stream_repository.dart` (4 methods + heartbeat timer), `live_stream_viewer_screen.dart` (start/stop heartbeat), `app_constants.dart` (flag), reuse `sendLiveGoLivePush` URL helper.
- **Tests:** server unit/integration + 2 client test files.
- **No rules/index changes. No paid plan. No `functions` deploy.**

## 12. Definition of done (Phase 1)

On **Spark**, with only the VPS + `SIGNALING_URL` define: a viewer joining a live increments `viewerCount` in real time (seen via the existing Firestore snapshot), a gift atomically debits sender / credits host and streams into `gifts`+`chat`, peak is retained, stale viewers are reaped by the timer, and heartbeats keep active viewers counted — all with the same tamper-proof guarantees the Cloud Functions were designed to provide, and a one-flag rollback path.
