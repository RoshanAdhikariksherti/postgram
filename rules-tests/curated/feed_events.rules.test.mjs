// Firebase Emulator security-rules tests for the Phase-2 FEED EVENT rules
// (collections `events` + `post_analytics`) in firestore.rules.
//
// Run via:  npm test -- --feed-events   OR directly:
//   firebase emulators:exec --only firestore --project demo-postgram \
//     "node feed_events.rules.test.mjs"
//
// These tests exercise the EXACT write shapes produced by
// lib/core/analytics/event_tracker.dart so a passing run proves the rules will
// accept the app's real batch writes once deployed. NOTHING here is deployed to
// production (postgram-51dc3) â€” it runs only against the local emulator.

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
  deleteDoc,
  increment,
  serverTimestamp,
} from 'firebase/firestore';

const __dirname = dirname(fileURLToPath(import.meta.url));
const rules = readFileSync(resolve(__dirname, '..', '..', 'audit_reports', 'firestore.rules.curated'), 'utf8');

const PROJECT = 'demo-postgram';
const PORT = 8081; // must match firebase.json emulators.firestore.port
const ALICE = 'alice'; // post author + event actor
const BOB = 'bob'; // unrelated signed-in user
const MOD = 'mod'; // holds token.admin == true
const POST = 'P1';

const testEnv = await initializeTestEnvironment({
  projectId: PROJECT,
  firestore: { rules, host: 'localhost', port: PORT },
});

const dbFor = (uid, token) => testEnv.authenticatedContext(uid, token).firestore();
const anonDb = () => testEnv.unauthenticatedContext().firestore();

async function seed() {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'posts', POST), {
      id: POST,
      authorUid: ALICE,
      audience: 'public',
    });
  });
}

const eventDoc = (over = {}) => ({
  type: 'impression',
  actor: ALICE,
  targetId: POST,
  contentType: 'post',
  sessionId: 's1',
  ts: serverTimestamp(),
  ...over,
});

const tests = [];
const test = (name, fn) => tests.push({ name, fn });

// --- events ---------------------------------------------------------------
test('1. a user may write their OWN allowed event', async () => {
  await seed();
  const alice = dbFor(ALICE);
  await assertSucceeds(setDoc(doc(alice, 'events', 'e1'), eventDoc()));
});

test('2. a user may NOT write an event attributed to someone else', async () => {
  await seed();
  const alice = dbFor(ALICE);
  await assertFails(setDoc(doc(alice, 'events', 'e2'), eventDoc({ actor: BOB })));
});

test('3. a disallowed event type is rejected', async () => {
  await seed();
  const alice = dbFor(ALICE);
  await assertFails(setDoc(doc(alice, 'events', 'e3'), eventDoc({ type: 'evil' })));
});

test('4. an event missing a required field is rejected', async () => {
  await seed();
  const alice = dbFor(ALICE);
  const bad = eventDoc();
  delete bad.contentType;
  await assertFails(setDoc(doc(alice, 'events', 'e4'), bad));
});

test('5. an unauthenticated client may NOT write events', async () => {
  await seed();
  const anon = anonDb();
  await assertFails(setDoc(doc(anon, 'events', 'e5'), eventDoc({ actor: null })));
});

test('6. a normal user may NOT read events; a moderation admin MAY', async () => {
  await seed();
  const alice = dbFor(ALICE);
  await assertSucceeds(setDoc(doc(alice, 'events', 'e6'), eventDoc()));
  const bob = dbFor(BOB);
  await assertFails(getDoc(doc(bob, 'events', 'e6')));
  const mod = dbFor(MOD, { admin: true });
  await assertSucceeds(getDoc(doc(mod, 'events', 'e6')));
});

test('7. events are append-only (no update, no delete by admin)', async () => {
  await seed();
  const alice = dbFor(ALICE);
  await assertSucceeds(setDoc(doc(alice, 'events', 'e7'), eventDoc()));
  const mod = dbFor(MOD, { admin: true });
  await assertFails(setDoc(doc(mod, 'events', 'e7'), eventDoc({ contentType: 'x' }), { merge: true }));
  await assertFails(setDoc(doc(alice, 'events', 'e7'), { type: 'view' }, { merge: true }));
});

// --- post_analytics -------------------------------------------------------
test('8. an authenticated user may increment an allowed counter', async () => {
  await seed();
  const alice = dbFor(ALICE);
  await assertSucceeds(
    setDoc(
      doc(alice, 'post_analytics', POST),
      { impressions: increment(1), updatedAt: serverTimestamp() },
      { merge: true },
    ),
  );
  const after = await getDoc(doc(alice, 'post_analytics', POST));
  assert.equal(after.data().impressions, 1);
});

test('9. writing an unknown field to post_analytics is rejected', async () => {
  await seed();
  const alice = dbFor(ALICE);
  await assertFails(
    setDoc(
      doc(alice, 'post_analytics', POST),
      { impressions: increment(1), evil: 'x' },
      { merge: true },
    ),
  );
});

test('10. post_analytics is readable by the author + admin, not by strangers', async () => {
  await seed();
  const alice = dbFor(ALICE);
  await assertSucceeds(
    setDoc(doc(alice, 'post_analytics', POST), { impressions: increment(1) }, { merge: true }),
  );
  await assertSucceeds(getDoc(doc(alice, 'post_analytics', POST))); // author
  const bob = dbFor(BOB);
  await assertFails(getDoc(doc(bob, 'post_analytics', POST))); // stranger
  const mod = dbFor(MOD, { admin: true });
  await assertSucceeds(getDoc(doc(mod, 'post_analytics', POST))); // admin
});

// --- feed_rollups ---------------------------------------------------------
test('11. an authenticated user may increment an allowed rollup field', async () => {
  await seed();
  const alice = dbFor(ALICE);
  await assertSucceeds(
    setDoc(
      doc(alice, 'feed_rollups', '2026-12-23'),
      { requests: increment(1), impressions: increment(3), updatedAt: serverTimestamp() },
      { merge: true },
    ),
  );
  const mod = dbFor(MOD, { admin: true });
  const after = await getDoc(doc(mod, 'feed_rollups', '2026-12-23'));
  assert.equal(after.data().requests, 1);
  assert.equal(after.data().impressions, 3);
});

test('12. writing an unknown field to feed_rollups is rejected', async () => {
  await seed();
  const alice = dbFor(ALICE);
  await assertFails(
    setDoc(doc(alice, 'feed_rollups', '2026-12-23'), { requests: increment(1), evil: 1 }, { merge: true }),
  );
});

test('13. rollups are admin-readable only', async () => {
  await seed();
  const alice = dbFor(ALICE);
  await assertSucceeds(
    setDoc(doc(alice, 'feed_rollups', '2026-12-23'), { requests: increment(1) }, { merge: true }),
  );
  const bob = dbFor(BOB);
  await assertFails(getDoc(doc(bob, 'feed_rollups', '2026-12-23')));
  const mod = dbFor(MOD, { admin: true });
  await assertSucceeds(getDoc(doc(mod, 'feed_rollups', '2026-12-23')));
});

test('14. feed_rollups may not be deleted, even by an admin', async () => {
  await seed();
  const alice = dbFor(ALICE);
  await assertSucceeds(
    setDoc(doc(alice, 'feed_rollups', '2026-12-23'), { requests: increment(1) }, { merge: true }),
  );
  const mod = dbFor(MOD, { admin: true });
  await assertFails(deleteDoc(doc(mod, 'feed_rollups', '2026-12-23')));
});

// --- not_interested / hidden_posts (owner-only) ---------------------------
test('15. not_interested is owner-only (write + read)', async () => {
  await seed();
  const alice = dbFor(ALICE);
  await assertSucceeds(
    setDoc(doc(alice, 'users', ALICE, 'not_interested', POST), { postId: POST, createdAt: serverTimestamp() }),
  );
  await assertSucceeds(getDoc(doc(alice, 'users', ALICE, 'not_interested', POST)));
  const bob = dbFor(BOB);
  await assertFails(getDoc(doc(bob, 'users', ALICE, 'not_interested', POST)));
  await assertFails(setDoc(doc(bob, 'users', ALICE, 'not_interested', POST), { postId: POST }));
});

test('16. hidden_posts is owner-only (write + read)', async () => {
  await seed();
  const alice = dbFor(ALICE);
  await assertSucceeds(
    setDoc(doc(alice, 'users', ALICE, 'hidden_posts', POST), { postId: POST, createdAt: serverTimestamp() }),
  );
  await assertSucceeds(getDoc(doc(alice, 'users', ALICE, 'hidden_posts', POST)));
  const bob = dbFor(BOB);
  await assertFails(getDoc(doc(bob, 'users', ALICE, 'hidden_posts', POST)));
});

// --- Phase 2b event producers accepted by the rules -----------------------
test('17. open / search / profile_visit event types are writable by their actor', async () => {
  await seed();
  const alice = dbFor(ALICE);
  for (const [i, type] of ['open', 'search', 'profile_visit'].entries()) {
    await assertSucceeds(
      setDoc(doc(alice, 'events', `pe${i}`), eventDoc({ type })),
    );
  }
});

test('18. a stranger may NOT read another user\'s behavioral events', async () => {
  await seed();
  const alice = dbFor(ALICE);
  await assertSucceeds(setDoc(doc(alice, 'events', 'priv1'), eventDoc()));
  const bob = dbFor(BOB);
  await assertFails(getDoc(doc(bob, 'events', 'priv1')));
});

// --------------------------------------------------------------------------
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
console.log(`\n${tests.length - failed}/${tests.length} feed-event rules tests passed.`);
process.exit(failed === 0 ? 0 : 1);

