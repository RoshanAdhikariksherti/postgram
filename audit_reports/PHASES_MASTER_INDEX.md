# LIVE — MASTER PROGRAM INDEX (Phases 1–5) — design-only; no repo changes

Single entry point for the entire Postgram **Live** program: the read-only audit plus the five
implementation blueprints. Ties them into one dependency-ordered plan with consolidated gates.

**Status of everything here: DESIGN ONLY.** No `lib/`, `server/`, `functions/`, `firestore.rules`,
`firestore.indexes.json`, `pubspec.yaml`, or `package.json` was modified. Implementation of any
phase needs an explicit go-ahead.

Constraints carried throughout (from project memory / standing rules, restated so the plan is
self-contained):
- **Firebase Spark, no billing → Cloud Functions are NOT deployable.** All ranking/recommendation
  and live business logic stays client-side or on the existing Node signaling server (admin SDK).
- **The agent never runs `firebase deploy`** (rules/functions/indexes). We draft rules + write
  emulator/`rules-tests`; **the user deploys themselves after explicit approval.**
- **Rules hazard:** default-deny + a counter field missing from a write whitelist silently kills a
  signal (the known `watchSeconds`-not-in-reels-update case). Every field a phase relies on must be
  confirmed permitted in `firestore.rules` and asserted by `rules-tests` against the **effective**
  rule.
- **Concurrent churn:** the working tree has heavy parallel edits; plain `git status`/`diff` is
  unreliable for isolating one task. Re-verify each target file's mtime before editing; a rules
  deploy ships the *whole* file, so curate HEAD + own sections rather than trusting raw diff.

---

## 1. Document inventory (exact filenames, `audit_reports/`)

### Audit (problem source)
| File | Holds |
|---|---|
| `LIVE_STREAMING_AUDIT.md` | Full read-only findings: P2P-mesh reality, SFU-dead, Spark CRITICAL blocker, host-authz gap, no recommendation, zero `live_*` analytics. Source of every phase. |

### Phase 1 — Live Cloud Functions → Node server (Spark-compatibility)
| File | Holds |
|---|---|
| `PHASE1_LIVE_FUNCTIONS_TO_SERVER.md` | Rationale, endpoint contracts, migration/rollback, risks. |
| `PHASE1B_BLUEPRINT.md` | Option B design: shared `server/src/live/` module, `functions/` slimmed. |
| `PHASE1B_errors_catalog_snippet.md` | `live/errors.ts` + `live/gift_catalog.ts` snippets. |
| `PHASE1B_gifts_snippet.md` | `live/gifts.ts` verbatim transaction. |
| `PHASE1B_viewers_snippet.md` | `live/viewers.ts` join/leave/heartbeat. |
| `PHASE1B_cleanup_snippet.md` | `live/cleanup.ts` stale-viewer reaper. |
| `PHASE1B_routes_snippet.md` | `live/routes.ts` Bearer + per-UID limiter + 4 endpoints. |
| `PHASE1B_auth_snippet.md` | `auth.ts` `verifyFirebaseToken` extraction. |
| `PHASE1B_dart_client_snippet.md` | Dart flag + `_livePost` + 4 methods + heartbeat timer. |
| `PHASE1B_security_hardening_snippet.md` | C2 `live:host` ownership + H1 `/api/live/notify`. |
| `PHASE1_IMPLEMENTATION_CHECKLIST.md` | Phase 1 runbook (S1–S12, C1–C3, gates, DoD). |
| `PHASE1_MASTER_INDEX.md` | Phase 1 sub-index (linked from §2 of this doc). |

### Phase 2 — SFU (stop P2P mesh) — two options + spike
| File | Holds |
|---|---|
| `PHASE2_SFU_BLUEPRINT.md` | **Option A**: activate existing mediasoup SFU (`mediasoup_client_flutter`). |
| `PHASE2B_LIVEKIT_BLUEPRINT.md` | **Option B**: self-hosted LiveKit (recommended fallback). |
| `PHASE2B_LIVEKIT_SPIKE_CHECKLIST.md` | Bounded feasibility spike (pub-get 6 targets + one device room). |

### Phase 3 — Live analytics + watch-time store
| File | Holds |
|---|---|
| `PHASE3_LIVE_ANALYTICS_BLUEPRINT.md` | `EventTracker` live extension, `live_analytics` + `live_watch` stores, rules/index delta, pure `LiveRanker` stub, Firebase forwarding. |

### Phase 4 — Live recommendation engine
| File | Holds |
|---|---|
| `PHASE4_LIVE_RECOMMENDATION_BLUEPRINT.md` | `LiveRanker` wired into the live tab, `watchedHosts`/`categoryAffinity` affinity, batch analytics read (see §4 `getAll` correction), stable-order-preserving integration. |

### Phase 5 — Online learning + mid-session re-rank + feedback-loop debias
| File | Holds |
|---|---|
| `PHASE5_ONLINE_LEARNING_RERANK_BLUEPRINT.md` | Per-user learned `LiveRankingConfig` deltas (`live_prefs/{uid}`, EMA client-side) blended with a Node-server global quality prior; safe forward-only mid-session re-rank (current pinned, hysteresis); exposure-normalized debias + exploration budget + fatigue. Three flags (`USE_LIVE_ONLINE_LEARN` / `USE_LIVE_MIDRERANK` / `USE_LIVE_DEBIAS`). |

---

## 2. Phase dependency graph

```
                 ┌───────────────────────────────────────────────┐
                 │ PHASE 1  (Spark-compatibility: functions→server)│  ← PREREQUISITE for a
                 │  join/leave/gift/heartbeat/cleanup + C2/H1       │    functional live on Spark
                 └───────────────┬─────────────────────┬──────────┘
                                 │ (heartbeat↔cleanup)  │ (server admin writes viewerCount/gifts)
                    ┌────────────▼───────────┐          │
                    │ PHASE 3  (analytics +   │          │
                    │  watch-time store)      │◀─────────┘  giftPoints fold feeds Phase 4 weighting
                    │  needs rules/index add  │
                    └────────────┬───────────┘
                                 │ (live_analytics + live_watch must exist + have data)
                     ┌────────────▼───────────┐
                     │ PHASE 4  (recommendation│  ranks the live tab with LiveRanker + affinity
                     │  engine)               │
                     └────────────┬───────────┘
                                  │ (needs LiveRanker + live_analytics/live_watch data)
                     ┌────────────▼───────────┐
                     │ PHASE 5  (online learn +│  learns per-user weights, re-ranks forward queue,
                     │  re-rank + debias)      │  debiases the feedback loop
                     └────────────────────────┘

   PHASE 2 (SFU: A or B) ── media-transport only; INDEPENDENT of 1/3/4/5 business layer.
     • can run in parallel; shares only the VPS + SIGNALING_URL + TURN (H3) with Phase 1.
     • Option B additionally closes the TURN gap for live media automatically.
```

**Independence notes:**
- **Phase 2 is orthogonal** to 1/3/4: it swaps the *media* path (P2P→SFU), never touches
  join/leave/gift/counts/chat. It can be scheduled in parallel with Phase 1.
- **Phase 3 → Phase 4 is a hard data dependency:** Phase 4 ranks on `live_analytics`/`live_watch`;
  without Phase 3 shipping + accumulating data, Phase 4 runs on empty stores (safe degradation, but
  pointless). Ship 3, soak, then enable 4.
- **Phase 1 → Phase 3/4:** Phase 1 makes live *functional on Spark* and the server admin-writes
  `viewerCount`/gifts. Phase 4's `giftWeight` needs the server gift path to fold `giftPoints` into
  `live_analytics` (Phase 3 §D3) — confirm before weighting gifts.
- **Phase 4 → Phase 5 is a refinement, not a rewrite:** Phase 5 keeps `LiveRanker.score` untouched and
  only (a) builds its config from learned deltas, (b) re-ranks the forward queue, (c) wraps the score
  in debias math. It needs Phase 3 data + the Phase 4 stable-order seam; the three sub-features (5a/5b/5c)
  are independently flippable, recommended order **5c → 5b → 5a**.

---

## 3. Cross-phase apply order (recommended sequencing)

| Step | Phase | Action | Gated on |
|---|---|---|---|
| 1 | **2 (spike)** | Run `PHASE2B_LIVEKIT_SPIKE_CHECKLIST.md` (pub-get 6 targets + one device room) **before any Phase 2 code** | — |
| 2 | **1** | Implement `PHASE1_IMPLEMENTATION_CHECKLIST.md` (S1–S12, C1–C3) + C2/H1 hardening | — |
| 3 | **1** | Deploy server (user) + flip `USE_LIVE_SERVER_ENDPOINTS` on a dev build; verify counts/gifts/heartbeat on device | step 2 |
| 4 | **3** | Implement analytics + watch-time (tracker ext, `LiveRanker` stub, **rules + indexes drafted**, `rules-tests`) | step 2 (server) |
| 5 | **3** | **User deploys the drafted rules/indexes** (never by agent); then flip `USE_LIVE_ANALYTICS`; soak to build data | step 4 |
| 6 | **2** | Implement chosen SFU (Option A or B) behind `USE_LIVE_SFU`/`USE_LIVE_LIVEKIT`, P2P fallback | step 1 pass |
| 7 | **4** | Implement live-tab ranking behind `USE_LIVE_RECOMMENDATION`; enable after Phase 3 has data | step 5 |
| 8 | **5c** | Implement feedback-loop debias (exposure-normalized quality + exploration budget + fatigue) behind `USE_LIVE_DEBIAS` | step 7 |
| 9 | **5b** | Implement forward-only mid-session re-rank (current pinned, hysteresis, explicit gesture) behind `USE_LIVE_MIDRERANK` | step 7 |
| 10 | **5a** | **User deploys the `live_prefs` rules block** (never by agent), then implement the EMA learner + Node global-prior timer behind `USE_LIVE_ONLINE_LEARN` | steps 8,9 |
| 11 | all | Soak → delete dead fallback branches (no-dead-code rule) once each path is device-proven | steps 3,5,6,7,8,9,10 |

Phase 1 and the Phase 2 spike can start **in parallel** (no shared code). Phase 3 rules must be
**deployed by the user** before Phase 3 data flows; Phase 4 stays OFF until then.

---

## 4. Consolidated verification gates (green per phase before "done")

**Server (Phase 1, and Phase 2 server edits):**
```
cd server
npx tsc --noEmit          # 0 errors after each step
npm run build             # dist/ in sync with src/
npm test                  # new live tests pass; existing call/live_p2p/turn_auth stay green
```
**Client (all phases):**
```
flutter analyze <touched files>     # 0 new issues
dart analyze lib                    # 0 errors in lib/  (test/ has ~56 pre-existing — do NOT claim 0 there)
flutter test test/live_*            # pass
```
**Rules / indexes (Phase 3 introduces them; must stay green):**
```
cd rules-tests && npm test          # asserts the EFFECTIVE rule; every live counter field permitted
```
**Phase 2 SFU:** the §2B spike gates (all 6 targets build + one device room) **before** integration;
then device-verify host uplink stays flat as viewers grow.
**Phase 4:** unit tests prove `LiveRanker` purity + cap + cold-start + affinity + diversity, and that
the analytics fetch is **one batched read** (not N round-trips); screen test proves stable order is preserved.
> ⚠️ **`getAll` correction:** the installed `cloud_firestore` has **no `getAll`** (verified — the only
> `getAll(` in `lib/` is `FlutterContacts.getAll`). Both Phase 4 and Phase 5 batch reads must use
> **`Future.wait(ids.map((id) => ref.doc(id).get()))`**, not `getAll`. Amend the Phase 4 doc's
> `FirebaseFirestore.instance.getAll(...)` when it is implemented.

**Phase 5:** pure unit tests (mirror the ReelRanker test style) for the **learner** (EMA convergence,
clamp bounds, `samples < minSamples` → prior shrinkage, decay), **debias** math (exposure-normalized
quality beats raw volume; low-data shrink; fatigue downweight; reserved exploration slot; category
dispersion), and **re-rank** stability (current index pinned, already-viewed never re-shown ahead,
hysteresis blocks thrash). `live_prefs` rules: `rules-tests` asserts **every learned field is in the
`hasOnly`** (the anti-silent-noop gate — the `watchSeconds` failure mode). Server: `live_quality_prior.test.cjs`.
Env (per project memory): run `flutter` **detached to a file** (flaky in this shell); run the rules
emulator on **alternate ports** (8081/4400 held by a concurrent session) via a temp root `firebase.json`, delete after.

**Functional (device, post-deploy — disclose as "code-complete, not device-verified" until run):**
Phase 1 counts/gifts/heartbeat/reaper; Phase 3 watch-time accrues foreground-only; Phase 2 uplink-flat;
Phase 4 followed/watched hosts surface top, new-user exploration, no mid-swipe jump; Phase 5 learning/decay
across sessions, non-interrupting forward re-rank, reduced bubble (dispersion + top-10 impression share).

---

## 5. Cross-cutting invariants (apply to every phase)

1. **No Blaze, no Cloud Functions** — Spark only. Client writes + existing Node server (admin SDK).
2. **Agent does NOT `firebase deploy`** — draft rules + emulator tests; **user deploys** after approval.
3. **Rules are default-deny + whitelist** — before trusting any counter, grep `firestore.rules` and
   confirm the field is in the write `hasOnly`/allowlist; `rules-tests` assert the effective rule
   (the `watchSeconds` gap is the cautionary precedent).
4. **Every behavior change behind a feature flag** — `USE_LIVE_SERVER_ENDPOINTS`, `USE_LIVE_SFU` /
   `USE_LIVE_LIVEKIT`, `USE_LIVE_ANALYTICS`, `USE_LIVE_RECOMMENDATION`, `USE_LIVE_DEBIAS`,
   `USE_LIVE_MIDRERANK`, `USE_LIVE_ONLINE_LEARN` — all default OFF so shipping changes nothing until flipped.
5. **No silent failure** — server logs route errors; client surfaces gift errors (no bare `catch(_)`);
   tracker re-queues on flush error.
6. **No dead code** — keep the old path (CF `httpsCallable` / P2P / `prioritizeLiveStreams`) until the
   new path is device-proven, then delete the fallback branch.
7. **Single live Firestore snapshot = source of truth** — server admin writes `viewerCount`/gifts;
   client only reads via existing snapshots. No new client writes to those fields.
8. **Concurrent-churn re-verify** before each edit (mtime + isolate own hunks; curate rules file).
9. **Gift/wallet integrity checks copied verbatim** from `functions/liveStreaming.js` (admin bypasses
   rules, so the code is the only guard).

---

## 6. Rules / index change ledger (who touches what)

| Phase | `firestore.rules` | `firestore.indexes.json` | Notes |
|---|---|---|---|
| 1 | **none** | **none** | server admin bypasses rules; `rules-tests` must stay green unchanged. |
| 2 | **none** | **none** | media transport only; no Firestore writes added. |
| 3 | **events allowlist +5 live verbs; new `live_analytics`, `live_watch` blocks** | **`live_watch` composite** | the only phase with a real rules/index delta; Phase 3a can defer the +5 verbs. |
| 4 | **none of its own** (+1 field amendment to Phase 3's `live_watch`: add `category`) | none | pure client ranking + reads. |
| 5 | **new `live_prefs/{uid}` block** (actor-owned, `hasOnly` every learned field) | none (read by doc-id) | server admin writes `qualityPrior`/`giftPoints` onto `live_streams` → **no client rule** for those. |

Because **Phase 3 and Phase 5** are the only rules-touching phases, the **user-deploy steps concentrate
there** — and since a rules deploy ships the whole file, curate HEAD + those sections only (churn hazard).
Phase 5's `live_prefs` `hasOnly` must list every learned field or the learner **silently no-ops** (the
`watchSeconds` trap).

---

## 7. Flag / rollout order (one-line rollback each)

```
USE_LIVE_SERVER_ENDPOINTS=false → Phase 1 client returns to httpsCallable branch
USE_LIVE_SFU / USE_LIVE_LIVEKIT=false → Phase 2 returns to P2P live path
USE_LIVE_ANALYTICS=false → Phase 3 stops writing live events (collections/rules stay harmless)
USE_LIVE_RECOMMENDATION=false → Phase 4 uses prioritizeLiveStreams (today's order)
USE_LIVE_DEBIAS=false → Phase 5c falls back to raw-volume score (Phase 4)
USE_LIVE_MIDRERANK=false → Phase 5b keeps the Phase 4 frozen order (no forward re-rank)
USE_LIVE_ONLINE_LEARN=false → Phase 5a uses LiveRankingConfig.defaults (the static prior, not learned)
```
Enable order = 1 → 3 (deploy rules first) → 2 (independent) → 4 (after 3 has data) → 5c → 5b → 5a
(deploy `live_prefs` rules first). Each flip is independently reversible; no phase's rollback requires
another's.

---

## 8. Open decisions (need user input before implementation)

1. **Phase 2 path:** Option A (mediasoup reuse) vs **Option B (LiveKit, recommended)** — decided by the
   §2B spike outcome (esp. `flutter_webrtc` pin conflict + 6-target build).
2. **Keep P2P as permanent degraded mode** after SFU, or delete it post-soak? (no-dead-code vs safety).
3. **Phase 3a vs 3b:** ship watch-time core only (zero rules change) first, defer the 5 live verbs?
4. **`giftWeight` in Phase 4:** enable only once the server folds `giftPoints` into `live_analytics`
   (else keep 0 to avoid client inflation).
5. **`live:watch` relay-level private enforcement** + per-session viewer cap (audit H2) — Phase 2 or later.

---

## 9. Definition of done

- **Phase 1:** live join/leave/gift/heartbeat/cleanup run via `server/src/live/*` on Spark; counts +
  gifts work through admin writes reflected in the existing snapshot; C2/H1 closed; gates green;
  rollback branch present.
- **Phase 2:** live media flows host→SFU→viewers (A or B) with readiness→P2P auto-fallback,
  validation + caps + correct announced IP, TURN applied; device-verified uplink-flat.
- **Phase 3:** live impressions/view/watch-time/verbs captured via `EventTracker` → `live_analytics`
  + `live_watch`; rules widened; Firebase `live_*` forwarding (non-fatal); pure `LiveRanker` +
  affinity tested; `rules-tests` green with the new rules.
- **Phase 4:** live tab ranked by `LiveRanker` + `watchedHosts`/`categoryAffinity` over free
  `live_streams` fields + one `getAll`; stable order + own-last preserved; degrades to today's order
  when data absent; behind flag; device-proven top-relevance.
- **Program:** all four device-verified, all fallback branches deleted after soak, no Blaze, no agent
  `firebase deploy`, rules/indexes deployed by the user.

---

## 10. Hazard register (cross-phase)

| Hazard | Affects | Mitigation |
|---|---|---|
| Cloud Functions undeployable on Spark | 1,3,4 | client writes + Node server admin (this whole program) |
| Rules deploy ships whole file (churn) | 3 | curate HEAD + own sections; user deploys |
| Counter field missing from write whitelist (watchSeconds precedent) | 3 | grep rules + `rules-tests` assert effective rule for every live field |
| Heartbeat↔cleanup coupling (no heartbeat → reaper kills counts) | 1 | port both together; 90s < 5-min cutoff |
| `mediasoup_client_flutter` build / desktop gap | 2A | spike gates it; pivot to LiveKit (2B) |
| LiveKit `flutter_webrtc` pin conflict | 2B | spike Gate A; bump-or-override decision |
| SFU worker on alpine/musl | 2A | Debian-slim base; verify early |
| Gift client-inflation | 4 | `giftWeight>0` only after server fold |
| Ranking staleness vs stable-swipe | 4 | rank at load + on append only; mid-session re-rank = Phase 5 |
| Feedback-loop / filter bubble | 4 | exploration boost + cold-start floor; full debias = Phase 5 |
