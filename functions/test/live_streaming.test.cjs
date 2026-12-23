const assert = require('node:assert/strict');
const {
  TRUSTED_GIFT_CATALOG,
  processSendLiveGift,
  processJoinLiveStream,
  processLeaveLiveStream,
} = require('../liveStreaming');

function deepClone(obj) {
  if (obj === null || typeof obj !== 'object') return obj;
  if (Array.isArray(obj)) return obj.map(deepClone);
  if (obj._type === 'timestamp') return { ...obj };
  const out = {};
  for (const [k, v] of Object.entries(obj)) out[k] = deepClone(v);
  return out;
}

const FakeFieldValue = {
  increment: (n) => ({ _op: 'inc', n }),
  serverTimestamp: () => ({ _op: 'ts', value: 'SERVER_TS' }),
};

const FakeTimestamp = {
  now: () => ({ _type: 'timestamp', ms: Date.now() }),
};

function applyOps(base, data, merge) {
  const target = merge && base ? deepClone(base) : {};
  for (const [k, v] of Object.entries(data)) {
    if (v && typeof v === 'object' && v._op === 'inc') {
      target[k] = (typeof target[k] === 'number' ? target[k] : 0) + v.n;
    } else if (v && typeof v === 'object' && v._op === 'ts') {
      target[k] = v.value;
    } else {
      target[k] = deepClone(v);
    }
  }
  return target;
}

function createFakeFirestore(seed = {}) {
  const store = new Map();
  for (const [path, data] of Object.entries(seed)) {
    store.set(path, deepClone(data));
  }
  let autoId = 0;

  function makeRef(path) {
    return {
      path,
      id: path.split('/').pop(),
      collection: (sub) => makeCol(`${path}/${sub}`),
    };
  }

  function makeCol(path) {
    return {
      path,
      doc: (id) => makeRef(`${path}/${id || `auto_${++autoId}`}`),
    };
  }

  return {
    _store: store,
    collection: (name) => makeCol(name),
    async runTransaction(fn) {
      const staged = new Map();
      const tx = {
        async get(ref) {
          const val = staged.has(ref.path) ? staged.get(ref.path) : store.get(ref.path);
          return {
            exists: val !== undefined && val !== null,
            id: ref.id,
            data: () => (val ? deepClone(val) : undefined),
          };
        },
        set(ref, data, opts) {
          const base = staged.has(ref.path) ? staged.get(ref.path) : store.get(ref.path);
          staged.set(ref.path, applyOps(base, data, Boolean(opts && opts.merge)));
        },
        update(ref, data) {
          const base = staged.has(ref.path) ? staged.get(ref.path) : store.get(ref.path);
          if (!base) throw new Error(`Document does not exist: ${ref.path}`);
          staged.set(ref.path, applyOps(base, data, true));
        },
        delete(ref) {
          staged.set(ref.path, null);
        },
      };
      const result = await fn(tx);
      for (const [k, v] of staged.entries()) {
        if (v === null) store.delete(k);
        else store.set(k, v);
      }
      return result;
    },
  };
}

function baseSeed(extra = {}) {
  return {
    'live_streams/s1': {
      hostUid: 'host',
      status: 'live',
      isPrivate: false,
      allowGifts: true,
      viewerCount: 0,
      peakViewers: 0,
    },
    'users/alice': { username: 'alice', photoUrl: 'https://example.com/a.png' },
    'wallets/alice': { balance: 200, totalSpent: 0 },
    ...extra,
  };
}

const tests = [];
const test = (name, fn) => tests.push({ name, fn });

test('1. sendLiveGift ignores forged client points and uses authoritative catalog', async () => {
  const db = createFakeFirestore(baseSeed());
  const res = await processSendLiveGift(db, FakeFieldValue, 'alice', {
    streamId: 's1',
    giftId: 'confetti', // authoritative = 100
    points: 0, // forged!
    price: -999, // forged!
    balance: 999999, // forged!
    userId: 'mallory', // forged!
    idempotencyKey: 'idem_key_0001',
  });

  assert.equal(res.ok, true);
  assert.equal(res.duplicate, false);
  assert.equal(res.points, TRUSTED_GIFT_CATALOG.confetti.points);
  assert.equal(res.balanceAfter, 100);
  assert.equal(db._store.get('wallets/alice').balance, 100);
  assert.equal(db._store.get('wallets/alice').totalSpent, 100);
  assert.equal(db._store.get('wallets/host').earningsBalance, 100);
  assert.equal(db._store.get('users/host/creator_stats/lifetime').lifetimeGiftEvents, 1);
  assert.equal(db._store.get('users/host/creator_stats/lifetime').lifetimeGiftPoints, 100);
  assert.equal(db._store.get(`live_streams/s1/gifts/${res.giftDocId}`).points, 100);
  assert.equal(db._store.get(`live_streams/s1/gifts/${res.giftDocId}`).userId, 'alice');
});

test('2. duplicate idempotencyKey does NOT double-debit wallet', async () => {
  const db = createFakeFirestore(baseSeed());
  const first = await processSendLiveGift(db, FakeFieldValue, 'alice', {
    streamId: 's1',
    giftId: 'confetti',
    idempotencyKey: 'idem_dup_0001',
  });
  const second = await processSendLiveGift(db, FakeFieldValue, 'alice', {
    streamId: 's1',
    giftId: 'confetti',
    idempotencyKey: 'idem_dup_0001',
  });

  assert.equal(first.duplicate, false);
  assert.equal(second.duplicate, true);
  assert.equal(second.giftDocId, first.giftDocId);
  assert.equal(db._store.get('wallets/alice').balance, 100);
  assert.equal(db._store.get('users/host/creator_stats/lifetime').lifetimeGiftEvents, 1);
});

test('3. replayed idempotencyKey from another user is rejected', async () => {
  const db = createFakeFirestore(
    baseSeed({ 'wallets/bob': { balance: 500 }, 'users/bob': { username: 'bob' } }),
  );
  await processSendLiveGift(db, FakeFieldValue, 'alice', {
    streamId: 's1',
    giftId: 'rose',
    idempotencyKey: 'idem_replay_01',
  });
  await assert.rejects(
    () =>
      processSendLiveGift(db, FakeFieldValue, 'bob', {
        streamId: 's1',
        giftId: 'rose',
        idempotencyKey: 'idem_replay_01',
      }),
    /another user/i,
  );
});

test('4. insufficient wallet balance is rejected with no state change', async () => {
  const db = createFakeFirestore(baseSeed({ 'wallets/alice': { balance: 5 } }));
  await assert.rejects(
    () =>
      processSendLiveGift(db, FakeFieldValue, 'alice', {
        streamId: 's1',
        giftId: 'confetti',
        idempotencyKey: 'idem_poor_0001',
      }),
    /Insufficient wallet balance/i,
  );
  assert.equal(db._store.get('wallets/alice').balance, 5);
  assert.equal(db._store.get('wallets/host'), undefined);
});

test('5. unknown giftId and ineligible streams are rejected', async () => {
  const db = createFakeFirestore(
    baseSeed({
      'live_streams/ended': { hostUid: 'host', status: 'ended', allowGifts: true },
      'live_streams/nogift': { hostUid: 'host', status: 'live', allowGifts: false },
    }),
  );
  await assert.rejects(
    () =>
      processSendLiveGift(db, FakeFieldValue, 'alice', {
        streamId: 's1',
        giftId: 'free_million',
        idempotencyKey: 'idem_bad_gift_1',
      }),
    /Unknown gift id/i,
  );
  await assert.rejects(
    () =>
      processSendLiveGift(db, FakeFieldValue, 'alice', {
        streamId: 'ended',
        giftId: 'rose',
        idempotencyKey: 'idem_ended_001',
      }),
    /while the stream is live/i,
  );
  await assert.rejects(
    () =>
      processSendLiveGift(db, FakeFieldValue, 'alice', {
        streamId: 'nogift',
        giftId: 'rose',
        idempotencyKey: 'idem_nogift_01',
      }),
    /disabled/i,
  );
  await assert.rejects(
    () =>
      processSendLiveGift(db, FakeFieldValue, 'host', {
        streamId: 's1',
        giftId: 'rose',
        idempotencyKey: 'idem_self_0001',
      }),
    /own stream/i,
  );
});

test('6. joinLiveStream and leaveLiveStream are idempotent, non-negative, and monotonic peak', async () => {
  const db = createFakeFirestore(baseSeed());
  let r = await processJoinLiveStream(db, FakeFieldValue, FakeTimestamp, 'alice', { streamId: 's1' });
  assert.equal(r.viewerCount, 1);
  assert.equal(r.peakViewers, 1);

  // Duplicate join must NOT double increment.
  r = await processJoinLiveStream(db, FakeFieldValue, FakeTimestamp, 'alice', { streamId: 's1' });
  assert.equal(r.alreadyActive, true);
  assert.equal(r.viewerCount, 1);
  assert.equal(r.peakViewers, 1);

  r = await processJoinLiveStream(db, FakeFieldValue, FakeTimestamp, 'bob', { streamId: 's1' });
  assert.equal(r.viewerCount, 2);
  assert.equal(r.peakViewers, 2);

  // Leave decrements viewerCount, NEVER lowers peakViewers.
  r = await processLeaveLiveStream(db, FakeFieldValue, 'alice', { streamId: 's1' });
  assert.equal(r.left, true);
  assert.equal(r.viewerCount, 1);
  assert.equal(r.peakViewers, 2);

  // Duplicate leave must NOT decrement again.
  r = await processLeaveLiveStream(db, FakeFieldValue, 'alice', { streamId: 's1' });
  assert.equal(r.left, false);
  assert.equal(r.viewerCount, 1);

  // Last leave goes to 0, never negative.
  await processLeaveLiveStream(db, FakeFieldValue, 'bob', { streamId: 's1' });
  r = await processLeaveLiveStream(db, FakeFieldValue, 'charlie', { streamId: 's1' });
  assert.equal(r.viewerCount, 0);
  assert.equal(r.peakViewers, 2);
});

(async () => {
  let failed = 0;
  for (const t of tests) {
    try {
      await t.fn();
      console.log(`  PASS  ${t.name}`);
    } catch (err) {
      failed++;
      console.error(`  FAIL  ${t.name}`);
      console.error(`        ${err && err.stack ? err.stack : err}`);
    }
  }
  console.log(`\n${tests.length - failed}/${tests.length} live streaming function unit tests passed.`);
  process.exit(failed === 0 ? 0 : 1);
})();
