# Curated deployable rules — feed sections A–D ONLY

> Generated 2026-12-23. **Draft only — nothing deployed.** The working
> `firestore.rules` / `firestore.indexes.json` were left completely untouched
> (they still carry every other session's uncommitted edits).

## What these files are
Two clean, deployable artifacts built by taking the **last-committed `HEAD`**
baseline and applying **only my feed-ranking sections A–D** — none of the
concurrent `live_streams` / `group_join_requests` / `roleHolders` /
`validUnreadChange` / `reel_analytics` churn:

| File | Contents |
|---|---|
| `audit_reports/firestore.rules.curated` | HEAD baseline + Section A (counter hardening), B (not_interested/hidden_posts), C (events/post_analytics/feed_rollups). **No `reel_analytics`.** |
| `audit_reports/firestore.indexes.curated` | HEAD baseline + my 2 `events` composite indexes (actor+ts, type+ts). |

## Exact additions (line map in the curated rules file)
- **A** `onlyPostCountersChanged()` hardened + `postCounterDelta` **L577**, `postActorFlipped` **L593**
- **B** `match /not_interested/` **L755**, `match /hidden_posts/` **L763**
- **C** `match /events/` **L3482**, `match /post_analytics/` **L3506**, `match /feed_rollups/` **L3536**
- `events` type allowlist = exactly `impression, view, open, not_interested, hide, profile_visit, search` — the concurrent additions (`completion, replay, skip, watch_duration`) are **not** present.

## Verification (actual output)
Ran my two suites against the **curated** file via patched copies in
`rules-tests/curated/` (path redirected to `firestore.rules.curated`):
- `feed_events.rules.test.mjs` → **18/18 passed**
- `counter_manipulation.rules.test.mjs` → **10/10 passed**
- `firestore.indexes.curated` → valid JSON.

`firestore.rules.test.mjs` (messaging `unread`) was intentionally **not** run
against the curated file: it tests a concurrent fix that is not part of A–D, so
it would correctly fail here.

## How to deploy ONLY my work (when you approve)
```bash
# 1. back up the current working files first
copy firestore.rules firestore.rules.working.bak
copy firestore.indexes.json firestore.indexes.json.working.bak

# 2. stage the curated versions as the active files
copy /Y audit_reports\firestore.rules.curated firestore.rules
copy /Y audit_reports\firestore.indexes.curated firestore.indexes.json

# 3. dry-run then deploy
firebase deploy --only firestore:rules,firestore:indexes --dry-run
firebase deploy --only firestore:rules,firestore:indexes

# 4. restore the working files (so other sessions' edits are not lost)
copy /Y firestore.rules.working.bak firestore.rules
copy /Y firestore.indexes.json.working.bak firestore.indexes.json
```
Step 4 matters: the working tree is shared. Deploy from the curated copies, then
put the working files back so concurrent sessions keep their uncommitted work.

## Residual caveats
- Baseline is last-**committed** HEAD, not guaranteed last-**deployed**. To be
  certain, diff `firestore.rules.curated` against the Firebase Console → Rules
  text before deploying.
- The curated file assumes HEAD's `posts`/`users` base rules are what you want
  live; it changes only the counter path + adds the three collections + two
  owner-only subcollections.
