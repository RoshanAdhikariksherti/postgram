```ts
// server/src/live/viewers.ts  — DESIGN SNIPPET ONLY (not written to repo)
// Mirrors functions/liveStreaming.js:304-399 (join/leave) + :428-455 (heartbeat) verbatim.
// Substitutions: functions.https.HttpsError -> LiveHttpError; FieldValue/Timestamp direct.
// uid MUST come from a verified Firebase ID token, never the request body.
import admin from 'firebase-admin';
import { LiveHttpError } from './errors.js';

const FieldValue = admin.firestore.FieldValue;
const Timestamp = admin.firestore.Timestamp;

function normalizeId(value: unknown): string {
  return typeof value === 'string' ? value.trim() : '';
}

export interface JoinResult {
  joined: boolean;
  alreadyActive: boolean;
  viewerCount: number;
  peakViewers: number;
}
export interface LeaveResult {
  left: boolean;
  viewerCount: number;
  peakViewers: number;
}
export type HeartbeatResult = JoinResult | { ok: true };
export interface ViewerInput {
  streamId?: unknown;
}

/** Join: idempotent, tamper-proof viewerCount + peakViewers (peak never lowered). */
export async function processJoinLiveStream(
  firestore: admin.firestore.Firestore,
  uid: string,
  data: ViewerInput,
): Promise<JoinResult> {
  const streamId = normalizeId(data && data.streamId);
  if (!streamId) {
    throw new LiveHttpError('invalid-argument', 'streamId is required.');
  }

  const streamRef = firestore.collection('live_streams').doc(streamId);
  const viewerRef = streamRef.collection('viewers').doc(uid);

  return firestore.runTransaction(async (tx) => {
    const streamSnap = await tx.get(streamRef);
    if (!streamSnap.exists) {
      throw new LiveHttpError('not-found', 'Live stream not found.');
    }
    const streamData = streamSnap.data() || {};
    if (streamData.status !== 'live') {
      throw new LiveHttpError('failed-precondition', 'Stream is not live.');
    }
    if (streamData.isPrivate === true && streamData.hostUid !== uid) {
      throw new LiveHttpError('permission-denied', 'Private stream.');
    }

    const viewerSnap = await tx.get(viewerRef);
    const currentCount = Math.max(0, Number.isFinite(streamData.viewerCount) ? Math.trunc(streamData.viewerCount) : 0);
    const currentPeak = Math.max(0, Number.isFinite(streamData.peakViewers) ? Math.trunc(streamData.peakViewers) : 0);
    const now = Timestamp.now();

    // Already an active viewer -> refresh presence, do NOT double-count.
    if (viewerSnap.exists && viewerSnap.data() && viewerSnap.data().status === 'active') {
      tx.update(viewerRef, {
        lastSeenAt: now,
        updatedAt: FieldValue.serverTimestamp(),
      });
      return { joined: false, alreadyActive: true, viewerCount: currentCount, peakViewers: currentPeak };
    }

    const nextCount = currentCount + 1;
    const nextPeak = Math.max(currentPeak, nextCount);

    tx.set(viewerRef, {
      uid,
      status: 'active',
      joinedAt: now,
      lastSeenAt: now,
      updatedAt: FieldValue.serverTimestamp(),
    });
    tx.update(streamRef, {
      viewerCount: nextCount,
      peakViewers: nextPeak,
    });

    return { joined: true, alreadyActive: false, viewerCount: nextCount, peakViewers: nextPeak };
  });
}

/** Leave: idempotent, floored at 0, never lowers peakViewers. */
export async function processLeaveLiveStream(
  firestore: admin.firestore.Firestore,
  uid: string,
  data: ViewerInput,
): Promise<LeaveResult> {
  const streamId = normalizeId(data && data.streamId);
  if (!streamId) {
    throw new LiveHttpError('invalid-argument', 'streamId is required.');
  }

  const streamRef = firestore.collection('live_streams').doc(streamId);
  const viewerRef = streamRef.collection('viewers').doc(uid);

  return firestore.runTransaction(async (tx) => {
    const streamSnap = await tx.get(streamRef);
    if (!streamSnap.exists) {
      return { left: false, viewerCount: 0, peakViewers: 0 };
    }
    const streamData = streamSnap.data() || {};
    const currentCount = Math.max(0, Number.isFinite(streamData.viewerCount) ? Math.trunc(streamData.viewerCount) : 0);
    const currentPeak = Math.max(0, Number.isFinite(streamData.peakViewers) ? Math.trunc(streamData.peakViewers) : 0);

    const viewerSnap = await tx.get(viewerRef);
    if (!viewerSnap.exists || !viewerSnap.data() || viewerSnap.data().status !== 'active') {
      return { left: false, viewerCount: currentCount, peakViewers: currentPeak };
    }

    const nextCount = Math.max(0, currentCount - 1);
    tx.delete(viewerRef);
    tx.update(streamRef, {
      viewerCount: nextCount,
      // peakViewers is never decreased.
    });

    return { left: true, viewerCount: nextCount, peakViewers: currentPeak };
  });
}

/** Heartbeat: refresh lastSeenAt for an active viewer; re-join if it was dropped. */
export async function processHeartbeatLiveViewer(
  firestore: admin.firestore.Firestore,
  uid: string,
  data: ViewerInput,
): Promise<HeartbeatResult> {
  const streamId = normalizeId(data && data.streamId);
  if (!streamId) {
    throw new LiveHttpError('invalid-argument', 'streamId is required.');
  }
  const viewerRef = firestore
    .collection('live_streams')
    .doc(streamId)
    .collection('viewers')
    .doc(uid);
  const snap = await viewerRef.get();
  if (!snap.exists || snap.data()?.status !== 'active') {
    // Presence expired / never created -> treat as a fresh join (idempotent).
    return processJoinLiveStream(firestore, uid, data);
  }
  await viewerRef.update({
    lastSeenAt: Timestamp.now(),
    updatedAt: FieldValue.serverTimestamp(),
  });
  return { ok: true };
}
```

## Faithfulness checklist vs `liveStreaming.js`

| Element | Source | Preserved |
|---|---|---|
| join: `streamId` required | `:305-308` | yes |
| join: stream exists / status live / private gate | `:314-324` | yes |
| join: already-active → refresh, no double count | `:331-342` | yes |
| join: `viewerCount+1`, `peakViewers=max` | `:344-357` | yes |
| join: `viewers/{uid}` fields (uid/status/joinedAt/lastSeenAt/updatedAt) | `:347-353` | yes |
| leave: missing stream → `{left:false,0,0}` | `:379-381` | yes |
| leave: not-active → no-op, keep counts | `:387-389` | yes |
| leave: `viewerCount-1` floor 0, **peak never lowered** | `:391-397` | yes |
| heartbeat: refresh `lastSeenAt`; re-join if dropped | `:428-455` | yes |
| `Timestamp.now()` server clock (skew-proof) | `:329/451` | yes |
| `FieldValue.serverTimestamp()` for `updatedAt` | `:334/452` | yes |

## Notes
- `joinedAt`/`lastSeenAt` use `Timestamp.now()` (server clock); `updatedAt` uses `serverTimestamp()` — matches the CF exactly. The cleanup job compares `lastSeenAt <= cutoff`, so heartbeat interval (< 5 min) must stay below `STALE_VIEWER_MS`.
- Admin bypasses rules → the private gate + status-live checks are the only guard for presence writes; keep them.
- `processHeartbeatLiveViewer` returns a `JoinResult` when re-joining (client can read the fresh `viewerCount`), else `{ok:true}` — mirrors the CF return contract.
- Response shapes (`joined/alreadyActive/viewerCount/peakViewers`, `left/...`) are what `routes.ts` returns as JSON; the Dart client treats join/leave/heartbeat as best-effort so the exact keys are informational, not UI-critical.
