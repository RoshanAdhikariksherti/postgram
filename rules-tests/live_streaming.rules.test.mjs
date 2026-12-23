// Firebase Emulator security-rules tests for Postgram Live Streaming
// remediation (rtc_peers, gifts/wallets, viewerCount/peakViewers, chat).
//
// Run via:
//   firebase emulators:exec --only firestore --project demo-postgram \
//     "node live_streaming.rules.test.mjs"

import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, resolve } from 'node:path';
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  doc,
  getDoc,
  setDoc,
  updateDoc,
  deleteDoc,
  addDoc,
  collection,
  writeBatch,
  serverTimestamp,
  Timestamp,
} from 'firebase/firestore';

const __dirname = dirname(fileURLToPath(import.meta.url));
const rules = readFileSync(resolve(__dirname, '..', 'firestore.rules'), 'utf8');

const PROJECT = 'demo-postgram';
const PORT = 8081;

const HOST = 'host_uid';
const VIEWER = 'viewer_uid';
const OTHER_VIEWER = 'other_viewer_uid';
const MALLORY = 'mallory_uid';
const STREAM = 'stream_public';
const PRIVATE_STREAM = 'stream_private';
const SCHEDULED_STREAM = 'stream_scheduled';
const NO_COMMENTS_STREAM = 'stream_no_comments';

const VALID_OFFER = { sdp: 'v=0\r\no=- 1 2 IN IP4 127.0.0.1\r\n', type: 'offer' };
const VALID_ANSWER = { sdp: 'v=0\r\no=- 3 4 IN IP4 127.0.0.1\r\n', type: 'answer' };

const testEnv = await initializeTestEnvironment({
  projectId: PROJECT,
  firestore: { rules, host: 'localhost', port: PORT },
});

const dbFor = (uid) => testEnv.authenticatedContext(uid).firestore();
const anonDb = () => testEnv.unauthenticatedContext().firestore();

async function seedStreams() {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'live_streams', STREAM), {
      id: STREAM,
      hostUid: HOST,
      title: 'Public Live',
      status: 'live',
      isPrivate: false,
      allowGifts: true,
      allowComments: true,
      viewerCount: 3,
      peakViewers: 5,
    });
    await setDoc(doc(db, 'live_streams', PRIVATE_STREAM), {
      id: PRIVATE_STREAM,
      hostUid: HOST,
      title: 'Private Live',
      status: 'live',
      isPrivate: true,
      allowGifts: true,
      allowComments: true,
      viewerCount: 1,
      peakViewers: 1,
    });
    await setDoc(doc(db, 'live_streams', SCHEDULED_STREAM), {
      id: SCHEDULED_STREAM,
      hostUid: HOST,
      title: 'Scheduled Live',
      status: 'scheduled',
      isPrivate: false,
      allowGifts: true,
      allowComments: true,
      viewerCount: 0,
      peakViewers: 0,
    });
    await setDoc(doc(db, 'live_streams', NO_COMMENTS_STREAM), {
      id: NO_COMMENTS_STREAM,
      hostUid: HOST,
      title: 'Quiet Live',
      status: 'live',
      isPrivate: false,
      allowGifts: true,
      allowComments: false,
      viewerCount: 1,
      peakViewers: 1,
    });
    await setDoc(doc(db, 'wallets', VIEWER), {
      balance: 500,
      totalSpent: 0,
    });
    await setDoc(doc(db, 'wallets', VIEWER, 'transactions', 'tx_1'), {
      type: 'live_gift_debit',
      amount: 10,
    });
  });
}

async function seedPeer(streamId = STREAM, viewerUid = VIEWER, extra = {}) {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'live_streams', streamId, 'rtc_peers', viewerUid), {
      viewerUid,
      sessionId: 'sess_1',
      status: 'waiting',
      offer: VALID_OFFER,
      createdAt: serverTimestamp(),
      ...extra,
    });
  });
}

function sendChatBatch(db, streamId, uid, text, opts = {}) {
  const batch = writeBatch(db);
  const msgRef = doc(db, 'live_streams', streamId, 'chat', opts.msgId || `m_${Math.random().toString(36).slice(2)}`);
  const rateRef = doc(db, 'live_streams', streamId, 'chat_rate', opts.rateUid || uid);
  const msg = {
    userId: opts.userId ?? uid,
    username: opts.username ?? 'Tester',
    photoUrl: opts.photoUrl ?? null,
    text,
    kind: opts.kind ?? 'message',
    sentAt: opts.sentAt ?? serverTimestamp(),
    ...(opts.extra || {}),
  };
  batch.set(msgRef, msg);
  if (!opts.skipRateDoc) {
    batch.set(rateRef, { lastMessageAt: serverTimestamp() });
  }
  return batch.commit();
}

const tests = [];
const test = (name, fn) => tests.push({ name, fn });

// ---------------------------------------------------------------------------
// A. rtc_peers overlapping match remediation
// ---------------------------------------------------------------------------
test('RTC-1: authorized viewer creates own rtc_peer doc', async () => {
  await seedStreams();
  const viewer = dbFor(VIEWER);
  await assertSucceeds(
    setDoc(doc(viewer, 'live_streams', STREAM, 'rtc_peers', VIEWER), {
      viewerUid: VIEWER,
      sessionId: 'sess_1',
      status: 'waiting',
      createdAt: serverTimestamp(),
    }),
  );
});

test('RTC-2: authorized host reads peer, writes offer, and adds hostCandidate', async () => {
  await seedStreams();
  await seedPeer(STREAM, VIEWER, { offer: null });
  const host = dbFor(HOST);
  const peerRef = doc(host, 'live_streams', STREAM, 'rtc_peers', VIEWER);
  await assertSucceeds(getDoc(peerRef));
  await assertSucceeds(
    updateDoc(peerRef, {
      offer: VALID_OFFER,
      updatedAt: serverTimestamp(),
    }),
  );
  await assertSucceeds(
    addDoc(collection(peerRef, 'hostCandidates'), {
      candidate: 'candidate:1 1 UDP 2122252543 127.0.0.1 54321 typ host',
      sdpMid: '0',
      sdpMLineIndex: 0,
      sessionId: 'sess_1',
    }),
  );
});

test('RTC-3: authorized viewer reads own peer, writes answer, and adds viewerCandidate', async () => {
  await seedStreams();
  await seedPeer(STREAM, VIEWER);
  const viewer = dbFor(VIEWER);
  const peerRef = doc(viewer, 'live_streams', STREAM, 'rtc_peers', VIEWER);
  await assertSucceeds(getDoc(peerRef));
  await assertSucceeds(
    setDoc(
      peerRef,
      {
        answer: VALID_ANSWER,
        sessionId: 'sess_1',
        status: 'connected',
        updatedAt: serverTimestamp(),
      },
      { merge: true },
    ),
  );
  await assertSucceeds(
    addDoc(collection(peerRef, 'viewerCandidates'), {
      candidate: 'candidate:2 1 UDP 2122252543 127.0.0.1 54322 typ host',
      sdpMid: '0',
      sdpMLineIndex: 0,
      sessionId: 'sess_1',
    }),
  );
});

test('RTC-4: unrelated authenticated user CANNOT read, overwrite, or delete another peer', async () => {
  await seedStreams();
  await seedPeer(STREAM, VIEWER);
  const mallory = dbFor(MALLORY);
  const peerRef = doc(mallory, 'live_streams', STREAM, 'rtc_peers', VIEWER);
  await assertFails(getDoc(peerRef));
  await assertFails(updateDoc(peerRef, { offer: VALID_OFFER }));
  await assertFails(deleteDoc(peerRef));
  await assertFails(
    addDoc(collection(peerRef, 'viewerCandidates'), {
      candidate: 'candidate:bad',
      sdpMid: '0',
      sdpMLineIndex: 0,
      sessionId: 'sess_1',
    }),
  );
  await assertFails(
    addDoc(collection(peerRef, 'hostCandidates'), {
      candidate: 'candidate:bad',
      sdpMid: '0',
      sdpMLineIndex: 0,
      sessionId: 'sess_1',
    }),
  );
});

test('RTC-5: unauthenticated user CANNOT access rtc_peers', async () => {
  await seedStreams();
  await seedPeer(STREAM, VIEWER);
  const anon = anonDb();
  const peerRef = doc(anon, 'live_streams', STREAM, 'rtc_peers', VIEWER);
  await assertFails(getDoc(peerRef));
  await assertFails(
    setDoc(peerRef, {
      viewerUid: VIEWER,
      sessionId: 'sess_x',
      status: 'waiting',
      createdAt: serverTimestamp(),
    }),
  );
  await assertFails(deleteDoc(peerRef));
});

test('RTC-6: forged peer identity (viewerUid != auth.uid) is denied', async () => {
  await seedStreams();
  const mallory = dbFor(MALLORY);
  await assertFails(
    setDoc(doc(mallory, 'live_streams', STREAM, 'rtc_peers', VIEWER), {
      viewerUid: VIEWER,
      sessionId: 'sess_forged',
      status: 'waiting',
      createdAt: serverTimestamp(),
    }),
  );
  await assertFails(
    setDoc(doc(mallory, 'live_streams', STREAM, 'rtc_peers', MALLORY), {
      viewerUid: VIEWER,
      sessionId: 'sess_forged',
      status: 'waiting',
      createdAt: serverTimestamp(),
    }),
  );
});

test('RTC-7: viewer CANNOT overwrite host offer or write hostCandidates', async () => {
  await seedStreams();
  await seedPeer(STREAM, VIEWER);
  const viewer = dbFor(VIEWER);
  const peerRef = doc(viewer, 'live_streams', STREAM, 'rtc_peers', VIEWER);
  await assertFails(updateDoc(peerRef, { offer: { sdp: 'evil', type: 'offer' } }));
  await assertFails(
    addDoc(collection(peerRef, 'hostCandidates'), {
      candidate: 'candidate:evil',
      sdpMid: '0',
      sdpMLineIndex: 0,
      sessionId: 'sess_1',
    }),
  );
});

test('RTC-8: cross-stream / private stream peer access denied for non-host viewer', async () => {
  await seedStreams();
  await seedPeer(PRIVATE_STREAM, OTHER_VIEWER);
  const viewer = dbFor(VIEWER);
  await assertFails(getDoc(doc(viewer, 'live_streams', PRIVATE_STREAM, 'rtc_peers', OTHER_VIEWER)));
  await assertFails(
    setDoc(doc(viewer, 'live_streams', PRIVATE_STREAM, 'rtc_peers', VIEWER), {
      viewerUid: VIEWER,
      sessionId: 'sess_priv',
      status: 'waiting',
      createdAt: serverTimestamp(),
    }),
  );
});

// ---------------------------------------------------------------------------
// B. Gift points minting & wallet protection
// ---------------------------------------------------------------------------
test('GIFT-1: client CANNOT directly create gift event with forged points', async () => {
  await seedStreams();
  const viewer = dbFor(VIEWER);
  await assertFails(
    addDoc(collection(viewer, 'live_streams', STREAM, 'gifts'), {
      userId: VIEWER,
      username: 'Viewer',
      name: 'Dragon',
      emoji: '🐉',
      points: 999999999,
      sentAt: serverTimestamp(),
    }),
  );
});

test('GIFT-2: host CANNOT directly create or modify gift events', async () => {
  await seedStreams();
  const host = dbFor(HOST);
  await assertFails(
    addDoc(collection(host, 'live_streams', STREAM, 'gifts'), {
      userId: HOST,
      username: 'Host',
      name: 'Rose',
      emoji: '🌹',
      points: 1000000,
      sentAt: serverTimestamp(),
    }),
  );
});

test('GIFT-3: wallet balance and ledger are owner-readable only, never client-writable', async () => {
  await seedStreams();
  const viewer = dbFor(VIEWER);
  const mallory = dbFor(MALLORY);

  await assertSucceeds(getDoc(doc(viewer, 'wallets', VIEWER)));
  await assertSucceeds(getDoc(doc(viewer, 'wallets', VIEWER, 'transactions', 'tx_1')));
  await assertFails(getDoc(doc(mallory, 'wallets', VIEWER)));
  await assertFails(getDoc(doc(mallory, 'wallets', VIEWER, 'transactions', 'tx_1')));
  await assertFails(updateDoc(doc(viewer, 'wallets', VIEWER), { balance: 999999 }));
  await assertFails(
    setDoc(doc(viewer, 'wallets', VIEWER, 'transactions', 'tx_fake'), {
      type: 'topup',
      amount: 999999,
    }),
  );
});

test('GIFT-4: gift_idempotency is completely closed to clients', async () => {
  await seedStreams();
  const viewer = dbFor(VIEWER);
  await assertFails(getDoc(doc(viewer, 'live_streams', STREAM, 'gift_idempotency', 'k1')));
  await assertFails(
    setDoc(doc(viewer, 'live_streams', STREAM, 'gift_idempotency', 'k1'), {
      senderUid: VIEWER,
    }),
  );
});

// ---------------------------------------------------------------------------
// C. viewerCount and peakViewers manipulation
// ---------------------------------------------------------------------------
test('VIEW-1: unrelated authenticated user CANNOT update viewerCount or peakViewers', async () => {
  await seedStreams();
  const mallory = dbFor(MALLORY);
  await assertFails(updateDoc(doc(mallory, 'live_streams', STREAM), { viewerCount: 99999 }));
  await assertFails(updateDoc(doc(mallory, 'live_streams', STREAM), { peakViewers: 99999 }));
});

test('VIEW-2: host CANNOT inflate viewerCount or peakViewers on live stream', async () => {
  await seedStreams();
  const host = dbFor(HOST);
  await assertFails(updateDoc(doc(host, 'live_streams', STREAM), { viewerCount: 99999 }));
  await assertFails(updateDoc(doc(host, 'live_streams', STREAM), { peakViewers: 99999 }));
});

test('VIEW-3: host CAN still update allowed metadata and transition scheduled -> live at 0', async () => {
  await seedStreams();
  const host = dbFor(HOST);
  await assertSucceeds(
    updateDoc(doc(host, 'live_streams', STREAM), {
      heartbeatAt: new Date().toISOString(),
      allowGifts: false,
    }),
  );
  await assertSucceeds(
    updateDoc(doc(host, 'live_streams', SCHEDULED_STREAM), {
      status: 'live',
      viewerCount: 0,
      peakViewers: 0,
      startedAt: new Date().toISOString(),
    }),
  );
});

test('VIEW-4: host CANNOT create a stream with pre-inflated viewerCount or peakViewers', async () => {
  await seedStreams();
  const host = dbFor(HOST);
  await assertFails(
    setDoc(doc(host, 'live_streams', 'new_fake'), {
      hostUid: HOST,
      title: 'Fake',
      status: 'live',
      viewerCount: 5000,
      peakViewers: 5000,
    }),
  );
});

test('VIEW-5: client CANNOT directly write viewers/{uid} presence docs', async () => {
  await seedStreams();
  const viewer = dbFor(VIEWER);
  await assertFails(
    setDoc(doc(viewer, 'live_streams', STREAM, 'viewers', VIEWER), {
      uid: VIEWER,
      status: 'active',
    }),
  );
});

// ---------------------------------------------------------------------------
// D. Live chat validation & rate limiting
// ---------------------------------------------------------------------------
test('CHAT-1: valid chat message with atomic chat_rate succeeds', async () => {
  await seedStreams();
  const viewer = dbFor(VIEWER);
  await assertSucceeds(sendChatBatch(viewer, STREAM, VIEWER, 'Hello everyone!'));
});

test('CHAT-2: empty, whitespace-only, or oversized (>500 chars) messages are denied', async () => {
  await seedStreams();
  const viewer = dbFor(VIEWER);
  await assertFails(sendChatBatch(viewer, STREAM, VIEWER, ''));
  await assertFails(sendChatBatch(viewer, STREAM, VIEWER, '    '));
  await assertFails(sendChatBatch(viewer, STREAM, VIEWER, 'a'.repeat(501)));
});

test('CHAT-3: spoofed userId, forged kind=gift, and extra fields are denied', async () => {
  await seedStreams();
  const viewer = dbFor(VIEWER);
  await assertFails(sendChatBatch(viewer, STREAM, VIEWER, 'hi', { userId: HOST }));
  await assertFails(
    sendChatBatch(viewer, STREAM, VIEWER, 'sent 🐉 Dragon (100000 points)', { kind: 'gift' }),
  );
  await assertFails(
    sendChatBatch(viewer, STREAM, VIEWER, 'hi', { extra: { evil: true } }),
  );
});

test('CHAT-4: allowComments == false blocks viewer messages (host allowed)', async () => {
  await seedStreams();
  const viewer = dbFor(VIEWER);
  const host = dbFor(HOST);
  await assertFails(sendChatBatch(viewer, NO_COMMENTS_STREAM, VIEWER, 'hi'));
  await assertSucceeds(sendChatBatch(host, NO_COMMENTS_STREAM, HOST, 'Host note'));
});

test('CHAT-5: missing chat_rate or rapid spam (<1s) is denied', async () => {
  await seedStreams();
  const viewer = dbFor(VIEWER);
  await assertFails(sendChatBatch(viewer, STREAM, VIEWER, 'no rate doc', { skipRateDoc: true }));

  // Seed a very recent lastMessageAt (now) to simulate rapid spam within 1 second.
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'live_streams', STREAM, 'chat_rate', VIEWER), {
      lastMessageAt: Timestamp.fromMillis(Date.now() + 10_000),
    });
  });
  await assertFails(sendChatBatch(viewer, STREAM, VIEWER, 'spam!'));
});

test('CHAT-6: unauthenticated user CANNOT read or create chat', async () => {
  await seedStreams();
  const anon = anonDb();
  await assertFails(getDoc(doc(anon, 'live_streams', STREAM, 'chat', 'm1')));
  await assertFails(sendChatBatch(anon, STREAM, 'anon', 'hi'));
});

// ---------------------------------------------------------------------------
let failed = 0;
for (const t of tests) {
  try {
    await t.fn();
    console.log(`  PASS  ${t.name}`);
  } catch (err) {
    failed++;
    console.error(`  FAIL  ${t.name}`);
    console.error(`        ${err && err.message ? err.message : err}`);
  }
}

await testEnv.cleanup();

console.log(`\n${tests.length - failed}/${tests.length} live streaming rules tests passed.`);
process.exit(failed === 0 ? 0 : 1);
