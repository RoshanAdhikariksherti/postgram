```ts
// =============================================================================
// PHASE 1 SECURITY HARDENING — DESIGN SNIPPETS ONLY (not applied to repo)
// C2: live:host ownership verification  (server/src/sfu/live_p2p_signaling.ts + index.ts)
// H1: /api/live/notify streamId ownership + rate limit  (server/src/index.ts)
// Grounding: live_p2p_signaling.ts:38-61; index.ts:178-276, :316, :291-313 (callback pattern).
// =============================================================================
```

## C2 — `live:host` ownership verification

### `server/src/sfu/live_p2p_signaling.ts` diff

```ts
export class LiveP2PSignalingManager {
  private readonly sessions = new Map<string, LiveSession>();

  constructor(
    private readonly io: Server,
    // NEW: host-ownership verifier (Firestore-backed, injected from index.ts).
    // Resolves true only if live_streams/{streamId} exists AND hostUid === uid.
    private readonly authorizeHost?: (streamId: string, uid: string) => Promise<boolean>,
  ) {}

  registerSocket(socket: Socket, uid: string): void {
    const list = () => Array.from(this.sessions.values()).map(s => ({
      streamId: s.streamId, hostUid: s.hostUid, title: s.title, viewerCount: s.viewers.size,
    }));

    socket.on('live:host', async (data: unknown) => {           // <- now async
      if (!data || typeof data !== 'object') return;
      const { streamId, title } = data as { streamId?: unknown; title?: unknown };
      if (typeof streamId !== 'string' || !/^[a-zA-Z0-9_-]{1,128}$/.test(streamId)) return;
      if (this.sessions.has(streamId)) {
        socket.emit('live:host-failed', { reason: 'Stream id already live' });
        return;
      }
      // C2 FIX: prove the caller owns this stream before claiming it.
      if (this.authorizeHost) {
        let allowed = false;
        try { allowed = await this.authorizeHost(streamId, uid); }
        catch { allowed = false; }                            // fail closed
        if (!allowed) {
          socket.emit('live:host-failed', { reason: 'Not the owner of this stream' });
          return;
        }
      }
      this.sessions.set(streamId, {
        streamId, hostUid: uid, hostSocket: socket.id,
        title: typeof title === 'string' && title.length <= 200 ? title : 'Live',
        viewers: new Map(),
      });
      socket.join(`live:${streamId}`);
      this.io.emit('live:list-update', list());
      socket.emit('live:host-ready', { streamId });
    });
    // live:watch / live:relay-* / live:unwatch / live:stop / disconnect: UNCHANGED
  }
}
```

### `server/src/index.ts` diff (construction `:316`)

```ts
const liveP2PSignaling = new LiveP2PSignalingManager(io, async (streamId, uid) => {
  const doc = await admin.firestore().collection('live_streams').doc(streamId).get();
  if (!doc.exists) return false;
  const d = doc.data();
  return d?.hostUid === uid && (d?.status === 'live' || d?.status === 'scheduled');
});
```

## H1 — `/api/live/notify` ownership + rate limit

### `server/src/index.ts` diff (handler `:178`)

```ts
// H1 FIX (a): coarse IP rate limit — go-live pushes are rare (5/min/IP).
app.post('/api/live/notify', rateLimitHttp(5, 60_000), async (req, res) => {
  try {
    const authHeader = req.headers.authorization;
    if (!authHeader?.startsWith('Bearer ')) return res.status(401).json({ error: 'Unauthorized' });
    const uid = await verifyFirebaseToken(authHeader.slice(7));

    const streamId = String(req.body?.streamId || '').trim();
    if (!streamId) return res.status(400).json({ error: 'streamId required' });

    const db = admin.firestore();

    // H1 FIX (b): prove streamId belongs to THIS uid and is live, so an
    // authenticated user can't blast their followers with a foreign streamId.
    const streamDoc = await db.collection('live_streams').doc(streamId).get();
    const sd = streamDoc.data();
    if (!streamDoc.exists || sd?.hostUid !== uid) {
      return res.status(403).json({ error: 'Forbidden: not the host of this stream' });
    }
    if (sd?.status !== 'live') {
      return res.status(409).json({ error: 'Stream is not live' });
    }

    const userCol = db.collection('users');
    // existing host profile read + 500-follower FCM fan-out (:190-272) UNCHANGED
  } catch (error: any) {
    res.status(500).json({ error: error.message });
  }
});
```

## Faithfulness / impact checklist

| Item | Before | After |
|---|---|---|
| `live:host` accepts any uid for any unused streamId | yes (C2) | blocked unless `live_streams/{id}.hostUid===uid` |
| `live:host` handler sync | yes | async (await verifier) — safe, socket.io supports async handlers |
| Verifier failure/DB error | n/a | **fail closed** (`allowed=false`) |
| `/api/live/notify` streamId ownership | unchecked (H1) | 403 if not host |
| `/api/live/notify` live status | unchecked | 409 if not live |
| `/api/live/notify` rate limit | none (H1) | 5/min/IP |
| Follower fan-out / token pruning logic | — | unchanged |
| Existing `live:stop` hostUid check (`:128`) | present | still present (defense-in-depth) |

## Design decisions / notes

1. **Injected-callback pattern, not a Firestore import in the manager** — mirrors how `CallSignalingManager` already receives an authorizer (`index.ts:291-313`). Keeps the signaling manager transport-only and unit-testable (pass a stub).
2. **`live:host` is now async** — socket.io dispatches async handlers fine; the only new await is one Firestore `get()` per host-claim (rare, low-latency). No change to relay hot-path handlers.
3. **Status allows `scheduled` too** — a host adopting a scheduled stream claims signaling before/at go-live; `live` covers the normal case. Tighten to `live` only if the client always flips status before `live:host`.
4. **Fail closed** — a DB error in the verifier must NOT grant the claim; `catch { allowed = false }` prevents an outage from becoming an auth bypass.
5. **IP rate limit is coarse** — `rateLimitHttp` keys by IP (`index.ts:81`). Good enough for a rare, high-impact action. If per-uid is desired, add the uid-keyed limiter from `routes.ts` here after `verifyFirebaseToken` (uid known inside the handler). Note as optional.
6. **H1 residual** — even with the ownership check, a legit host can still spam their own followers; the 5/min/IP cap bounds it. A per-uid notify budget (e.g. 1/60s/stream) is a Phase-2 refinement.
7. **Client impact** — none. `live:host-failed` already handled by the app (`live_webrtc_service.dart` listens `live:host-failed`); a rejected claim now surfaces as "Not the owner". `/api/live/notify` is best-effort from `sendLiveGoLivePush` (errors logged, non-fatal, `live_stream_repository.dart:201-208`).
8. **Tests** — add `live_p2p.test.cjs` cases: host claim denied when `authorizeHost` returns false; allowed when true. `notify`: 403 non-owner, 409 non-live (via supertest against the app or a unit of the handler).

## Out of scope (unchanged here)
- `live:watch` still lets any authenticated uid join any live session (public streams are meant to be open; private gating is enforced by the join Cloud Function / `/api/live/join`, not the P2P relay). Flag for Phase 2 if relay-level private enforcement is wanted.
- No per-session viewer cap (H2) — separate item.
