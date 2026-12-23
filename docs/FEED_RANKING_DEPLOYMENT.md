# Feed Ranking & Analytics — Deployment Runbook

> Status of the code: Phases 1–5 are implemented and verified **locally only**.
> The ranking engine (Phase 1) is live in the app today. The event/analytics
> writes (Phases 2, 2b, 3) and the counter-security fix (Phase 4) are **code-
> complete but dormant** until the Firestore rules/indexes below are deployed to
> `postgram-51dc3`. Do NOT deploy without explicit approval — Phase 4 tightens
> existing update permissions.

## 0. Platform constraint (read first)
Firebase project `postgram-51dc3` is on the **Spark (free) plan → Cloud Functions
are not deployable**. Everything in this system is therefore client-side
(Firebase SDK writes + `FieldValue.increment` rollups + read-time aggregation).
There is **no server component to deploy** for ranking/analytics. The only
production writes this runbook performs are Firestore **rules** and **indexes**.

## 1. What changed (files to deploy)

> ⚠️ **Shared working-tree warning.** The repo's live `firestore.rules` /
> `firestore.indexes.json` carry **other sessions' uncommitted edits** (a full
> `live_streams` rewrite, `group_join_requests`, community `roleHolders`, the
> messaging `validUnreadChange`, a foreign `reel_analytics` block, etc.). Running
> `firebase deploy --only firestore:rules` on those files ships **all of it**, not
> just this feed work. **To deploy only the feed sections A–D, use the curated
> files in §1b** — do not deploy the working files directly.

- `firestore.rules` — new blocks (these are the feed sections; the curated file
  below contains exactly these and nothing else):
  - `match /events/{eventId}` (own-write, admin-read, append-only)
  - `match /post_analytics/{postId}` (author/admin read, counter whitelist)
  - `match /feed_rollups/{dayId}` (authed increment-only, admin read)
  - `match /users/{userId}/not_interested/{postId}` + `.../hidden_posts/{postId}`
    (owner-only)
  - hardened `onlyPostCountersChanged()` (+ `postCounterDelta`,
    `postActorFlipped`) — **permission-tightening** for the main `posts` update.
- `firestore.indexes.json` — 2 new `events` composite indexes
  (actor+ts, type+ts).

## 1b. Curated deployable files (RECOMMENDED — feed sections A–D only)

Built by applying **only** the feed sections onto the last-committed `HEAD`
baseline, with none of the concurrent edits:

| File | Contents |
|---|---|
| `audit_reports/firestore.rules.curated` | HEAD baseline + Section A (counter hardening), B (not_interested/hidden_posts), C (events/post_analytics/feed_rollups). **No `reel_analytics`.** |
| `audit_reports/firestore.indexes.curated` | HEAD baseline + the 2 `events` composite indexes. |
| `deploy_curated_feed_rules.ps1` | One-command stage → dry-run → deploy → restore helper (see §4). |

The curated rules were re-verified against their own emulator copies:
`feed_events` **18/18** + `counter_manipulation` **10/10** (see
`audit_reports/FEED_RULES_CURATED_DEPLOY.md`).

## 1c. Verify the curated delta before deploying

`-WhatIf` prints the curated-vs-baseline diff and stops (no backup/stage/deploy).
Because this `firebase-tools` (16.0.1) has **no rules-download command**, `-WhatIf`
falls back to last-committed `HEAD` unless you give it the live rules:

```powershell
# Baseline = last-committed HEAD (approximate):
powershell -ExecutionPolicy Bypass -File .\deploy_curated_feed_rules.ps1 -WhatIf

# TRUE live diff: paste Firebase Console → Firestore → Rules into a local file
# first, then point the preflight at it (the file is read-only, never modified):
powershell -ExecutionPolicy Bypass -File .\deploy_curated_feed_rules.ps1 `
  -WhatIf -DeployedFile .\live_rules_from_console.rules
```

## App code (no deploy action needed — ships with the next app build)
`lib/core/analytics/event_tracker.dart`,
`lib/features/feed/**` (ranker, repository, provider, analytics repo + screen),
`lib/features/posts/**` (detail + menu hooks),
`lib/features/profiles/screens/profile_screen.dart`,
`lib/features/search/providers/search_provider.dart`, route `/feed-analytics`.

## 2. Pre-deploy gate (must be green)
```bash
# from repo root
flutter analyze lib/core/analytics/event_tracker.dart \
  lib/features/feed/repositories/feed_ranker.dart \
  lib/features/feed/repositories/feed_analytics_repository.dart \
  lib/features/feed/providers/feed_provider.dart

flutter test test/feed_ranker_test.dart \
  test/feed_analytics_test.dart \
  test/feed_ranking_perf_test.dart

# from rules-tests/  (local emulator; project demo-postgram; touches no prod)
npm install            # if node_modules missing
firebase emulators:exec --only firestore --project demo-postgram \
  "node feed_events.rules.test.mjs && node counter_manipulation.rules.test.mjs && node firestore.rules.test.mjs"
```
Expected: 0 analyzer issues; feed_ranker 7, feed_analytics 5, perf 3 tests pass;
rules suites 18 + 10 + 13 pass. If anything is red, STOP.

## 3. Dry-run the rules/indexes (no write)
If you deploy the **curated** files via the script in §4, it runs the dry-run for
you (with `-WhatIf` for the diff). To dry-run manually against the curated files,
stage them first (§4 step 1), then:
```bash
firebase deploy --only firestore:rules,firestore:indexes --dry-run
```
Review the plan. Confirm it only ADDS the four feed blocks + 2 indexes and the
`onlyPostCountersChanged` change; nothing else is removed. (If you see
`live_streams`/`group_join_requests`/`reel_analytics` in the plan, you staged the
wrong file — that is the shared working tree, not the curated one.)

## 4. Deploy (explicit approval required)

**Recommended — curated, one command, auto-restore.** The script stages the
curated files, dry-runs, deploys only if `-ConfirmDeploy` is set, then **always
restores** the original working files (try/finally) so other sessions' uncommitted
edits survive. It keeps timestamped `.predeploy_<stamp>.bak` backups.
```powershell
# Rehearsal (stage → dry-run → restore; NO production write):
powershell -ExecutionPolicy Bypass -File .\deploy_curated_feed_rules.ps1

# Real deploy (explicit approval):
powershell -ExecutionPolicy Bypass -File .\deploy_curated_feed_rules.ps1 -ConfirmDeploy
```

**Manual alternative** (only if you understand the shared-tree risk):
```bash
# 1. stage curated files over the working files (back them up first!)
#    copy firestore.rules firestore.rules.working.bak
#    copy /Y audit_reports\firestore.rules.curated firestore.rules
#    copy /Y audit_reports\firestore.indexes.curated firestore.indexes.json
# 2. deploy
firebase deploy --only firestore:rules,firestore:indexes
# 3. restore the working files
```
- Deploy **indexes first** (they build in the background and must exist before
  the dashboard's `events` queries run). Rules can go in the same command.
- The counter-hardening goes live immediately for all clients.

## 5. Post-deploy smoke test (read-only, safe)
1. Sign in as a normal user → open Home (For You). Scroll a few cards.
2. In Firebase Console → Firestore, confirm:
   - `events/` has new docs with `type: impression` (+ `open` after opening a
     post, `profile_visit` after a profile, `search` after a search).
   - `post_analytics/{postId}` shows `impressions`/`opens` incrementing.
   - `feed_rollups/<YYYY-MM-DD>` shows `requests`, `candidates`, `impressions`.
3. Sign in as an admin (see §7) → open `/feed-analytics` → numbers populate.
4. Try a fake like (set `likesCount` +100 via console as a non-author) → must be
   **rejected** by the new rule.

## 6. Rollback
If you deployed via the script, your original working files were already restored
after the deploy (the script only changes production, not the local tree). To
revert **production** rules to the prior live version, re-deploy the previous
curated/baseline file, or paste the prior text from the Firebase Console → Rules
→ **Rules history** tab. The script also leaves timestamped backups:
`firestore.rules.predeploy_<stamp>.bak` / `firestore.indexes.json.predeploy_<stamp>.bak`.

> Do **not** `git stash` to roll back here — the working tree is shared with other
> sessions and a stash would sweep up their uncommitted edits too.

The app degrades gracefully: with old rules, event writes fail (logged, not
crashing) and the dashboard shows "Not tracked". No data loss.

## 7. Granting dashboard access (admin claim)
The dashboard + `events`/`feed_rollups` reads require `token.admin == true`.
Set the custom claim for a user (needs the Firebase Admin SDK / Console auth
extension — run by the project owner locally):
```bash
firebase auth:setUserCustomClaims <uid> '{"admin":true}'
```
The user must re-authenticate for the claim to appear in their token.
**Never** grant `admin` broadly — it unlocks read of all behavioral events.

## 8. Data retention & cleanup (Spark limitation)
No scheduled Functions → `events` grows unbounded. Client-side mitigation is
planned but not yet wired; interim manual cleanup:
- Firestore Console → delete `events` docs older than 90 days, or
- run a one-off local script using the Admin SDK against `postgram-51dc3`.
`feed_rollups` are tiny (1 doc/day) — keep indefinitely.

## 9. Residual / not deployed
- **Baseline caveat:** the curated files are built on last-committed `HEAD`, not
  guaranteed last-deployed. For a true live diff use §1c `-WhatIf -DeployedFile`,
  or diff `audit_reports/firestore.rules.curated` against Firebase Console → Rules.
- Review artifacts: `audit_reports/FEED_RULES_MY_ADDITIONS.md` (my blocks isolated,
  concurrent edits flagged) and `audit_reports/FEED_RULES_CURATED_DEPLOY.md`
  (curated line-map + verified test counts + safe deploy/restore steps).
- `communities/{id}/posts` counter rule is still loose (out of Phase-4 scope).
- `view` event type is allowed by rules but the app uses `open` for post detail;
  no separate `view` producer wired.
- Following-vs-recommended split + interest distribution rollups are not yet
  aggregated (dashboard shows "Not tracked").
