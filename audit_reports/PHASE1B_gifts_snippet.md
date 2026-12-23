```ts
// server/src/live/gifts.ts  — DESIGN SNIPPET ONLY (not written to repo)
// Mirrors functions/liveStreaming.js:89-301 verbatim. Substitutions:
//   - functions.https.HttpsError(code, msg)  ->  LiveHttpError(code, msg)
//   - admin.firestore.FieldValue used directly (no param threading)
//   - uid comes from a verified Firebase ID token, never the request body
import admin from 'firebase-admin';
import { LiveHttpError } from './errors.js';
import { resolveAuthoritativeGift, IDEMPOTENCY_KEY_RE } from './gift_catalog.js';

const FieldValue = admin.firestore.FieldValue;

function normalizeId(value: unknown): string {
  return typeof value === 'string' ? value.trim() : '';
}

export interface LiveGiftResult {
  ok: boolean;
  duplicate: boolean;
  giftId: string;
  giftDocId: string;
  transactionId: string;
  points: number;
  balanceAfter: number;
}

export interface SendGiftInput {
  streamId?: unknown;
  giftId?: unknown;
  idempotencyKey?: unknown;
}

/**
 * Trusted server-side live gift transaction.
 * Strictly ignores any client-supplied points, price, balance, earnings, or userId.
 */
export async function processSendLiveGift(
  firestore: admin.firestore.Firestore,
  uid: string,
  data: SendGiftInput,
): Promise<LiveGiftResult> {
  const streamId = normalizeId(data && data.streamId);
  const idempotencyKey = normalizeId(data && data.idempotencyKey);
  if (!streamId) {
    throw new LiveHttpError('invalid-argument', 'streamId is required.');
  }
  if (!IDEMPOTENCY_KEY_RE.test(idempotencyKey)) {
    throw new LiveHttpError(
      'invalid-argument',
      'A valid idempotencyKey (8-128 alphanumeric, _ or - chars) is required.',
    );
  }

  const gift = await resolveAuthoritativeGift(firestore, data && data.giftId);
  if (!Number.isInteger(gift.points) || gift.points <= 0) {
    throw new LiveHttpError('internal', 'Invalid authoritative gift value.');
  }

  const streamRef = firestore.collection('live_streams').doc(streamId);
  const idempotencyRef = streamRef.collection('gift_idempotency').doc(idempotencyKey);
  const senderWalletRef = firestore.collection('wallets').doc(uid);
  const senderUserRef = firestore.collection('users').doc(uid);

  return firestore.runTransaction(async (tx) => {
    // --- idempotency short-circuit (dup tap / network retry) ---
    const existingSnap = await tx.get(idempotencyRef);
    if (existingSnap.exists) {
      const existing = existingSnap.data() || {};
      if (existing.senderUid !== uid) {
        throw new LiveHttpError('permission-denied', 'Idempotency key belongs to another user.');
      }
      return {
        ok: true, duplicate: true,
        giftId: existing.giftId, giftDocId: existing.giftDocId,
        transactionId: existing.transactionId, points: existing.points,
        balanceAfter: existing.balanceAfter,
      };
    }

    // --- stream eligibility ---
    const streamSnap = await tx.get(streamRef);
    if (!streamSnap.exists) throw new LiveHttpError('not-found', 'Live stream not found.');
    const streamData = streamSnap.data() || {};
    const hostUid = normalizeId(streamData.hostUid);
    if (!hostUid) throw new LiveHttpError('failed-precondition', 'Stream host is missing.');
    if (streamData.status !== 'live') {
      throw new LiveHttpError('failed-precondition', 'Gifts can only be sent while the stream is live.');
    }
    if (streamData.isPrivate === true && uid !== hostUid) {
      throw new LiveHttpError('permission-denied', 'You do not have access to this private stream.');
    }
    if (streamData.allowGifts === false) {
      throw new LiveHttpError('failed-precondition', 'Gifts are disabled for this stream.');
    }
    if (uid === hostUid) {
      throw new LiveHttpError('failed-precondition', 'Hosts cannot send gifts to their own stream.');
    }

    // --- sender wallet balance ---
    const senderWalletSnap = await tx.get(senderWalletRef);
    if (!senderWalletSnap.exists) {
      throw new LiveHttpError('failed-precondition', 'Insufficient wallet balance.');
    }
    const walletData = senderWalletSnap.data() || {};
    const senderBalance = walletData.balance;
    if (typeof senderBalance !== 'number' || !Number.isFinite(senderBalance) || senderBalance < gift.points) {
      throw new LiveHttpError('failed-precondition', 'Insufficient wallet balance.');
    }

    // --- sender profile ---
    const senderUserSnap = await tx.get(senderUserRef);
    const senderProfile = senderUserSnap.exists ? senderUserSnap.data() || {} : {};
    const username = (
      typeof senderProfile.username === 'string' && senderProfile.username.trim()
        ? senderProfile.username.trim()
        : typeof senderProfile.displayName === 'string' && senderProfile.displayName.trim()
          ? senderProfile.displayName.trim()
          : 'User'
    ).slice(0, 64);
    const photoUrl = typeof senderProfile.photoUrl === 'string' ? senderProfile.photoUrl : null;

    const hostWalletRef = firestore.collection('wallets').doc(hostUid);
    const hostLedgerRef = firestore.collection('users').doc(hostUid).collection('creator_stats').doc('lifetime');
    const giftRef = streamRef.collection('gifts').doc();
    const chatRef = streamRef.collection('chat').doc();
    const senderTxRef = senderWalletRef.collection('transactions').doc();
    const hostTxRef = hostWalletRef.collection('transactions').doc();
    const balanceAfter = senderBalance - gift.points;
    const now = FieldValue.serverTimestamp();

    tx.update(senderWalletRef, {
      balance: balanceAfter,
      totalSpent: FieldValue.increment(gift.points),
      updatedAt: now,
    });
    tx.set(senderTxRef, {
      type: 'live_gift_debit', direction: 'debit', amount: gift.points,
      balanceBefore: senderBalance, balanceAfter, giftId: gift.id, giftName: gift.name,
      streamId, recipientUid: hostUid, giftDocId: giftRef.id, idempotencyKey, createdAt: now,
    });
    tx.set(hostWalletRef, {
      earningsBalance: FieldValue.increment(gift.points),
      totalEarned: FieldValue.increment(gift.points),
      updatedAt: now,
    }, { merge: true });
    tx.set(hostTxRef, {
      type: 'live_gift_credit', direction: 'credit', amount: gift.points,
      giftId: gift.id, giftName: gift.name, streamId, senderUid: uid,
      giftDocId: giftRef.id, idempotencyKey, createdAt: now,
    });
    tx.set(hostLedgerRef, {
      lifetimeGiftEvents: FieldValue.increment(1),
      lifetimeGiftPoints: FieldValue.increment(gift.points),
      updatedAt: now,
    }, { merge: true });
    tx.set(giftRef, {
      userId: uid, username, photoUrl, giftId: gift.id, name: gift.name, emoji: gift.emoji,
      points: gift.points, transactionId: senderTxRef.id, sentAt: now,
    });
    tx.set(chatRef, {
      userId: uid, username, photoUrl,
      text: `sent ${gift.emoji} ${gift.name} (${gift.points} points)`,
      kind: 'gift', sentAt: now,
    });
    tx.set(idempotencyRef, {
      senderUid: uid, giftId: gift.id, giftDocId: giftRef.id,
      transactionId: senderTxRef.id, points: gift.points, balanceAfter, createdAt: now,
    });

    return {
      ok: true, duplicate: false,
      giftId: gift.id, giftDocId: giftRef.id, transactionId: senderTxRef.id,
      points: gift.points, balanceAfter,
    };
  });
}
```

## Depends on (defined in the same module, blueprint §2/§3)

- `errors.ts`: `LiveHttpError` (`(code, message)` ctor; `code` union → HTTP status).
- `gift_catalog.ts`: `IDEMPOTENCY_KEY_RE = /^[A-Za-z0-9_-]{8,128}$/` and
  `resolveAuthoritativeGift(firestore, rawGiftId)` — verbatim from `liveStreaming.js:52-81`
  (trusted catalog `TRUSTED_GIFT_CATALOG` `:10-29`, optional admin `gift_catalog/{id}` override
  with `active`/integer checks). Returns `{ id, name, emoji, points }`.

## Faithfulness checklist vs `liveStreaming.js:89-301`

| Element | Preserved |
|---|---|
| idempotency key regex + dup short-circuit + cross-user guard | yes (`:95,113-131`) |
| stream exists / host present / status live / private / allowGifts / self-gift | yes (`:133-165`) |
| wallet exists + `balance >= points` | yes (`:167-181`) |
| username/displayName fallback, slice 64, photoUrl | yes (`:183-192`) |
| debit sender (`balance`, `totalSpent`) | yes (`:207-211`) |
| sender + host transaction docs (`live_gift_debit`/`credit`) | yes (`:213-249`) |
| host wallet `earningsBalance`/`totalEarned` merge | yes (`:228-236`) |
| creator `lifetime` ledger increments | yes (`:251-259`) |
| immutable `gifts/{}` + `chat kind:'gift'` fan-out | yes (`:261-280`) |
| `gift_idempotency/{key}` record | yes (`:282-290`) |
| `serverTimestamp()` for all `createdAt`/`sentAt`/`updatedAt` | yes (`:205`) |
| return shape `{ok,duplicate,giftId,giftDocId,transactionId,points,balanceAfter}` | yes (`:292-300`) |

## Notes
- Admin SDK bypasses Firestore rules, so these in-code checks are the ONLY guard — none may be dropped.
- `uid` must be injected from `verifyFirebaseToken` in `routes.ts`, never from `req.body`.
- `runTransaction` retries internally on contention; idempotency record makes retries safe & non-double-charging.
- `gifts`/`chat` docs written here are consumed by existing client snapshot streams (`streamGiftEvents`, `streamChat`) — no client read change.
