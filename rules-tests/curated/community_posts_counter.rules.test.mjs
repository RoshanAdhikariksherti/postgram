// Firebase Emulator security-rules tests for the Phase-4-style hardening of the
// COMMUNITY post like counter (communities/{communityId}/posts/{postId}).
//
// Run via:
//   firebase emulators:exec --only firestore --project demo-postgram \
//     "node community_posts_counter.rules.test.mjs"
//
// Proves the hardened `validCommunityLikeChange()` guard mirrors the main-feed
// rule: a member may only toggle their OWN uid in `likedBy`, `likeCount` may move
// by at most Â±1, and the count must change together with the array. The exact
// write shape matches lib/features/communities/repositories/community_repository
// .dart `toggleCommunityPostLike` (updates `likedBy` + `likeCount` together).
// NOTHING here is deployed â€” local emulator only (project demo-postgram).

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
const PORT = process.env.FIRESTORE_PORT ? Number(process.env.FIRESTORE_PORT) : 8081;

const COMMUNITY = 'C1';
const POST = 'CP1';
const ALICE = 'alice'; // community member, will like
const BOB = 'bob'; // another member (already liked)
const CAROL = 'carol'; // third member (used to test impersonation)
const DAVE = 'dave'; // NON-member
const OWNER = 'owner'; // community owner

const testEnv = await initializeTestEnvironment({
  projectId: PROJECT,
  firestore: { rules, host: 'localhost', port: PORT },
});

const dbFor = (uid, token) => testEnv.authenticatedContext(uid, token).firestore();
const postRef = (db) => doc(db, 'communities', COMMUNITY, 'posts', POST);

async function seed(opts = {}) {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'communities', COMMUNITY), {
      id: COMMUNITY,
      ownerUid: OWNER,
      memberUids: [ALICE, BOB, CAROL, OWNER],
      isPrivate: false,
      // rolePermUids intentionally absent -> roleHolders() returns []
    });
    await setDoc(doc(db, 'communities', COMMUNITY, 'posts', POST), {
      id: POST,
      communityId: COMMUNITY,
      authorUid: BOB, // BOB authored; ALICE is a non-author member
      caption: 'hello',
      likedBy: opts.likedBy ?? [],
      likeCount: opts.likeCount ?? (opts.likedBy ?? []).length,
    });
  });
}

const tests = [];
const test = (name, fn) => tests.push([name, fn]);

// 1. A member toggling their OWN like on (count +1 with array) succeeds.
test('1. member likes own (likedBy + self, likeCount +1) is allowed', async () => {
  await seed({ likedBy: [BOB], likeCount: 1 });
  await assertSucceeds(
    updateDoc(postRef(dbFor(ALICE)), {
      likedBy: [BOB, ALICE],
      likeCount: 2,
    }),
  );
});

// 2. A member toggling their OWN like off (count -1 with array) succeeds.
test('2. member unlikes self (likedBy - self, likeCount -1) is allowed', async () => {
  await seed({ likedBy: [BOB, ALICE], likeCount: 2 });
  await assertSucceeds(
    updateDoc(postRef(dbFor(ALICE)), {
      likedBy: [BOB],
      likeCount: 1,
    }),
  );
});

// 3. Inflating likeCount by a big jump is rejected (delta bound).
test('3. member cannot jump likeCount +100 (even while adding self)', async () => {
  await seed({ likedBy: [BOB], likeCount: 1 });
  await assertFails(
    updateDoc(postRef(dbFor(ALICE)), {
      likedBy: [BOB, ALICE],
      likeCount: 101,
    }),
  );
});

// 4. Adding ANOTHER member's uid (not your own) is rejected (actor-only flip).
test('4. member cannot like on behalf of someone else', async () => {
  await seed({ likedBy: [BOB], likeCount: 1 });
  await assertFails(
    updateDoc(postRef(dbFor(ALICE)), {
      likedBy: [BOB, CAROL],
      likeCount: 2,
    }),
  );
});

// 5. Changing likeCount WITHOUT touching likedBy is rejected (count<->array).
test('5. likeCount cannot move independently of likedBy', async () => {
  await seed({ likedBy: [ALICE], likeCount: 1 });
  await assertFails(
    updateDoc(postRef(dbFor(ALICE)), {
      likedBy: [ALICE], // unchanged
      likeCount: 2,
    }),
  );
});

// 6. A NON-member cannot like the community post at all.
test('6. non-member cannot write the community post counters', async () => {
  await seed({ likedBy: [BOB], likeCount: 1 });
  await assertFails(
    updateDoc(postRef(dbFor(DAVE)), {
      likedBy: [BOB, DAVE],
      likeCount: 2,
    }),
  );
});

// 7. The post AUTHOR may still edit content freely (author branch untouched).
test('7. author can still update their own post (not just counters)', async () => {
  await seed({ likedBy: [BOB], likeCount: 1 });
  await assertSucceeds(
    updateDoc(postRef(dbFor(BOB)), {
      caption: 'edited by author',
      likeCount: 500, // author branch is not counter-restricted
    }),
  );
});

// 8. The community OWNER (mod path) may update regardless of the like guard.
test('8. community owner/moderator can update the post', async () => {
  await seed({ likedBy: [BOB], likeCount: 1 });
  await assertSucceeds(
    updateDoc(postRef(dbFor(OWNER)), {
      isPinned: true,
    }),
  );
});

// --------------------------------------------------------------------------
let failed = 0;
for (const [name, fn] of tests) {
  try {
    await fn();
    console.log(`PASS  ${name}`);
  } catch (e) {
    failed++;
    console.log(`FAIL  ${name}\n      ${e.message}`);
  }
}
console.log(
  `\n${tests.length - failed}/${tests.length} community-post counter rules tests passed.`,
);
await testEnv.cleanup();
process.exit(failed ? 1 : 0);

