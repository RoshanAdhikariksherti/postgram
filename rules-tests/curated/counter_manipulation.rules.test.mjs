// Firebase Emulator security-rules tests for the Phase-4 POST COUNTER hardening
// (onlyPostCountersChanged / postCounterDelta / postActorFlipped in
// firestore.rules). Proves a non-author can react (Â±1) but cannot fake counts or
// toggle someone else's membership.
//
// Run via:
//   firebase emulators:exec --only firestore --project demo-postgram \
//     "node counter_manipulation.rules.test.mjs"
//
// NOTHING is deployed to production (postgram-51dc3) â€” local emulator only.

import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, resolve } from 'node:path';
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, updateDoc } from 'firebase/firestore';

const __dirname = dirname(fileURLToPath(import.meta.url));
const rules = readFileSync(resolve(__dirname, '..', '..', 'audit_reports', 'firestore.rules.curated'), 'utf8');

const PROJECT = 'demo-postgram';
const PORT = 8081;
const POST = 'P1';
const AUTHOR = 'author';
const LIKER = 'liker';
const STRANGER = 'stranger';

const testEnv = await initializeTestEnvironment({
  projectId: PROJECT,
  firestore: { rules, host: 'localhost', port: PORT },
});

const dbFor = (uid) => testEnv.authenticatedContext(uid).firestore();

async function seedPost(overrides = {}) {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'posts', POST), {
      id: POST,
      authorUid: AUTHOR,
      audience: 'public',
      caption: 'orig',
      likesCount: 0,
      likedByUids: [],
      lovesCount: 0,
      lovedByUids: [],
      repostsCount: 0,
      repostedByUids: [],
      commentsCount: 0,
      viewsCount: 0,
      saveCount: 0,
      ...overrides,
    });
  });
}

const tests = [];
const test = (name, fn) => tests.push({ name, fn });

test('1. a non-author may like a post (+1 and toggle their own uid)', async () => {
  await seedPost();
  const liker = dbFor(LIKER);
  await assertSucceeds(
    updateDoc(doc(liker, 'posts', POST), {
      likesCount: 1,
      likedByUids: [LIKER],
    }),
  );
  const after = await getDoc(doc(liker, 'posts', POST));
  assert.equal(after.data().likesCount, 1);
});

test('2. a non-author may NOT jump likesCount to a huge value', async () => {
  await seedPost();
  const liker = dbFor(LIKER);
  await assertFails(updateDoc(doc(liker, 'posts', POST), { likesCount: 999999 }));
});

test('3. a non-author may NOT add another uid to likedByUids', async () => {
  await seedPost();
  const liker = dbFor(LIKER);
  await assertFails(
    updateDoc(doc(liker, 'posts', POST), {
      likesCount: 1,
      likedByUids: [STRANGER],
    }),
  );
});

test('4. a non-author may NOT change post content (caption)', async () => {
  await seedPost();
  const liker = dbFor(LIKER);
  await assertFails(updateDoc(doc(liker, 'posts', POST), { caption: 'pwned' }));
});

test('5. a non-author may increment viewsCount by 1', async () => {
  await seedPost();
  const liker = dbFor(LIKER);
  await assertSucceeds(updateDoc(doc(liker, 'posts', POST), { viewsCount: 1 }));
});

test('6. a non-author may NOT jump viewsCount by 100', async () => {
  await seedPost();
  const liker = dbFor(LIKER);
  await assertFails(updateDoc(doc(liker, 'posts', POST), { viewsCount: 100 }));
});

test('7. the author may still edit their own post content', async () => {
  await seedPost();
  const author = dbFor(AUTHOR);
  await assertSucceeds(updateDoc(doc(author, 'posts', POST), { caption: 'edited' }));
});

test('8. a user may unlike (âˆ’1 and remove their own uid)', async () => {
  await seedPost({ likesCount: 1, likedByUids: [LIKER] });
  const liker = dbFor(LIKER);
  await assertSucceeds(
    updateDoc(doc(liker, 'posts', POST), { likesCount: 0, likedByUids: [] }),
  );
});

test('9. a non-author may NOT bump likesCount without touching their own membership', async () => {
  await seedPost({ likesCount: 3, likedByUids: [STRANGER] });
  const liker = dbFor(LIKER);
  // +1 to the count but the liker never added themselves -> rejected.
  await assertFails(updateDoc(doc(liker, 'posts', POST), { likesCount: 4 }));
});

test('10. love + repost follow the same actor-only rule', async () => {
  await seedPost();
  const liker = dbFor(LIKER);
  await assertSucceeds(
    updateDoc(doc(liker, 'posts', POST), {
      lovesCount: 1,
      lovedByUids: [LIKER],
      repostsCount: 1,
      repostedByUids: [LIKER],
    }),
  );
  await assertFails(
    updateDoc(doc(liker, 'posts', POST), { lovedByUids: [STRANGER] }),
  );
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
console.log(`\n${tests.length - failed}/${tests.length} counter-hardening rules tests passed.`);
process.exit(failed === 0 ? 0 : 1);

