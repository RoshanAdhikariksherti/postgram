// Firebase Emulator security-rules tests for the Phase-C/D REELS rules in
// firestore.rules: `users/{uid}/reel_engagements`, the reels `watchSeconds` /
// `replays` counter whitelist, the reel event types in `events`, and the
// `reel_analytics` aggregates.
//
// Run via:
//   firebase emulators:exec --only firestore --project demo-postgram \
//     "node reel_events.rules.test.mjs"
//
// These exercise the EXACT write shapes produced by
// lib/features/reels/repositories/reel_repository.dart and
// lib/core/analytics/event_tracker.dart, so a passing run proves the app's real
// writes will be accepted once deployed. NOTHING here is deployed to production
// (postgram-51dc3) — it runs only against the local emulator.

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
  increment,
  serverTimestamp,
  Timestamp,
} from 'firebase/firestore';

const __dirname = dirname(fileURLToPath(import.meta.url));
const rules = readFileSync(resolve(__dirname, '..', 'firestore.rules'), 'utf8');

const PROJECT = 'demo-postgram';
// Port must match the firestore emulator port in the config used to launch
// `emulators:exec`. Override with REEL_RULES_PORT when the default is busy.
const PORT = Number(process.env.REEL_RULES_PORT || 8081);
const VIEWER = 'viewer'; // signed-in user watching a reel
const CREATOR = 'creator'; // owns the reel
const STRANGER = 'stranger'; // unrelated signed-in user
const MOD = 'mod'; // token.admin == true
const REEL = 'R1';

const testEnv = await initializeTestEnvironment({
  projectId: PROJECT,
  firestore: { rules, host: 'localhost', port: PORT },
});

const dbFor = (uid, token) => testEnv.authenticatedContext(uid, token).firestore();

async function seed() {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'reels', REEL), {
      id: REEL,
      creatorId: CREATOR,
      isPublic: true,
      views: 0,
      likes: 0,
      watchSeconds: 0,
      replays: 0,
    });
  });
}

const eventDoc = (over = {}) => ({
  type: 'impression',
  actor: VIEWER,
  targetId: REEL,
  contentType: 'reel',
  sessionId: 's1',
  ts: serverTimestamp(),
  ...over,
});

const tests = [];
const test = (name, fn) => tests.push({ name, fn });

// --- reels counter whitelist (watch-time fix) -----------------------------
test('1. a viewer may increment reel watchSeconds', async () => {
  await seed();
  const viewer = dbFor(VIEWER);
  await assertSucceeds(
    updateDoc(doc(viewer, 'reels', REEL), { watchSeconds: increment(7) }),
  );
  const after = await getDoc(doc(viewer, 'reels', REEL));
  assert.equal(after.data().watchSeconds, 7);
});

test('2. a viewer may increment reel replays', async () => {
  await seed();
  const viewer = dbFor(VIEWER);
  await assertSucceeds(
    updateDoc(doc(viewer, 'reels', REEL), { replays: increment(1) }),
  );
});

test('3. a viewer may NOT change a non-counter field on a reel', async () => {
  await seed();
  const viewer = dbFor(VIEWER);
  await assertFails(updateDoc(doc(viewer, 'reels', REEL), { caption: 'hacked' }));
});

// --- reel_engagements (owner-only behavioural signals) --------------------
test('4. a user may write + read their OWN reel_engagements doc', async () => {
  await seed();
  const viewer = dbFor(VIEWER);
  await assertSucceeds(
    setDoc(
      doc(viewer, 'users', VIEWER, 'reel_engagements', REEL),
      {
        reelId: REEL,
        creatorId: CREATOR,
        watchSeconds: increment(7),
        replays: increment(1),
        skipped: false,
        notInterested: false,
        updatedAt: Timestamp.now(),
      },
      { merge: true },
    ),
  );
  await assertSucceeds(getDoc(doc(viewer, 'users', VIEWER, 'reel_engagements', REEL)));
});

test('5. not-interested is persisted owner-only', async () => {
  await seed();
  const viewer = dbFor(VIEWER);
  await assertSucceeds(
    setDoc(
      doc(viewer, 'users', VIEWER, 'reel_engagements', REEL),
      { reelId: REEL, creatorId: CREATOR, hashtags: ['cooking'], notInterested: true, updatedAt: Timestamp.now() },
      { merge: true },
    ),
  );
  const stranger = dbFor(STRANGER);
  await assertFails(getDoc(doc(stranger, 'users', VIEWER, 'reel_engagements', REEL)));
  await assertFails(
    setDoc(doc(stranger, 'users', VIEWER, 'reel_engagements', REEL), { notInterested: true }),
  );
});

// --- reel event types in the events log -----------------------------------
test('6. completion / replay / skip / watch_duration events are writable', async () => {
  await seed();
  const viewer = dbFor(VIEWER);
  for (const [i, type] of ['completion', 'replay', 'skip', 'watch_duration'].entries()) {
    await assertSucceeds(setDoc(doc(viewer, 'events', `re${i}`), eventDoc({ type })));
  }
});

test('7. an event attributed to another actor is rejected', async () => {
  await seed();
  const viewer = dbFor(VIEWER);
  await assertFails(setDoc(doc(viewer, 'events', 're_bad'), eventDoc({ actor: STRANGER })));
});

// --- reel_analytics aggregates --------------------------------------------
test('8. an authenticated user may increment an allowed reel_analytics counter', async () => {
  await seed();
  const viewer = dbFor(VIEWER);
  await assertSucceeds(
    setDoc(
      doc(viewer, 'reel_analytics', REEL),
      { impressions: increment(1), watchSeconds: increment(7), updatedAt: serverTimestamp() },
      { merge: true },
    ),
  );
  // Any authed user may contribute an increment, but reads are creator/admin
  // only — so read back as the reel creator.
  const creator = dbFor(CREATOR);
  const after = await getDoc(doc(creator, 'reel_analytics', REEL));
  assert.equal(after.data().impressions, 1);
  assert.equal(after.data().watchSeconds, 7);
});

test('9. writing an unknown field to reel_analytics is rejected', async () => {
  await seed();
  const viewer = dbFor(VIEWER);
  await assertFails(
    setDoc(doc(viewer, 'reel_analytics', REEL), { impressions: increment(1), evil: 'x' }, { merge: true }),
  );
});

test('10. reel_analytics is readable by the reel creator + admin, not strangers', async () => {
  await seed();
  const viewer = dbFor(VIEWER);
  await assertSucceeds(
    setDoc(doc(viewer, 'reel_analytics', REEL), { impressions: increment(1) }, { merge: true }),
  );
  const creator = dbFor(CREATOR);
  await assertSucceeds(getDoc(doc(creator, 'reel_analytics', REEL))); // creator
  const stranger = dbFor(STRANGER);
  await assertFails(getDoc(doc(stranger, 'reel_analytics', REEL))); // stranger
  const mod = dbFor(MOD, { admin: true });
  await assertSucceeds(getDoc(doc(mod, 'reel_analytics', REEL))); // admin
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
console.log(`\n${tests.length - failed}/${tests.length} reel-event rules tests passed.`);
process.exit(failed === 0 ? 0 : 1);
