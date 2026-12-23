const functions = require('firebase-functions');
const admin = require('firebase-admin');

const db = () => admin.firestore();

// Canonical server-authoritative gift catalog.
// Any client-supplied points, prices, wallet balances, or creator earnings are
// strictly ignored. Optionally overridden by admin-managed `gift_catalog/{id}`
// documents when present and `active !== false`.
const TRUSTED_GIFT_CATALOG = Object.freeze({
  rose: { id: 'rose', name: 'Rose', emoji: '🌹', points: 1, category: 'Flowers', isPremium: false },
  heart: { id: 'heart', name: 'Heart', emoji: '💖', points: 5, category: 'Love', isPremium: false },
  coffee: { id: 'coffee', name: 'Coffee', emoji: '☕', points: 10, category: 'Food', isPremium: false },
  clap: { id: 'clap', name: 'Clap', emoji: '👏', points: 20, category: 'Support', isPremium: false },
  love: { id: 'love', name: 'Love Letter', emoji: '💝', points: 30, category: 'Love', isPremium: false },
  fire: { id: 'fire', name: 'Fire', emoji: '🔥', points: 50, category: 'Hype', isPremium: false },
  music: { id: 'music', name: 'Music', emoji: '🎵', points: 80, category: 'Fun', isPremium: false },
  confetti: { id: 'confetti', name: 'Confetti', emoji: '🎉', points: 100, category: 'Celebration', isPremium: false },
  trophy: { id: 'trophy', name: 'Trophy', emoji: '🏆', points: 150, category: 'Achievement', isPremium: true },
  crown: { id: 'crown', name: 'Crown', emoji: '👑', points: 300, category: 'VIP', isPremium: true },
  rocket: { id: 'rocket', name: 'Rocket', emoji: '🚀', points: 500, category: 'Hype', isPremium: true },
  diamond: { id: 'diamond', name: 'Diamond', emoji: '💎', points: 1000, category: 'VIP', isPremium: true },
  unicorn: { id: 'unicorn', name: 'Unicorn', emoji: '🦄', points: 2000, category: 'Legendary', isPremium: true },
  castle: { id: 'castle', name: 'Castle', emoji: '🏰', points: 5000, category: 'Legendary', isPremium: true },
  lion: { id: 'lion', name: 'Lion', emoji: '🦁', points: 10000, category: 'Legendary', isPremium: true },
  star_shower: { id: 'star_shower', name: 'Star Shower', emoji: '🌟', points: 25000, category: 'Legendary', isPremium: true },
  galaxy: { id: 'galaxy', name: 'Galaxy', emoji: '🌌', points: 50000, category: 'Mythic', isPremium: true },
  dragon: { id: 'dragon', name: 'Dragon', emoji: '🐉', points: 100000, category: 'Mythic', isPremium: true },
});

const IDEMPOTENCY_KEY_RE = /^[A-Za-z0-9_-]{8,128}$/;
const STALE_VIEWER_MS = 5 * 60 * 1000;

function requireAuthUid(request) {
  const uid = request && request.auth && request.auth.uid;
  if (!uid) {
    throw new functions.https.HttpsError('unauthenticated', 'Sign in first.');
  }
  return uid;
}

function normalizeId(value) {
  if (typeof value !== 'string') return '';
  return value.trim();
}

function normalizeGiftId(value) {
  if (typeof value !== 'string') return '';
  return value.trim().toLowerCase().replace(/[^a-z0-9_]+/g, '_').replace(/^_+|_+$/g, '');
}

async function resolveAuthoritativeGift(firestore, rawGiftId) {
  const giftId = normalizeGiftId(rawGiftId);
  if (!giftId || !Object.prototype.hasOwnProperty.call(TRUSTED_GIFT_CATALOG, giftId)) {
    throw new functions.https.HttpsError('invalid-argument', 'Unknown gift id.');
  }
  const fallback = TRUSTED_GIFT_CATALOG[giftId];
  const catalogSnap = await firestore.collection('gift_catalog').doc(giftId).get();
  if (catalogSnap.exists) {
    const data = catalogSnap.data() || {};
    if (data.active === false) {
      throw new functions.https.HttpsError('failed-precondition', 'This gift is currently unavailable.');
    }
    const points = data.points;
    if (typeof points !== 'number' || !Number.isInteger(points) || points <= 0) {
      throw new functions.https.HttpsError('internal', 'Invalid gift catalog configuration.');
    }
    return {
      id: giftId,
      name: typeof data.name === 'string' && data.name.trim() ? data.name.trim() : fallback.name,
      emoji: typeof data.emoji === 'string' && data.emoji.trim() ? data.emoji.trim() : fallback.emoji,
      points,
    };
  }
  return {
    id: fallback.id,
    name: fallback.name,
    emoji: fallback.emoji,
    points: fallback.points,
  };
}

/**
 * Trusted server-side live gift transaction.
 *
 * Input: { streamId, giftId, idempotencyKey }
 * Strictly ignores any client-supplied points, price, balance, earnings, or userId.
 */
async function processSendLiveGift(firestore, FieldValue, uid, data) {
  const streamId = normalizeId(data && data.streamId);
  const idempotencyKey = normalizeId(data && data.idempotencyKey);
  if (!streamId) {
    throw new functions.https.HttpsError('invalid-argument', 'streamId is required.');
  }
  if (!IDEMPOTENCY_KEY_RE.test(idempotencyKey)) {
    throw new functions.https.HttpsError(
      'invalid-argument',
      'A valid idempotencyKey (8-128 alphanumeric, _ or - chars) is required.',
    );
  }

  const gift = await resolveAuthoritativeGift(firestore, data && data.giftId);
  if (!Number.isInteger(gift.points) || gift.points <= 0) {
    throw new functions.https.HttpsError('internal', 'Invalid authoritative gift value.');
  }

  const streamRef = firestore.collection('live_streams').doc(streamId);
  const idempotencyRef = streamRef.collection('gift_idempotency').doc(idempotencyKey);
  const senderWalletRef = firestore.collection('wallets').doc(uid);
  const senderUserRef = firestore.collection('users').doc(uid);

  return firestore.runTransaction(async (tx) => {
    const existingSnap = await tx.get(idempotencyRef);
    if (existingSnap.exists) {
      const existing = existingSnap.data() || {};
      if (existing.senderUid !== uid) {
        throw new functions.https.HttpsError(
          'permission-denied',
          'Idempotency key belongs to another user.',
        );
      }
      return {
        ok: true,
        duplicate: true,
        giftId: existing.giftId,
        giftDocId: existing.giftDocId,
        transactionId: existing.transactionId,
        points: existing.points,
        balanceAfter: existing.balanceAfter,
      };
    }

    const streamSnap = await tx.get(streamRef);
    if (!streamSnap.exists) {
      throw new functions.https.HttpsError('not-found', 'Live stream not found.');
    }
    const streamData = streamSnap.data() || {};
    const hostUid = normalizeId(streamData.hostUid);
    if (!hostUid) {
      throw new functions.https.HttpsError('failed-precondition', 'Stream host is missing.');
    }
    if (streamData.status !== 'live') {
      throw new functions.https.HttpsError(
        'failed-precondition',
        'Gifts can only be sent while the stream is live.',
      );
    }
    if (streamData.isPrivate === true && uid !== hostUid) {
      throw new functions.https.HttpsError(
        'permission-denied',
        'You do not have access to this private stream.',
      );
    }
    if (streamData.allowGifts === false) {
      throw new functions.https.HttpsError(
        'failed-precondition',
        'Gifts are disabled for this stream.',
      );
    }
    if (uid === hostUid) {
      throw new functions.https.HttpsError(
        'failed-precondition',
        'Hosts cannot send gifts to their own stream.',
      );
    }

    const senderWalletSnap = await tx.get(senderWalletRef);
    if (!senderWalletSnap.exists) {
      throw new functions.https.HttpsError(
        'failed-precondition',
        'Insufficient wallet balance.',
      );
    }
    const walletData = senderWalletSnap.data() || {};
    const senderBalance = walletData.balance;
    if (typeof senderBalance !== 'number' || !Number.isFinite(senderBalance) || senderBalance < gift.points) {
      throw new functions.https.HttpsError(
        'failed-precondition',
        'Insufficient wallet balance.',
      );
    }

    const senderUserSnap = await tx.get(senderUserRef);
    const senderProfile = senderUserSnap.exists ? (senderUserSnap.data() || {}) : {};
    const username = (
      typeof senderProfile.username === 'string' && senderProfile.username.trim()
        ? senderProfile.username.trim()
        : (typeof senderProfile.displayName === 'string' && senderProfile.displayName.trim()
          ? senderProfile.displayName.trim()
          : 'User')
    ).slice(0, 64);
    const photoUrl = typeof senderProfile.photoUrl === 'string' ? senderProfile.photoUrl : null;

    const hostWalletRef = firestore.collection('wallets').doc(hostUid);
    const hostLedgerRef = firestore
      .collection('users')
      .doc(hostUid)
      .collection('creator_stats')
      .doc('lifetime');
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
      type: 'live_gift_debit',
      direction: 'debit',
      amount: gift.points,
      balanceBefore: senderBalance,
      balanceAfter,
      giftId: gift.id,
      giftName: gift.name,
      streamId,
      recipientUid: hostUid,
      giftDocId: giftRef.id,
      idempotencyKey,
      createdAt: now,
    });

    tx.set(
      hostWalletRef,
      {
        earningsBalance: FieldValue.increment(gift.points),
        totalEarned: FieldValue.increment(gift.points),
        updatedAt: now,
      },
      { merge: true },
    );

    tx.set(hostTxRef, {
      type: 'live_gift_credit',
      direction: 'credit',
      amount: gift.points,
      giftId: gift.id,
      giftName: gift.name,
      streamId,
      senderUid: uid,
      giftDocId: giftRef.id,
      idempotencyKey,
      createdAt: now,
    });

    tx.set(
      hostLedgerRef,
      {
        lifetimeGiftEvents: FieldValue.increment(1),
        lifetimeGiftPoints: FieldValue.increment(gift.points),
        updatedAt: now,
      },
      { merge: true },
    );

    tx.set(giftRef, {
      userId: uid,
      username,
      photoUrl,
      giftId: gift.id,
      name: gift.name,
      emoji: gift.emoji,
      points: gift.points,
      transactionId: senderTxRef.id,
      sentAt: now,
    });

    tx.set(chatRef, {
      userId: uid,
      username,
      photoUrl,
      text: `sent ${gift.emoji} ${gift.name} (${gift.points} points)`,
      kind: 'gift',
      sentAt: now,
    });

    tx.set(idempotencyRef, {
      senderUid: uid,
      giftId: gift.id,
      giftDocId: giftRef.id,
      transactionId: senderTxRef.id,
      points: gift.points,
      balanceAfter,
      createdAt: now,
    });

    return {
      ok: true,
      duplicate: false,
      giftId: gift.id,
      giftDocId: giftRef.id,
      transactionId: senderTxRef.id,
      points: gift.points,
      balanceAfter,
    };
  });
}

async function processJoinLiveStream(firestore, FieldValue, Timestamp, uid, data) {
  const streamId = normalizeId(data && data.streamId);
  if (!streamId) {
    throw new functions.https.HttpsError('invalid-argument', 'streamId is required.');
  }

  const streamRef = firestore.collection('live_streams').doc(streamId);
  const viewerRef = streamRef.collection('viewers').doc(uid);

  return firestore.runTransaction(async (tx) => {
    const streamSnap = await tx.get(streamRef);
    if (!streamSnap.exists) {
      throw new functions.https.HttpsError('not-found', 'Live stream not found.');
    }
    const streamData = streamSnap.data() || {};
    if (streamData.status !== 'live') {
      throw new functions.https.HttpsError('failed-precondition', 'Stream is not live.');
    }
    if (streamData.isPrivate === true && streamData.hostUid !== uid) {
      throw new functions.https.HttpsError('permission-denied', 'Private stream.');
    }

    const viewerSnap = await tx.get(viewerRef);
    const currentCount = Math.max(0, Number.isFinite(streamData.viewerCount) ? Math.trunc(streamData.viewerCount) : 0);
    const currentPeak = Math.max(0, Number.isFinite(streamData.peakViewers) ? Math.trunc(streamData.peakViewers) : 0);
    const now = Timestamp.now();

    if (viewerSnap.exists && viewerSnap.data() && viewerSnap.data().status === 'active') {
      tx.update(viewerRef, {
        lastSeenAt: now,
        updatedAt: FieldValue.serverTimestamp(),
      });
      return {
        joined: false,
        alreadyActive: true,
        viewerCount: currentCount,
        peakViewers: currentPeak,
      };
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

    return {
      joined: true,
      alreadyActive: false,
      viewerCount: nextCount,
      peakViewers: nextPeak,
    };
  });
}

async function processLeaveLiveStream(firestore, FieldValue, uid, data) {
  const streamId = normalizeId(data && data.streamId);
  if (!streamId) {
    throw new functions.https.HttpsError('invalid-argument', 'streamId is required.');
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

exports.TRUSTED_GIFT_CATALOG = TRUSTED_GIFT_CATALOG;
exports.processSendLiveGift = processSendLiveGift;
exports.processJoinLiveStream = processJoinLiveStream;
exports.processLeaveLiveStream = processLeaveLiveStream;

exports.sendLiveGift = functions.https.onCall(async (request) => {
  const uid = requireAuthUid(request);
  return processSendLiveGift(db(), admin.firestore.FieldValue, uid, request.data);
});

exports.joinLiveStream = functions.https.onCall(async (request) => {
  const uid = requireAuthUid(request);
  return processJoinLiveStream(
    db(),
    admin.firestore.FieldValue,
    admin.firestore.Timestamp,
    uid,
    request.data,
  );
});

exports.leaveLiveStream = functions.https.onCall(async (request) => {
  const uid = requireAuthUid(request);
  return processLeaveLiveStream(db(), admin.firestore.FieldValue, uid, request.data);
});

exports.heartbeatLiveViewer = functions.https.onCall(async (request) => {
  const uid = requireAuthUid(request);
  const data = request.data;
  const streamId = normalizeId(data && data.streamId);
  if (!streamId) {
    throw new functions.https.HttpsError('invalid-argument', 'streamId is required.');
  }
  const viewerRef = db()
    .collection('live_streams')
    .doc(streamId)
    .collection('viewers')
    .doc(uid);
  const snap = await viewerRef.get();
  if (!snap.exists || snap.data().status !== 'active') {
    return processJoinLiveStream(
      db(),
      admin.firestore.FieldValue,
      admin.firestore.Timestamp,
      uid,
      data,
    );
  }
  await viewerRef.update({
    lastSeenAt: admin.firestore.Timestamp.now(),
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  });
  return { ok: true };
});

// Scheduled cleanup for stale viewer sessions (disconnected clients that never
// called leaveLiveStream). Never lowers peakViewers and floors viewerCount at 0.
exports.cleanupStaleLiveViewers = functions.scheduler.onSchedule(
  'every 5 minutes',
  async () => {
    const firestore = db();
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
          if (!freshViewer.exists || freshViewer.data().status !== 'active') {
            return false;
          }
          const lastSeen = freshViewer.data().lastSeenAt;
          if (lastSeen && typeof lastSeen.toMillis === 'function' && lastSeen.toMillis() > cutoff.toMillis()) {
            return false;
          }
          tx.delete(viewerDoc.ref);
          if (freshStream.exists) {
            const current = Math.max(
              0,
              Number.isFinite(freshStream.data().viewerCount)
                ? Math.trunc(freshStream.data().viewerCount)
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
      functions.logger.info('Cleaned up stale live viewers', { removed });
    }
  });
