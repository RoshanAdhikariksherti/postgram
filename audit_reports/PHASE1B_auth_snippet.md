```ts
// server/src/auth.ts — DESIGN SNIPPET ONLY (not written to repo)
// Extracted verbatim from server/src/index.ts:18-56 so BOTH index.ts and
// live/routes.ts share ONE token-verification implementation (no drift).
// Side-effect-free at import except the production guard; admin.auth() is only
// touched at call time, after index.ts has run admin.initializeApp().
import admin from 'firebase-admin';

export const isProduction = process.env.NODE_ENV === 'production';

/**
 * Local development fallback: without a service-account key firebase-admin
 * cannot verify ID tokens, so a Firebase web API key can verify them through
 * the Identity Toolkit REST API instead. Never set DEV_AUTH_API_KEY in
 * production; the admin SDK path is used whenever it is absent.
 */
const devAuthApiKey = process.env.DEV_AUTH_API_KEY?.trim();

if (isProduction && devAuthApiKey) {
  throw new Error('DEV_AUTH_API_KEY must not be set when NODE_ENV=production.');
}

if (devAuthApiKey) {
  console.warn('DEV_AUTH_API_KEY is set: verifying tokens via Identity Toolkit (development only)');
}

export async function verifyFirebaseToken(token: string): Promise<string> {
  if (devAuthApiKey) {
    const response = await fetch(
      `https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=${devAuthApiKey}`,
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ idToken: token }),
      },
    );
    const data = (await response.json().catch(() => null)) as
      | { users?: Array<{ localId?: unknown }> }
      | null;
    const uid = data?.users?.[0]?.localId;
    if (!response.ok || typeof uid !== 'string' || uid.length === 0) {
      throw new Error('Invalid authentication token');
    }
    return uid;
  }
  const decoded = await admin.auth().verifyIdToken(token, true);
  return decoded.uid;
}
```

## `server/src/index.ts` — extraction diff (illustrative)

```ts
  import admin from 'firebase-admin';
  // ... other imports ...
+ import { verifyFirebaseToken, isProduction } from './auth.js';

  dotenv.config();
  admin.initializeApp();                       // :16 stays

- const isProduction = process.env.NODE_ENV === 'production';   // :18 -> imported
- /** DEV_AUTH_API_KEY doc comment */                           // :20-25 -> moved
- const devAuthApiKey = process.env.DEV_AUTH_API_KEY?.trim();   // :26 -> moved
- if (isProduction && devAuthApiKey) {                          // :27-29 -> moved
-   throw new Error('DEV_AUTH_API_KEY must not be set when NODE_ENV=production.');
- }
- async function verifyFirebaseToken(token: string): Promise<string> { ... } // :31-52 -> moved
- if (devAuthApiKey) { console.warn(...) }                      // :54-56 -> moved
```

## Faithfulness checklist vs `index.ts:18-56`

| Element | Source | Preserved |
|---|---|---|
| `isProduction = NODE_ENV==='production'` | `:18` | yes (exported for reuse) |
| `devAuthApiKey = DEV_AUTH_API_KEY?.trim()` | `:26` | yes |
| prod guard: throw if both set | `:27-29` | yes (module load) |
| dev warning log | `:54-56` | yes |
| Identity Toolkit `accounts:lookup` POST | `:33-41` | yes |
| parse `users[0].localId`, reject on `!ok`/non-string/empty | `:42-48` | yes |
| throw `'Invalid authentication token'` | `:46` | yes |
| admin path `verifyIdToken(token, true)` (revoked-check) | `:50-51` | yes |
| return `decoded.uid` | `:51` | yes |

## Notes / gotchas

1. **Import side-effect order** — ES imports are hoisted, so `auth.ts` runs its module body (env read + prod-guard throw) *before* `index.ts` body and *before* `admin.initializeApp()`. That is fine: the guard only reads `process.env`, and `admin.auth()` is invoked at request time (post-init). No "no app" error.
2. **`/ready` `authMode` line** (`index.ts:127`) references `devAuthApiKey`, which is now private to `auth.ts`. Fix: either export a tiny helper `export const authMode = devAuthApiKey ? 'dev_identity_toolkit' : 'firebase_admin';` from `auth.ts` and use it, or drop the field. Recommended: add `authMode` export (keeps `/ready` output identical). This is the only downstream reference to the moved `devAuthApiKey`.
3. **`isProduction` reuse** — `index.ts:63,107,281` still need it; importing it avoids a second definition and any drift in the `NODE_ENV` check.
4. **Security caveat (pre-existing, not introduced here)** — the Identity Toolkit `accounts:lookup` dev path checks the token is *valid for the project* but does **not** validate expiration/audience the way `verifyIdToken` does. It is intentionally dev-only and hard-gated out of production by the module-load throw (`:27-29`). Kept verbatim; do not enable in prod.
5. **Single implementation** — after this extraction, `live/routes.ts` and `index.ts` both call the same `verifyFirebaseToken`, so socket-auth (`index.ts:318-327`) and the new HTTP live endpoints enforce identical auth semantics.
6. **No behavior change** — this is a pure move; token verification logic is byte-for-byte the same as `index.ts:31-52`.

## Optional `authMode` export (to keep `/ready` identical)

```ts
// append to auth.ts
export const authMode: 'dev_identity_toolkit' | 'firebase_admin' =
  devAuthApiKey ? 'dev_identity_toolkit' : 'firebase_admin';
```
```ts
// index.ts :127  ->  authMode,   (imported)
```
