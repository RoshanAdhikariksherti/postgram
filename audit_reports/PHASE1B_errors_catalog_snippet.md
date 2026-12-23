```ts
// server/src/live/errors.ts — DESIGN SNIPPET ONLY (not written to repo)
// Single error vocabulary for the live module. process* throws these; routes.ts
// maps httpStatus -> response. `code` strings mirror Firebase Functions codes so
// the Dart LiveApiException.code maps 1:1 to the old FirebaseFunctionsException.code.
export type LiveCode =
  | 'unauthenticated'
  | 'permission-denied'
  | 'invalid-argument'
  | 'not-found'
  | 'failed-precondition'
  | 'resource-exhausted'
  | 'internal';

const CODE_TO_HTTP: Record<LiveCode, number> = {
  'unauthenticated': 401,
  'permission-denied': 403,
  'invalid-argument': 400,
  'not-found': 404,
  'failed-precondition': 409,
  'resource-exhausted': 429,
  'internal': 500,
};

export class LiveHttpError extends Error {
  public readonly code: LiveCode;

  constructor(code: LiveCode, message: string) {
    super(message);
    this.name = 'LiveHttpError';
    this.code = code;
  }

  get httpStatus(): number {
    return CODE_TO_HTTP[this.code] ?? 500;
  }

  /** Wire-safe shape: { error: { code, message } } */
  toJSON(): { error: { code: LiveCode; message: string } } {
    return { error: { code: this.code, message: this.message } };
  }
}
```

```ts
// server/src/live/gift_catalog.ts — DESIGN SNIPPET ONLY (not written to repo)
// Verbatim from functions/liveStreaming.js:10-81. Only substitution:
//   functions.https.HttpsError -> LiveHttpError.
// Canonical server-authoritative gift catalog. Any client-supplied points,
// prices, wallet balances, or creator earnings are strictly ignored. Optionally
// overridden by admin-managed `gift_catalog/{id}` docs when present + active.
import admin from 'firebase-admin';
import { LiveHttpError } from './errors.js';

export interface GiftSpec {
  id: string;
  name: string;
  emoji: string;
  points: number;
  category: string;
  isPremium: boolean;
}

export interface ResolvedGift {
  id: string;
  name: string;
  emoji: string;
  points: number;
}

export const TRUSTED_GIFT_CATALOG: Readonly<Record<string, GiftSpec>> = Object.freeze({
  rose:        { id: 'rose',        name: 'Rose',        emoji: '🌹', points: 1,      category: 'Flowers',     isPremium: false },
  heart:       { id: 'heart',       name: 'Heart',       emoji: '💖', points: 5,      category: 'Love',        isPremium: false },
  coffee:      { id: 'coffee',      name: 'Coffee',      emoji: '☕', points: 10,     category: 'Food',        isPremium: false },
  clap:        { id: 'clap',        name: 'Clap',        emoji: '👏', points: 20,     category: 'Support',     isPremium: false },
  love:        { id: 'love',        name: 'Love Letter', emoji: '💝', points: 30,     category: 'Love',        isPremium: false },
  fire:        { id: 'fire',        name: 'Fire',        emoji: '🔥', points: 50,     category: 'Hype',        isPremium: false },
  music:       { id: 'music',       name: 'Music',       emoji: '🎵', points: 80,     category: 'Fun',         isPremium: false },
  confetti:    { id: 'confetti',    name: 'Confetti',    emoji: '🎉', points: 100,    category: 'Celebration', isPremium: false },
  trophy:      { id: 'trophy',      name: 'Trophy',      emoji: '🏆', points: 150,    category: 'Achievement', isPremium: true },
  crown:       { id: 'crown',       name: 'Crown',       emoji: '👑', points: 300,    category: 'VIP',         isPremium: true },
  rocket:      { id: 'rocket',      name: 'Rocket',      emoji: '🚀', points: 500,    category: 'Hype',        isPremium: true },
  diamond:     { id: 'diamond',     name: 'Diamond',     emoji: '💎', points: 1000,   category: 'VIP',         isPremium: true },
  unicorn:     { id: 'unicorn',     name: 'Unicorn',     emoji: '🦄', points: 2000,   category: 'Legendary',   isPremium: true },
  castle:      { id: 'castle',      name: 'Castle',      emoji: '🏰', points: 5000,   category: 'Legendary',   isPremium: true },
  lion:        { id: 'lion',        name: 'Lion',        emoji: '🦁', points: 10000,  category: 'Legendary',   isPremium: true },
  star_shower: { id: 'star_shower', name: 'Star Shower', emoji: '🌟', points: 25000,  category: 'Legendary',   isPremium: true },
  galaxy:      { id: 'galaxy',      name: 'Galaxy',      emoji: '🌌', points: 50000,  category: 'Mythic',      isPremium: true },
  dragon:      { id: 'dragon',      name: 'Dragon',      emoji: '🐉', points: 100000, category: 'Mythic',      isPremium: true },
});

export const IDEMPOTENCY_KEY_RE = /^[A-Za-z0-9_-]{8,128}$/;

function normalizeGiftId(value: unknown): string {
  if (typeof value !== 'string') return '';
  return value
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9_]+/g, '_')
    .replace(/^_+|_+$/g, '');
}

/**
 * Resolve the authoritative gift for a raw client giftId.
 * Client points are NEVER trusted; admin `gift_catalog/{id}` may override the
 * built-in fallback only when `active !== false` and `points` is a positive int.
 */
export async function resolveAuthoritativeGift(
  firestore: admin.firestore.Firestore,
  rawGiftId: unknown,
): Promise<ResolvedGift> {
  const giftId = normalizeGiftId(rawGiftId);
  if (!giftId || !Object.prototype.hasOwnProperty.call(TRUSTED_GIFT_CATALOG, giftId)) {
    throw new LiveHttpError('invalid-argument', 'Unknown gift id.');
  }
  const fallback = TRUSTED_GIFT_CATALOG[giftId];
  const catalogSnap = await firestore.collection('gift_catalog').doc(giftId).get();
  if (catalogSnap.exists) {
    const data = catalogSnap.data() || {};
    if (data.active === false) {
      throw new LiveHttpError('failed-precondition', 'This gift is currently unavailable.');
    }
    const points = data.points;
    if (typeof points !== 'number' || !Number.isInteger(points) || points <= 0) {
      throw new LiveHttpError('internal', 'Invalid gift catalog configuration.');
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
```

## Faithfulness checklist vs `liveStreaming.js`

| Element | Source | Preserved |
|---|---|---|
| 18 catalog entries, exact id/name/emoji/points/category/isPremium | `:10-29` | yes |
| `Object.freeze` | `:10` | yes |
| `IDEMPOTENCY_KEY_RE` | `:31` | yes |
| `normalizeGiftId` (trim, lower, `[^a-z0-9_]+`→`_`, strip edge `_`) | `:47-50` | yes |
| unknown id → `invalid-argument` 'Unknown gift id.' | `:54-56` | yes |
| admin doc `active===false` → `failed-precondition` | `:61-63` | yes |
| points not positive int → `internal` | `:64-67` | yes |
| name/emoji override with trim + fallback | `:70-71` | yes |
| no admin doc → built-in fallback | `:75-80` | yes |
| returns `{id,name,emoji,points}` (drops category) | `:68-73/75-80` | yes |

## Notes

1. **`errors.ts` is the single error vocabulary.** `routes.ts` `rateLimitUid` returns `resource-exhausted` (429) directly; adding it to the map keeps one place for the code→status table. `process*` only throw the 6 Functions codes; `resource-exhausted` is the rate-limiter's code.
2. **`toJSON()`** gives a uniform `{ error: { code, message } }` body; `routes.ts` can either build it inline or `res.status(e.httpStatus).json(e)`.
3. **`gift_catalog.ts` reads the admin-managed `gift_catalog/{id}` doc at request time** (not frozen) — matches the CF exactly: admin can change points/active without redeploy, but only within the whitelist of built-in ids (unknown ids still rejected at `:54`). This preserves the `firestore.rules:3002` read-only, `write:if false` (admin-only) contract.
4. **`ResolvedGift` intentionally omits `category`/`isPremium`** — the transaction only needs id/name/emoji/points (same as the CF return), keeping the charged amount authoritative and the gift doc fields identical to what `streamGiftEvents`/`LiveGiftEvent.fromFirestore` expect.
5. **No drift risk**: `functions/liveStreaming.js` can be refactored (Option B) to import these two modules so the future Blaze path and the Node server share one catalog + one error type.
6. **TS strictness**: `Object.prototype.hasOwnProperty.call(...)` guards against prototype-key spoofing (e.g. `giftId='constructor'`), identical to the CF.
