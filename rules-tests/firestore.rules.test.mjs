// Firebase Emulator security-rules tests for the Postgram chat unread-counter
// fix in firestore.rules (conversation update allowlist + validUnreadChange).
//
// Run via:  npm test   (from rules-tests/)  which wraps:
//   firebase emulators:exec --only firestore --project demo-postgram \
//     "node firestore.rules.test.mjs"
//
// The chat repository writes the unread badge counter as a NESTED map keyed by
// participant uid (Dart `set({'unread.<uid>': ...}, merge:true)` produces a
// nested map, as the app's reads `conv['unread'] as Map` confirm). The JS SDK
// equivalent that targets a single nested field while preserving sibling keys is
// a dotted field-path update, which is what these tests use.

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
  writeBatch,
  increment,
  serverTimestamp,
} from 'firebase/firestore';

const __dirname = dirname(fileURLToPath(import.meta.url));
const rules = readFileSync(resolve(__dirname, '..', 'firestore.rules'), 'utf8');

const PROJECT = 'demo-postgram';
const PORT = 8081; // must match firebase.json emulators.firestore.port
const CONV = 'alice_bob';
const ALICE = 'alice';
const BOB = 'bob';
const MALLORY = 'mallory';
const testEnv = await initializeTestEnvironment({
  projectId: PROJECT,
  firestore: { rules, host: 'localhost', port: PORT },
});

const dbFor = (uid) => testEnv.authenticatedContext(uid).firestore();
const anonDb = () => testEnv.unauthenticatedContext().firestore();

// Wipe all data, then seed the alice_bob conversation with a known unread map,
// bypassing rules. Every test calls this first for isolation.
async function seedUnread(unread) {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'conversations', CONV), {
      id: CONV,
      type: 'direct',
      participants: [ALICE, BOB],
      lastMessage: '',
      lastMessageSenderUid: ALICE,
      unread,
    });
  });
}

const msgData = (senderUid) => ({
  senderUid,
  conversationId: CONV,
  type: 'text',
  content: 'hi',
  createdAt: new Date('2026-01-01T00:00:00.000Z').toISOString(),
  readByUids: [senderUid],
});

const tests = [];
const test = (name, fn) => tests.push({ name, fn });

// ---------------------------------------------------------------------------
test('1. sender increments the recipient unread count in the atomic send batch', async () => {
  await seedUnread({ alice: 0, bob: 0 });
  const alice = dbFor(ALICE);
  const batch = writeBatch(alice);
  batch.update(doc(alice, 'conversations', CONV), {
    'unread.bob': increment(1),
    lastMessage: 'hi',
    lastMessageSenderUid: ALICE,
    updatedAt: serverTimestamp(),
  });
  batch.set(doc(alice, 'conversations', CONV, 'messages', 'm_ok'), msgData(ALICE));
  await assertSucceeds(batch.commit());

  const after = await getDoc(doc(alice, 'conversations', CONV));
  assert.equal(after.data().unread.bob, 1, 'recipient counter should be 1');
  assert.equal(after.data().unread.alice, 0, 'sender counter must be untouched');
  const msg = await getDoc(doc(alice, 'conversations', CONV, 'messages', 'm_ok'));
  assert.ok(msg.exists(), 'message should be created alongside the counter');
});

test('2a. sender may NOT set the recipient counter to an arbitrary value', async () => {
  await seedUnread({ alice: 0, bob: 0 });
  const alice = dbFor(ALICE);
  await assertFails(
    writeBatchFor(alice, { 'unread.bob': 999 }),
  );
});

test('2b. a user may NOT bump their OWN unread count (self writes must reset to 0)', async () => {
  await seedUnread({ alice: 0, bob: 0 });
  const alice = dbFor(ALICE);
  await assertFails(
    writeBatchFor(alice, { 'unread.alice': increment(1) }),
  );
});

test('2c. a sender may NOT increment the recipient by more than one', async () => {
  await seedUnread({ alice: 0, bob: 3 });
  const alice = dbFor(ALICE);
  await assertFails(
    writeBatchFor(alice, { 'unread.bob': increment(5) }),
  );
});

test('3. a recipient may reset ONLY their own unread count to 0', async () => {
  await seedUnread({ alice: 2, bob: 4 });
  const bob = dbFor(BOB);
  await assertSucceeds(
    writeBatchFor(bob, { 'unread.bob': 0 }),
  );
  const after = await getDoc(doc(bob, 'conversations', CONV));
  assert.equal(after.data().unread.bob, 0);
  assert.equal(after.data().unread.alice, 2, "other participant's count untouched");
});

test('4. a user may NOT reset another participant unread count', async () => {
  await seedUnread({ alice: 2, bob: 4 });
  const bob = dbFor(BOB);
  await assertFails(
    writeBatchFor(bob, { 'unread.alice': 0 }),
  );
});

test('5a. a non-participant may NOT modify the conversation', async () => {
  await seedUnread({ alice: 0, bob: 0 });
  const mallory = dbFor(MALLORY);
  await assertFails(
    writeBatchFor(mallory, { 'unread.bob': increment(1) }),
  );
  await assertFails(
    writeBatchFor(mallory, { lastMessage: 'pwned' }),
  );
});

test('5b. a participant may NOT change a field outside the allowlist', async () => {
  await seedUnread({ alice: 0, bob: 0 });
  const alice = dbFor(ALICE);
  // 'type' is not an updatable field.
  await assertFails(writeBatchFor(alice, { type: 'group' }));
  // an unknown field is not permitted either.
  await assertFails(writeBatchFor(alice, { evilField: 'x' }));
});

test('5c. an unauthenticated client may NOT modify the conversation', async () => {
  await seedUnread({ alice: 0, bob: 0 });
  const anon = anonDb();
  await assertFails(writeBatchFor(anon, { 'unread.bob': 0 }));
});

test('6. an invalid unread change rejects the ENTIRE atomic batch (no orphan message)', async () => {
  await seedUnread({ alice: 0, bob: 0 });
  const alice = dbFor(ALICE);
  const batch = writeBatch(alice);
  // invalid: recipient counter set to an arbitrary value
  batch.update(doc(alice, 'conversations', CONV), { 'unread.bob': 42 });
  batch.set(doc(alice, 'conversations', CONV, 'messages', 'm_orphan'), msgData(ALICE));
  await assertFails(batch.commit());

  // Atomicity: neither the counter nor the message may have been written.
  const conv = await getDoc(doc(alice, 'conversations', CONV));
  assert.equal(conv.data().unread.bob, 0, 'conversation write must roll back');
  const msg = await getDoc(doc(alice, 'conversations', CONV, 'messages', 'm_orphan'));
  assert.ok(!msg.exists(), 'message write must roll back with the batch');
});

test('control. a valid typing + lastMessage update still succeeds', async () => {
  await seedUnread({ alice: 0, bob: 0 });
  const alice = dbFor(ALICE);
  await assertSucceeds(
    writeBatchFor(alice, {
      'typing.alice': serverTimestamp(),
      lastMessage: 'hi',
      lastMessageSenderUid: ALICE,
      updatedAt: serverTimestamp(),
    }),
  );
});

// Small helper: a single-field-path update wrapped in a batch commit so the
// same assertFails/assertSucceeds style works for both writes and batches.
function writeBatchFor(db, changes) {
  const batch = writeBatch(db);
  batch.update(doc(db, 'conversations', CONV), changes);
  return batch.commit();
}

// ---------------------------------------------------------------------------
// Regression guard for the chat_repository write shape: the production code
// writes the unread counter as a NESTED map inside a merge-set
// (`set(convRef, { 'unread': { <uid>: increment(1) }, ... }, merge:true)`),
// NOT a dotted `'unread.<uid>'` key (which Firestore `set` stores as a literal
// field name and the rules allowlist rejects). This mirrors the exact Dart call.
test('7. production write shape (set merge:true, nested unread map) is accepted', async () => {
  await seedUnread({ alice: 0, bob: 0 });
  const alice = dbFor(ALICE);
  await assertSucceeds(
    setDoc(
      doc(alice, 'conversations', CONV),
      {
        type: 'direct',
        participants: [ALICE, BOB],
        lastMessage: 'hi',
        lastMessageTime: new Date().toISOString(),
        lastMessageSenderUid: ALICE,
        updatedAt: serverTimestamp(),
        unread: { bob: increment(1) },
      },
      { merge: true },
    ),
  );
  const after = await getDoc(doc(alice, 'conversations', CONV));
  assert.equal(after.data().unread.bob, 1, 'recipient incremented');
  assert.equal(after.data().unread.alice, 0, 'sibling counter preserved');
});

test('8. production markMessagesRead (set merge:true, nested self reset) is accepted', async () => {
  await seedUnread({ alice: 2, bob: 4 });
  const bob = dbFor(BOB);
  await assertSucceeds(
    setDoc(
      doc(bob, 'conversations', CONV),
      { unread: { bob: 0 } },
      { merge: true },
    ),
  );
  const after = await getDoc(doc(bob, 'conversations', CONV));
  assert.equal(after.data().unread.bob, 0, 'own counter reset');
  assert.equal(after.data().unread.alice, 2, "other participant's count preserved");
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

console.log(`\n${tests.length - failed}/${tests.length} rules tests passed.`);
process.exit(failed === 0 ? 0 : 1);
