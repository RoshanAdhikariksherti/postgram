```ts
// server/src/live/cleanup.ts  — DESIGN SNIPPET ONLY (not written to repo)
// Mirrors functions/liveStreaming.js:459-511 verbatim (scheduled stale-viewer reaper).
// No LiveHttpError: this is a background job, not a request handler; failures are logged.
// Wire in index.ts:  const liveCleanupTimer = startLiveCleanupTimer();
//                    void runStaleViewerCleanup().catch(...)  (initial pass, like :405)
import admin from 'firebase-admin';

const STALE_VIEWER_MS = 5 * 60 * 1000;

/**
 * Reap viewer sessions that disconnected without calling leave.
 * Never lowers peakViewers; floors viewerCount at 0. Idempotent per viewer doc,
 * so running on multiple replicas is safe (a second pass sees the doc gone).
 * Returns the number of viewers removed.
 */
export async function runStaleViewerCleanup(): Promise<number> {
  const firestore = admin.firestore();
  const cutoff = admin.firestore.Timestamp.fromMillis(Date.now() - STALE_VIEWER_MS);

  const liveStreams = await firestore
    .collection('live_streams')
    .where('status', '==', 'live')
    .limit(200)
    .get();

  let removed = 0;
  for (const streamDoc of liveStreams.docs) {
    const staleViewers = await streamDoc.ref
      .collection('viewers')
      .where('status', '==', 'active')
      .where('lastSeenAt', '<=', cutoff)
      .limit(200)
      .get();
    if (staleViewers.empty) continue;

    for (const viewerDoc of staleViewers.docs) {
      const didRemove = await firestore.runTransaction(async (tx) => {
        const [freshStream, freshViewer] = await Promise.all([
          tx.get(streamDoc.ref),
          tx.get(viewerDoc.ref),
        ]);
        if (!freshViewer.exists || freshViewer.data()?.status !== 'active') {
          return false;
        }
        const lastSeen = freshViewer.data()?.lastSeenAt as admin.firestore.Timestamp | undefined;
        if (lastSeen && typeof lastSeen.toMillis === 'function' && lastSeen.toMillis() > cutoff.toMillis()) {
          return false; // refreshed since the query snapshot -> not stale
        }
        tx.delete(viewerDoc.ref);
        if (freshStream.exists) {
          const current = Math.max(
            0,
            Number.isFinite(freshStream.data()?.viewerCount)
              ? Math.trunc(freshStream.data()!.viewerCount as number)
              : 0,
          );
          tx.update(streamDoc.ref, { viewerCount: Math.max(0, current - 1) });
        }
        return true;
      });
      if (didRemove) removed += 1;
    }
  }

  if (removed > 0) {
    console.log(JSON.stringify({ event: 'live_viewers_cleaned', removed, timestamp: new Date().toISOString() }));
  }
  return removed;
}

/**
 * Periodic reaper. Same setInterval(...).unref() shape as the existing chat
 * expiry job (index.ts:399-404). Opt-out via LIVE_CLEANUP_ENABLED=false for a
 * single-replica "leader" topology (see notes).
 */
export function startLiveCleanupTimer(): NodeJS.Timeout | null {
  if (process.env.LIVE_CLEANUP_ENABLED === 'false') {
    console.warn('LIVE_CLEANUP_ENABLED=false: stale-viewer cleanup disabled on this instance.');
    return null;
  }
  const timer = setInterval(() => {
    void runStaleViewerCleanup().catch((error) => {
      console.error('Stale live viewer cleanup failed:', error instanceof Error ? error.message : 'Unknown error');
    });
  }, 5 * 60_000);
  timer.unref();
  return timer;
}

/** For gracefulShutdown(): clearInterval(liveCleanupTimer). */
export function stopLiveCleanupTimer(timer: NodeJS.Timeout | null): void {
  if (timer) clearInterval(timer);
}
```

## index.ts wiring diff (illustrative)

```ts
// top imports
+ import { startLiveCleanupTimer, stopLiveCleanupTimer, runStaleViewerCleanup } from './live/cleanup.js';

// near the existing expiryCleanupTimer (:399-407)
+ const liveCleanupTimer = startLiveCleanupTimer();
+ void runStaleViewerCleanup().catch((e) =>
+   console.error('Initial live cleanup failed:', e instanceof Error ? e.message : e));

// gracefulShutdown() (:426-427)
+ stopLiveCleanupTimer(liveCleanupTimer);
```

## Faithfulness checklist vs `liveStreaming.js:459-511`

| Element | Source | Preserved |
|---|---|---|
| `STALE_VIEWER_MS = 5 min` | `:32` | yes |
| cutoff `Timestamp.fromMillis(Date.now()-STALE)` | `:463` | yes |
| scan `status=='live'` limit 200 | `:464-468` | yes |
| per-stream `viewers` where status active + `lastSeenAt<=cutoff` limit 200 | `:472-477` | yes |
| txn re-read stream+viewer; skip if not active | `:481-488` | yes |
| skip if `lastSeen.toMillis() > cutoff` (refreshed) | `:489-492` | yes |
| delete viewer + `viewerCount = max(0, current-1)` | `:493-501` | yes |
| peakViewers untouched | (never written) | yes |
| removed counter + log | `:505-509` | yes |

## Notes / decisions

1. **No `LiveHttpError`** — the CF cleanup never throws to a client (it is `scheduler.onSchedule`, `:459`). Errors surface only as process logs; the timer's `.catch` mirrors the existing chat-cleanup error handling (`index.ts:399-403`).
2. **`functions.logger.info` → structured `console.log(JSON)`** — matches the server's own logging style (`index.ts:410-418,425`).
3. **Idempotent across replicas** — the per-viewer `runTransaction` re-checks `status==='active'` and `lastSeenAt` inside the txn (`:486-492`); a concurrent instance sees the doc deleted → returns false. So running on every replica is safe, only wasteful.
4. **Leader option** — `LIVE_CLEANUP_ENABLED=false` lets you run the reaper on exactly one instance to cut Firestore reads when scaled. Default (unset) = enabled on all, which is correct-by-idempotency.
5. **`.unref()`** — timer never keeps the process alive; clean shutdown via `stopLiveCleanupTimer`.
6. **Correctness coupling with heartbeat** — this reaper only makes sense once the client sends heartbeats (< 5 min). Without the heartbeat (audit gap), it would wrongly reap active viewers. Port both together.
7. **Admin bypasses rules** — the `viewerCount` decrement writes a field the client can't touch (`firestore.rules:2829-2837`); admin is the only writer, so no rule change needed.
8. **Scale ceiling** — `limit(200)` streams × `limit(200)` viewers per pass, every 5 min, matches the CF. If live streams ever exceed 200 concurrent, paginate (`.startAfter`) — a Phase-2 concern, not Phase 1.
