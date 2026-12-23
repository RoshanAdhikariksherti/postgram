```ts
// server/src/live/routes.ts  — DESIGN SNIPPET ONLY (not written to repo)
// Express router: Bearer auth + per-UID rate limit + join/leave/heartbeat/gift.
// Mount in index.ts:  app.use('/api/live', liveRoutes);   (after express.json, :110)
// NOTE: admin.firestore() is resolved lazily inside handlers, NOT at module load,
//       because ES imports are hoisted and run before admin.initializeApp() (index.ts:16).
import { Router } from 'express';
import type { Request, Response, NextFunction } from 'express';
import admin from 'firebase-admin';
import { verifyFirebaseToken } from '../auth.js'; // extracted from index.ts:31-52
import { LiveHttpError } from './errors.js';
import { processSendLiveGift } from './gifts.js';
import {
  processJoinLiveStream,
  processLeaveLiveStream,
  processHeartbeatLiveViewer,
} from './viewers.js';

type AuthedRequest = Request & { uid?: string };
type RequestBody = Record<string, unknown>;

export const liveRoutes = Router();

// 1. Bearer auth middleware (applies to every route below)
liveRoutes.use(async (req: AuthedRequest, res: Response, next: NextFunction) => {
  const header = req.headers.authorization;
  if (!header || !header.startsWith('Bearer ')) {
    return res.status(401).json({ error: { code: 'unauthenticated', message: 'Sign in first.' } });
  }
  try {
    req.uid = await verifyFirebaseToken(header.slice(7));
    next();
  } catch {
    return res.status(401).json({ error: { code: 'unauthenticated', message: 'Invalid authentication token.' } });
  }
});

// 2. Per-UID rate limiter (existing index.ts limiter keys by IP; this keys by uid+path)
interface Bucket { count: number; resetAt: number; }
const buckets = new Map<string, Bucket>();

function rateLimitUid(max: number, windowMs: number) {
  return (req: AuthedRequest, res: Response, next: NextFunction): void => {
    const key = `${req.path}:${req.uid ?? req.ip ?? 'anon'}`;
    const now = Date.now();
    const bucket = buckets.get(key);
    if (!bucket || now > bucket.resetAt) {
      buckets.set(key, { count: 1, resetAt: now + windowMs });
      next();
      return;
    }
    if (++bucket.count > max) {
      res.status(429).json({ error: { code: 'resource-exhausted', message: 'Too many requests.' } });
      return;
    }
    next();
  };
}

// GC stale buckets so the map cannot grow unbounded (mirrors index.ts:95-101).
const bucketGc = setInterval(() => {
  const now = Date.now();
  for (const [key, bucket] of buckets.entries()) {
    if (now > bucket.resetAt) buckets.delete(key);
  }
}, 60_000);
bucketGc.unref();

// 3. Handler wrapper — maps LiveHttpError -> HTTP status + Functions-style body
type Processor = (uid: string, body: RequestBody) => Promise<unknown>;

function handle(fn: Processor) {
  return async (req: AuthedRequest, res: Response): Promise<void> => {
    const uid = req.uid;
    if (!uid) {
      res.status(401).json({ error: { code: 'unauthenticated', message: 'Sign in first.' } });
      return;
    }
    try {
      const result = await fn(uid, (req.body ?? {}) as RequestBody);
      res.json(result ?? { ok: true });
    } catch (error) {
      if (error instanceof LiveHttpError) {
        res.status(error.httpStatus).json({ error: { code: error.code, message: error.message } });
        return;
      }
      console.error('[live] route error:', error instanceof Error ? error.message : 'Unknown error');
      res.status(500).json({ error: { code: 'internal', message: 'Internal error.' } });
    }
  };
}

// 4. Endpoints (limits per action sensitivity; money = strictest)
const firestore = () => admin.firestore(); // lazy, request-time

liveRoutes.post('/join',      rateLimitUid(60, 60_000),  handle((uid, b) => processJoinLiveStream(firestore(), uid, b)));
liveRoutes.post('/leave',     rateLimitUid(60, 60_000),  handle((uid, b) => processLeaveLiveStream(firestore(), uid, b)));
liveRoutes.post('/heartbeat', rateLimitUid(120, 60_000), handle((uid, b) => processHeartbeatLiveViewer(firestore(), uid, b)));
liveRoutes.post('/gift',      rateLimitUid(20, 60_000),  handle((uid, b) => processSendLiveGift(firestore(), uid, b)));
```

## index.ts mount diff (illustrative, 2 edits)

```ts
// top imports
+ import { liveRoutes } from './live/routes.js';

// after app.use(express.json({ limit: '128kb' }));   (:110)
+ app.use('/api/live', liveRoutes);
```

## auth.ts extraction (required dependency)

`verifyFirebaseToken` currently lives inline in `index.ts:31-52` (admin path + `DEV_AUTH_API_KEY` Identity-Toolkit fallback). Extract it verbatim to `server/src/auth.ts` and re-import in BOTH `index.ts` and `live/routes.ts` so there is one auth implementation:

```ts
// server/src/auth.ts  (design)
import admin from 'firebase-admin';
const devAuthApiKey = process.env.DEV_AUTH_API_KEY?.trim();
export async function verifyFirebaseToken(token: string): Promise<string> {
  if (devAuthApiKey) { /* Identity Toolkit lookup, index.ts:32-49 */ }
  const decoded = await admin.auth().verifyIdToken(token, true); // :50-51
  return decoded.uid;
}
```
Keep the production guard (`DEV_AUTH_API_KEY` rejected when `NODE_ENV=production`, `index.ts:27-29`) in `index.ts`.

## Request/Response contract

| Route | Body in | 200 out | Errors |
|---|---|---|---|
| POST /api/live/join | `{streamId}` | `{joined, alreadyActive, viewerCount, peakViewers}` | 401 / 403 private / 404 / 409 not-live / 429 |
| POST /api/live/leave | `{streamId}` | `{left, viewerCount, peakViewers}` | 401 / 429 |
| POST /api/live/heartbeat | `{streamId}` | `{ok:true}` or join result | 401 / 404 / 409 / 429 |
| POST /api/live/gift | `{streamId, giftId, idempotencyKey}` | `{ok, duplicate, giftId, giftDocId, transactionId, points, balanceAfter}` | 400 / 401 / 403 / 404 / 409 (balance/precondition) / 429 |

Error body shape: `{ "error": { "code": "<functions-code>", "message": "<msg>" } }` — `code` strings match the old `FirebaseFunctionsException.code` so the Dart `LiveApiException.code` maps 1:1.

## Design decisions / gotchas

1. **Lazy `admin.firestore()`** — module load runs before `initializeApp()` (import hoisting); calling it at top level throws "no app". Resolved per-request instead.
2. **Auth before rate-limit** — `liveRoutes.use(auth)` runs first, so `req.uid` is set and the limiter can key by uid (not IP). Anonymous can't consume buckets because auth 401s first.
3. **Per-UID keying** — fixes the dorm/NAT problem (many users behind one IP aren't throttled together) while still capping one abuser. `path` is router-relative (`/gift`), stable across mounts.
4. **Bucket GC** — `setInterval(...).unref()` prevents unbounded `Map` growth and never blocks process exit (mirrors the server's existing limiter GC).
5. **Body trust** — only `streamId/giftId/idempotencyKey` are read; `uid` never from body. Points/balance/earnings are ignored inside `process*` (server-authoritative).
6. **CORS / size** — inherited from app-level `cors()` (`index.ts:105-109`) and `express.json({limit:'128kb'})` (`:110`); no router-local change needed.
7. **No `functions` deploy** — these HTTP endpoints replace the CFs on Spark; `functions/liveStreaming.js` stays as the future Blaze wrapper re-exporting the same `process*`.
8. **Multi-replica note** — the in-memory limiter is per-process; with horizontal scaling each instance has its own buckets (approximate global limit). Acceptable for Phase 1; a Redis limiter is a later hardening item, not required to make Live functional.

## Faithfulness vs blueprint §6

Matches the blueprint exactly, plus the two correctness details the sketch omitted: lazy `admin.firestore()` (load-order) and the bucket GC interval.
