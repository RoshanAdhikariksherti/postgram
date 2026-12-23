// Focused probe: does the PRODUCTION write pattern (Dart
// `batch.set(convRef, {'unread.<uid>': increment(1), ...}, SetOptions(merge:true))`)
// produce a NESTED unread map that the rules accept, or a LITERAL dotted field
// that the rules reject? JS `setDoc(..., {merge:true})` mirrors the Dart `set`
// field-name semantics (dotted keys are NOT expanded into paths by `set`).
//
// Run via (from rules-tests/):
//   firebase emulators:exec --only firestore --project demo-postgram "node set_merge_probe.mjs"

import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, resolve } from 'node:path';
import { initializeTestEnvironment } from '@firebase/rules-unit-testing';
import {
  doc,
  getDoc,
  setDoc,
  updateDoc,
  increment,
  serverTimestamp,
} from 'firebase/firestore';

const __dirname = dirname(fileURLToPath(import.meta.url));
const rules = readFileSync(resolve(__dirname, '..', 'firestore.rules'), 'utf8');

const PROJECT = 'demo-postgram';
const PORT = 8081;
const CONV = 'alice_bob';
const ALICE = 'alice';
const BOB = 'bob';

const testEnv = await initializeTestEnvironment({
  projectId: PROJECT,
  firestore: { rules, host: 'localhost', port: PORT },
});

function classify(label, data) {
  const keys = Object.keys(data || {});
  const hasNestedUnreadMap =
    data && typeof data.unread === 'object' && data.unread !== null &&
    Object.keys(data.unread).length > 0;
  const hasLiteralDottedKey = keys.some((k) => k.includes('.'));
  console.log(`\n[${label}]`);
  console.log('  top-level keys:', JSON.stringify(keys));
  console.log('  nested unread map present? ', hasNestedUnreadMap,
    hasNestedUnreadMap ? JSON.stringify(data.unread) : '');
  console.log('  literal dotted field present?', hasLiteralDottedKey,
    hasLiteralDottedKey ? JSON.stringify(keys.filter((k) => k.includes('.'))) : '');
}

// Seed a base conversation with a nested unread map (rules disabled).
async function seed() {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'conversations', CONV), {
      id: CONV,
      type: 'direct',
      participants: [ALICE, BOB],
      lastMessage: '',
      lastMessageSenderUid: ALICE,
      unread: { alice: 0, bob: 0 },
    });
  });
}

const alice = testEnv.authenticatedContext(ALICE).firestore();

// ---- A) PRODUCTION pattern: set(merge:true) with dotted key ----
await seed();
let setResult = 'n/a';
try {
  await setDoc(
    doc(alice, 'conversations', CONV),
    {
      type: 'direct',
      participants: [ALICE, BOB],
      lastMessage: 'hi',
      lastMessageSenderUid: ALICE,
      updatedAt: serverTimestamp(),
      'unread.bob': increment(1),
    },
    { merge: true },
  );
  setResult = 'SUCCESS';
} catch (e) {
  setResult = 'REJECTED: ' + (e && e.code ? e.code : e.message);
}
const afterSet = await getDoc(doc(alice, 'conversations', CONV));
console.log('\n=== A) set(merge:true) dotted key =>', setResult);
classify('A after set(merge)', afterSet.data());

// ---- B) CONTROL: update() with dotted key (what the rules test uses) ----
await seed();
let updResult = 'n/a';
try {
  await updateDoc(doc(alice, 'conversations', CONV), {
    'unread.bob': increment(1),
    lastMessage: 'hi',
    lastMessageSenderUid: ALICE,
    updatedAt: serverTimestamp(),
  });
  updResult = 'SUCCESS';
} catch (e) {
  updResult = 'REJECTED: ' + (e && e.code ? e.code : e.message);
}
const afterUpd = await getDoc(doc(alice, 'conversations', CONV));
console.log('\n=== B) update() dotted key =>', updResult);
classify('B after update', afterUpd.data());

// ---- C) PROPOSED FIX: set(merge:true) with NESTED unread map ----
await seed();
let nestedResult = 'n/a';
try {
  await setDoc(
    doc(alice, 'conversations', CONV),
    {
      type: 'direct',
      participants: [ALICE, BOB],
      lastMessage: 'hi',
      lastMessageSenderUid: ALICE,
      updatedAt: serverTimestamp(),
      unread: { bob: increment(1) },
    },
    { merge: true },
  );
  nestedResult = 'SUCCESS';
} catch (e) {
  nestedResult = 'REJECTED: ' + (e && e.code ? e.code : e.message);
}
const afterNested = await getDoc(doc(alice, 'conversations', CONV));
console.log('\n=== C) set(merge:true) NESTED unread map =>', nestedResult);
classify('C after set(merge) nested', afterNested.data());
if (nestedResult === 'SUCCESS') {
  console.log('  alice preserved?', afterNested.data().unread.alice,
    ' bob incremented?', afterNested.data().unread.bob);
}

await testEnv.cleanup();
console.log('\nSUMMARY');
console.log('  A set(merge) dotted :', setResult);
console.log('  B update() dotted   :', updResult);
console.log('  C set(merge) nested :', nestedResult);
