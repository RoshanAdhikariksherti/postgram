# PHASE 1 — OPTION B BLUEPRINT (design only, no repo files changed)

Port live Cloud Functions → Node server module, transaction logic extracted into a **shared `server/src/live/` module** (single source of truth), `functions/liveStreaming.js` slimmed to a thin future-Blaze wrapper. All snippets are **illustrative contracts**, not applied edits.

Grounding: `functions/liveStreaming.js:89/304/368/428/459`, `server/src/index.ts:31-52/78-93/131-148/399-407`, `live_stream_repository.dart:179-209/486-500/626-646`, `live_stream_viewer_screen.dart:103-127/145-166/463-484`, `app_constants.dart:8-10/24-26`.

---

## 1. Server module layout

```
server/src/live/
  errors.ts        // LiveHttpError + code→HTTP map (replaces functions.https.HttpsError)
  gift_catalog.ts  // TRUSTED_GIFT_CATALOG + resolveAuthoritativeGift (verbatim)
  gifts.ts         // processSendLiveGift (verbatim logic, LiveHttpError)
  viewers.ts       // processJoinLiveStream / processLeaveLiveStream / processHeartbeatLiveViewer
  cleanup.ts       // runStaleViewerCleanup (verbatim) + startLiveCleanupTimer
  routes.ts        // express.Router: requireLiveAuth + uid rate limit + 4 endpoints
```

`index.ts` adds two lines: `app.use('/api/live', liveRoutes)` and `startLiveCleanupTimer()`.

---

## 2. `errors.ts`

```ts
export type LiveCode =
  | 'unauthenticated' | 'permission-denied' | 'invalid-argument'
  | 'not-found' | 'failed-precondition' | 'internal';

const CODE_TO_HTTP: Record<LiveCode, number> = {
  'unauthenticated': 401, 'permission-denied': 403, 'invalid-argument': 400,
  'not-found': 404, 'failed-precondition': 409, 'internal': 500,
};

export class LiveHttpError extends Error {
  constructor(public readonly code: LiveCode, message: string) { super(message); }
  get httpStatus(): number { return CODE_TO_HTTP[this.code] ?? 500; }
}
```

This is the **only** substitution made when copying `process*`: `functions.https.HttpsError` → `LiveHttpError` (same constructor signature `(code, message)`). Every check stays.

---

## 3. `gifts.ts` — verbatim transaction, neutral error

```ts
import admin from 'firebase-admin';
import { LiveHttpError } from './errors.js';
import { resolveAuthoritativeGift, IDEMPOTENCY_KEY_RE } from './gift_catalog.js';

const normalizeId = (v: unknown): string => typeof v === 'string' ? v.trim() : '';

export interface GiftResult {
  ok: boolean; duplicate: boolean; giftId: string; giftDocId: string;
  transactionId: string; points: number; balanceAfter: number;
}

// Body copied 1:1 from functions/liveStreaming.js:89-301. Throws LiveHttpError.
export async function processSendLiveGift(
  firestore: admin.firestore.Firestore,
  uid: string,
  data: { streamId?: unknown; giftId?: unknown; idempotencyKey?: unknown },
): Promise<GiftResult> {
  const streamId = normalizeId(data.streamId);
  const idempotencyKey = normalizeId(data.idempotencyKey);
  if (!streamId) throw new LiveHttpError('invalid-argument', 'streamId is required.');
  if (!IDEMPOTENCY_KEY_RE.test(idempotencyKey))
    throw new LiveHttpError('invalid-argument', 'A valid idempotencyKey is required.');
  const gift = await resolveAuthoritativeGift(firestore, data.giftId);

  const streamRef = firestore.collection('live_streams').doc(streamId);
  const idempotencyRef = streamRef.collection('gift_idempotency').doc(idempotencyKey);
  const senderWalletRef = firestore.collection('wallets').doc(uid);
  // ... identical checks: stream exists / status==='live' / private gate /
  //     allowGifts!==false / uid!==hostUid / wallet balance >= points ...
  // ... identical tx: debit sender, credit host wallet + creator_stats ledger,
  //     write gifts/{}, chat kind:'gift', gift_idempotency/{key} ...
  return firestore.runTransaction(async (tx) => { /* verbatim */ } as never);
}
```

`gift_catalog.ts` = `TRUSTED_GIFT_CATALOG` (`liveStreaming.js:10-29`), `IDEMPOTENCY_KEY_RE` (`:31`), `normalizeGiftId`, `resolveAuthoritativeGift` (`:52-81`) copied verbatim (admin-managed `gift_catalog/{id}` override + `active`/integer checks preserved).

---

## 4. `viewers.ts`

```ts
export async function processJoinLiveStream(firestore, uid, data): Promise<JoinResult> { /* verbatim :304-366 */ }
export async function processLeaveLiveStream(firestore, uid, data): Promise<LeaveResult> { /* verbatim :368-399 */ }

// New: extracted from the heartbeatLiveViewer call wrapper (:428-455).
export async function processHeartbeatLiveViewer(firestore, uid, data) {
  const streamId = (typeof data.streamId === 'string' ? data.streamId : '').trim();
  if (!streamId) throw new LiveHttpError('invalid-argument', 'streamId is required.');
  const viewerRef = firestore.collection('live_streams').doc(streamId).collection('viewers').doc(uid);
  const snap = await viewerRef.get();
  if (!snap.exists || snap.data()?.status !== 'active') {
    return processJoinLiveStream(firestore, uid, data);   // re-join if dropped
  }
  await viewerRef.update({
    lastSeenAt: admin.firestore.Timestamp.now(),
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  });
  return { ok: true };
}
```

`processJoinLiveStream` keeps the private-stream gate (`:322`) and `peakViewers=max` (`:345`); `processLeaveLiveStream` keeps "never lowers peak, floor 0" (`:391-397`). `Timestamp.now()` is server clock → client skew irrelevant.

---

## 5. `cleanup.ts`

```ts
import admin from 'firebase-admin';
const STALE_VIEWER_MS = 5 * 60 * 1000;

export async function runStaleViewerCleanup(): Promise<number> {
  // verbatim liveStreaming.js:462-507: query status=='live' limit 200,
  // per-stream viewers where status=='active' && lastSeenAt<=cutoff limit 200,
  // per-viewer runTransaction re-check (status active + lastSeen<=cutoff)
  //   → delete viewer + viewerCount = max(0, current-1). Returns removed count.
  return 0;
}

export function startLiveCleanupTimer(): NodeJS.Timeout {
  const t = setInterval(() => {
    runStaleViewerCleanup()
      .then((n) => { if (n > 0) console.log(JSON.stringify({ event: 'live_viewers_cleaned', removed: n })); })
      .catch((e) => console.error('live cleanup failed:', e instanceof Error ? e.message : e));
  }, 5 * 60_000);
  t.unref();
  return t;
}
```

Same `setInterval(...).unref()` shape the server already uses for chat expiry (`index.ts:399-404`). **Multi-replica safe**: the per-viewer txn re-check deletes a doc exactly once; a second instance sees it gone → no-op. Optional `LIVE_CLEANUP_LEADER=true` env to run on one replica only.

---

## 6. `routes.ts` — auth + per-uid rate limit + endpoints

```ts
import { Router } from 'express';
import admin from 'firebase-admin';
import { LiveHttpError } from './errors.js';
import { processSendLiveGift } from './gifts.js';
import { processJoinLiveStream, processLeaveLiveStream, processHeartbeatLiveViewer } from './viewers.js';

// verifyFirebaseToken is imported from a shared auth helper (extracted from index.ts:31-52).
import { verifyFirebaseToken } from '../auth.js';

export const liveRoutes = Router();

// --- Bearer auth middleware (mirrors the /api/turn/credentials guard) ---
liveRoutes.use(async (req, _res, next) => {
  try {
    const h = req.headers.authorization;
    if (!h?.startsWith('Bearer ')) throw new LiveHttpError('unauthenticated', 'Sign in first.');
    (req as any).uid = await verifyFirebaseToken(h.slice(7));
    next();
  } catch (e) { next(e); }
});

// --- per-UID rate limit (new; existing rateLimitHttp keys by IP) ---
const buckets = new Map<string, { count: number; resetAt: number }>();
function rateLimitUid(max: number, windowMs: number) {
  return (req, res, next) => {
    const key = `${req.path}:${(req as any).uid}`;
    const now = Date.now();
    const b = buckets.get(key);
    if (!b || now > b.resetAt) { buckets.set(key, { count: 1, resetAt: now + windowMs }); return next(); }
    if (++b.count > max) return res.status(429).json({ error: { code: 'resource-exhausted', message: 'Too many requests' } });
    next();
  };
}

const handle = (fn: (uid: string, body: any) => Promise<unknown>) =>
  async (req, res) => {
    try { res.json(await fn((req as any).uid, req.body ?? {})); }
    catch (e) {
      if (e instanceof LiveHttpError) return res.status(e.httpStatus).json({ error: { code: e.code, message: e.message } });
      console.error('live route error:', e); return res.status(500).json({ error: { code: 'internal', message: 'Internal error' } });
    }
  };

const db = () => admin.firestore();
liveRoutes.post('/join',     rateLimitUid(60, 60_000), handle((uid, b) => processJoinLiveStream(db(), uid, b)));
liveRoutes.post('/leave',    rateLimitUid(60, 60_000), handle((uid, b) => processLeaveLiveStream(db(), uid, b)));
liveRoutes.post('/heartbeat',rateLimitUid(120, 60_000), handle((uid, b) => processHeartbeatLiveViewer(db(), uid, b)));
liveRoutes.post('/gift',     rateLimitUid(20, 60_000), handle((uid, b) => processSendLiveGift(db(), uid, b)));
```

Client→server trust: uid comes **only** from the verified token, never from the body (mirrors `requireAuthUid`). Client-supplied points/balance/userId remain ignored inside the copied logic.

---

## 7. `index.ts` wiring diff (illustrative)

```
+ import { liveRoutes } from './live/routes.js';
+ import { startLiveCleanupTimer, runStaleViewerCleanup } from './live/cleanup.js';

  app.use(express.json({ limit: '128kb' }));          // already :110
+ app.use('/api/live', liveRoutes);                    // join/leave/heartbeat/gift

  const expiryCleanupTimer = setInterval(...);         // already :399
+ const liveCleanupTimer = startLiveCleanupTimer();
+ void runStaleViewerCleanup().catch(...);             // initial pass, like :405

  // gracefulShutdown(): clearInterval(liveCleanupTimer) alongside :426-427
```

`/api/live/notify` (`:178`) stays where it is; Phase 1 hardening adds an ownership check (`live_streams/{streamId}.hostUid===uid && status==='live'`) + `rateLimitHttp` there (audit C2/H1) — same file, low cost.

`functions/liveStreaming.js` becomes: `const { processSendLiveGift } = require('../../server/dist/live/gifts')`-style re-export **or** is left in-tree but marked not-deployed. Recommend: keep `functions/` importing the shared compiled module so the Blaze path (if ever enabled) reuses identical logic — no drift.

---

## 8. Client — `app_constants.dart` diff (flag + base URL)

```dart
  // existing :8-10
  static const String defaultSignalingUrl = String.fromEnvironment('SIGNALING_URL', defaultValue: '');

  // NEW: one-line rollback switch (default OFF until server soak).
  static const bool useLiveServerEndpoints =
      bool.fromEnvironment('USE_LIVE_SERVER_ENDPOINTS', defaultValue: false);

  // NEW: shared http(s) base derived from the ws(s) signaling URL
  //       (same rewrite already proven in sendLiveGoLivePush).
  static String get liveApiBaseUrl {
    final raw = defaultSignalingUrl.trim();
    if (raw.isEmpty) return '';
    return raw
        .replaceFirst('wss://', 'https://')
        .replaceFirst('ws://', 'http://')
        .replaceAll(RegExp(r'/+$'), '');
  }
```

---

## 9. Client — `live_stream_repository.dart` diff

Add one private helper, then route the 4 call sites through it. `http`, `dart:convert`, `FirebaseAuth`, `_uuid` are **already imported** (used by `sendLiveGoLivePush` `:179-209` and `sendGift` `:637`) — no new deps.

```dart
  /// POST to the live server; returns decoded JSON or throws [LiveApiException]
  /// carrying a `code` that mirrors the old FirebaseFunctionsException so UI
  /// error handling is unchanged.
  Future<Map<String, dynamic>> _livePost(String path, Map<String, dynamic> body) async {
    final base = AppConstants.liveApiBaseUrl;
    final user = FirebaseAuth.instance.currentUser;
    if (base.isEmpty || user == null) {
      throw LiveApiException('unavailable', 'Live server not configured / not signed in.');
    }
    final token = await user.getIdToken();
    final res = await http
        .post(Uri.parse('$base/api/live/$path'),
            headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
            body: jsonEncode(body))
        .timeout(const Duration(seconds: 15));
    final decoded = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode >= 400) {
      final err = (decoded['error'] as Map?) ?? const {};
      throw LiveApiException('${err['code'] ?? 'internal'}', '${err['message'] ?? 'Live request failed.'}');
    }
    return decoded;
  }
```

`LiveApiException` = tiny class `{ final String code; final String message; }` colocated in the repository file.

**joinStream** (`:486-491`) — before/after:
```dart
  Future<void> joinStream(String streamId) async {
    if (streamId.isEmpty) return;
    if (AppConstants.useLiveServerEndpoints) {
      await _livePost('join', {'streamId': streamId});
    } else {
      await _functions.httpsCallable('joinLiveStream').call({'streamId': streamId}); // rollback
    }
  }
```

**leaveStream** (`:495-500`) — identical pattern → `_livePost('leave', {...})`.

**sendGift** (`:626-646`) — must stay **awaited** and return the same map shape:
```dart
  Future<Map<String, dynamic>> sendGift({required String streamId, required String giftId, String? idempotencyKey}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in to send a live gift.');
    final key = (idempotencyKey?.trim().isNotEmpty ?? false) ? idempotencyKey!.trim() : _uuid.v4();
    if (AppConstants.useLiveServerEndpoints) {
      return await _livePost('gift', {'streamId': streamId, 'giftId': giftId, 'idempotencyKey': key});
    }
    final result = await _functions.httpsCallable('sendLiveGift').call<Map<String, dynamic>>({...}); // rollback
    return Map<String, dynamic>.from(result.data);
  }
```
The gift UI (`live_stream_viewer_screen.dart:718,1242`) reads `result['duplicate']`, `['points']`, `['balanceAfter']` — server returns the identical keys, so **no UI change**.

**NEW heartbeat method:**
```dart
  Future<void> heartbeatLive(String streamId) async {
    if (streamId.isEmpty) return;
    if (AppConstants.useLiveServerEndpoints) {
      await _livePost('heartbeat', {'streamId': streamId});
    } else {
      await _functions.httpsCallable('heartbeatLiveViewer').call({'streamId': streamId});
    }
  }
```

---

## 10. Client — `live_stream_viewer_screen.dart` heartbeat timer diff

The screen already: observes lifecycle (`:105`), sets `_joined` after join, cancels subs in `_leaveCurrentStream` (`:145-166`) and `dispose` (`:463-484`). Add a periodic heartbeat tied to `_joined`.

```dart
  Timer? _heartbeatTimer;                                   // near :100

  void _startHeartbeat(String id) {
    _heartbeatTimer?.cancel();
    if (!AppConstants.useLiveServerEndpoints) return;
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 90), (_) {
      if (_joined && widget.isActive && mounted) {
        unawaited(_repo?.heartbeatLive(id).catchError((_) {})); // best-effort, logged
      }
    });
  }
  void _stopHeartbeat() { _heartbeatTimer?.cancel(); _heartbeatTimer = null; }
```

- Call `_startHeartbeat(id)` right after a successful join (after `_joined = true`, near `:189`).
- Call `_stopHeartbeat()` in `_leaveCurrentStream` (`:145`) and in `dispose` (`:463`).
- In the existing `AppLifecycleState.resumed` handler (audit `:325-334`) → `_startHeartbeat`; on `paused` → `_stopHeartbeat` (don't count a backgrounded viewer).

Interval 90 s < the 5-min `STALE_VIEWER_MS` cutoff → an active viewer is never reaped; a closed/disconnected one stops heartbeating and is reaped within ≤5 min. **This is the fix for the audit's "counts decay for long watches" gap.**

---

## 11. Response / error contract (server ⇄ client)

| Call | 200 body | On failure |
|---|---|---|
| join | `{joined, alreadyActive, viewerCount, peakViewers}` | 401/403/404/409 `{error:{code,message}}` |
| leave | `{left, viewerCount, peakViewers}` | 401/… |
| heartbeat | `{ok:true}` or join result | 401/404 |
| gift | `{ok, duplicate, giftId, giftDocId, transactionId, points, balanceAfter}` | 400/401/403/404/409 (balance/precondition) |

`code` strings are the Functions codes (`permission-denied`, `failed-precondition`, …) so the Dart `LiveApiException.code` maps 1:1 to whatever the UI already checks.

---

## 12. Invariants preserved (do not drop in the copy)

- Gift: idempotency short-circuit (`:113-131`), stream-live (`:142`), private (`:148`), allowGifts (`:154`), no self-gift (`:160`), balance check (`:176`), atomic wallet+ledger+gifts+chat writes (`:207-290`).
- Join/leave: private gate (`:322`), peak monotonic (`:345/397`), count floor 0 (`:391`).
- Cleanup: txn re-check before delete (`:486-492`).
- Server is now the **only** guard (admin bypasses rules) → these checks are load-bearing; the rules themselves stay for client-write protection and `rules-tests` must remain green.

---

## 13. Test surface (server has `node --test`, `package.json:8`)

- `server/test/live_gifts.test.cjs`: duplicate key, insufficient balance, self-gift, private, allowGifts=false, catalog override.
- `server/test/live_viewers.test.cjs`: join→1, heartbeat keeps active, leave→0 peak kept, concurrent 2 uids, cleanup reaps only stale.
- Dart: update `live_tab_direct_join_test.dart` / `live_summary_and_scheduled_start_test.dart` to stub `_livePost` (inject a fake `http.Client` or a repository seam) for both flag states.
- Gates: `tsc --noEmit` + `npm test` (server); `flutter analyze` touched files + `dart analyze lib` (client).

---

## 14. Rollout

1. Deploy server module (flag `USE_LIVE_SERVER_ENDPOINTS` OFF on client → CF branch, but CFs aren't deployed on Spark, so OFF just means "feature inert as today").
2. Dev build with `--dart-define=USE_LIVE_SERVER_ENDPOINTS=true --dart-define=SIGNALING_URL=https://<vps>` → verify join/leave/gift/heartbeat/cleanup live.
3. Default the flag true; keep the `httpsCallable` branch as rollback.
4. After soak, delete the rollback branch + slim `functions/liveStreaming.js` to re-export the shared module (no dead code).

**No Blaze. No `firebase deploy --only functions`. No rules/index changes.**
