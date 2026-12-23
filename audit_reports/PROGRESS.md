# Postgram — Evidence-Based Implementation Audit

MODE: READ-ONLY. Source files are never modified. All artifacts live in `audit_reports/`.
Every claim carries `file:line` evidence. Started 2026-12-22.

## Remediation log (explicit user-approved exceptions to READ-ONLY)
- 2026-12-22 — **messaging** (user: "Apply both fixes now"): (1) `firestore.rules:1094` added `'unread'` to conversation-update allowlist; (2) `new_chat_screen.dart:18-29,50-54,57-74` + `app_router.dart:1710-1712` wired `targetUid` so profile "Message" opens that chat. `dart analyze` on both Dart files: No issues found. All other work remains read-only. Revertable via git.

## Progress tracker (update after each module)

| Step / Module | Status | Notes |
|---|---|---|
| Step 0 — Ground truth (screen count + route table) | ✅ DONE (re-verified 2026-12-22) | **267 screens, 297 routes, 0 broken/0 dead.** ROUTE_TABLE.csv has 2 stale voice_notes rows + 4 wrong primary_screen (reels/fullscreen→FullScreenReelsViewer, /u/:username→UsernameProfileRoute, /onboarding/2→OnboardingScreen2, /onboarding/3→OnboardingScreen3). 7 orphan candidates all reachable. |
| Step 0 — flutter analyze | ✅ DONE | lib: 0 err/26 warn/481 info · test: 56 err (suite broken) |
| Step 0 — firestore.rules / indexes / storage / pubspec / functions | ✅ DONE | rules 3479L, indexes 1008L, **storage.rules MISSING**, functions Spark-blocked, server/ (SFU/signaling) real |
| Module: auth | ✅ DONE | audit_auth.md — 11 COMPLETE, 4 PARTIAL; choose_username no-persist bug |
| Module: feed | ✅ DONE | audit_feed.md — LatestFeed PARTIAL (loadMore dead), FilterFeed COMPLETE |
| Module: posts | ✅ DONE | audit_posts.md — mostly COMPLETE; schedule PARTIAL, audio NOT impl, dead alias+files |
| Module: reels | ✅ DONE | audit_reels.md — COMPLETE pipeline; dead aliases/cubit/widget |
| Module: stories | ✅ DONE | audit_stories.md — core COMPLETE; showcase cluster ORPHAN |
| Module: highlights | ✅ DONE | audit_highlights.md — real CRUD; MISSING index (verified); mostly orphan/deep-link |
| Module: profiles | ✅ DONE | audit_profiles.md — complete; VERIFIED username-delete no-rule + pinned no-index + dup viewers |
| Module: followers | ✅ DONE | audit_followers.md — atomic follow; VERIFIED follow_requests open-to-any-auth + nav bug |
| Module: discovery | ✅ DONE | audit_discovery.md — real Firestore+flutter_contacts; loadMore works; SuggestedForYou ORPHAN |
| Module: search | ✅ DONE | audit_search.md — /search live (users/hashtags real, posts client-side); 4 ORPHAN routes + VERIFIED broken nav |
| Module: messaging | ✅ DONE | audit_messaging.md — real+atomic; **[FIXED this session]** unread rule allowlist + NewChatScreen targetUid wired (dart analyze clean; runtime pending); voice dup remains |
| Module: voice_notes | ✅ DONE | audit_voice_notes.md — real but VERIFIED DEAD duplicate (orphan routes, unused by chat) |
| Module: calls | ✅ DONE | audit_calls.md — code-complete; VERIFIED SIGNALING_URL empty + no CallKit ring; call_history orphan |
| Module: video_calling | ✅ DONE | audit_video_calling.md — real 1:1 UI; same signaling gating; theme fail (hardcoded hex) |
| Module: live | ✅ DONE | audit_live.md — data real; 3 VERIFIED security holes (rtc_peers/gifts/viewerCount); P2P not SFU; effect overclaims |
| Remaining modules | ⬜ PENDING | trending, settings, sessions, two_factor, creator, market, bookmarks, collections, polls, media, editor, onboarding, system, misc |
| Module: shop | ✅ DONE | audit_shop.md (2026-12-22) — COMPLETE impl, Firestore+Cloudinary via Riverpod, rules 3360-3577 role-gated, no payment gateway, indexes NOT in repo → NEEDS-INFRASTRUCTURE |
| Files present but UNVERIFIED | ✅ VERIFIED | audit_channels.md (MINOR-DRIFT: schedulePost cite→channel_management.dart:311, rules ±2 lines), audit_communities.md / audit_groups.md / audit_hashtags.md / audit_notifications.md (ACCURATE; only app_constants.dart:78-80→88-90 off-by-10). Substantively trustworthy; citation-fix pass pending. |
| Step 3 — Feature flow traces | 🟡 PARTIAL | FEATURE_FLOWS.md — 15 modules done (auth/feed/posts/reels/stories/highlights/profiles/followers/discovery/search/messaging/voice_notes/calls/video_calling/live); rest pending |
| Step 4 — SUMMARY / MATRIX / GAPS / SECURITY / MARKETING | ⬜ PENDING | |

## Module order (per WORKING RULES)
auth, feed, posts, reels, stories, highlights, profiles, messaging, voice_notes,
calls, video_calling, live, groups, channels, communities, followers, discovery,
search, trending, hashtags, notifications, settings, sessions, two_factor, creator,
market, bookmarks, collections, polls, media, editor, onboarding, misc/lib/screens.

## Documentation reconciliation batch (2026-12-22)
- **Ground truth re-derived from current tree:** 666 Dart files · 267 unique `*Screen` classes · 297 GoRoutes · 49 feature dirs · app_router 2235 lines. (GROUND_TRUTH.md's 266/299 predates the voice_notes route deletions — update its counts.)
- **Created documentation control system:** `docs/README.md` (index) + `docs/DOCUMENTATION_AUDIT.md` (full per-file inventory & reconciliation status).
- **Rewritten:** `MD files/README.md` (was a 5-screen prototype description).
- **Corrected:** `PROJECT_AUDIT_STATUS.md` headline (stale-count banner added; full list rewrite pending).
- **New findings:** (1) `shop` module = 7 screens, undocumented everywhere. (2) `voice_notes` + `call_history` gutted in tree (screens/cubits/repos/services deleted; no dangling refs; app builds). (3) `audit_voice_notes.md` now stale (describes a "DEAD duplicate" that is removed). (4) `storage.rules` absent, `firebase.json` has no storage section.
- **Pending (next batches):** rewrite `PROJECT_AUDIT_STATUS.md` full list; rebuild `SCREEN_MATRIX.csv` (145→~267 rows) and `ROUTE_TABLE.csv` (299→297); reconcile `SCREENS.md`, `CURRENT_WORK_STATUS.md`; audit `shop` + remaining modules; verify the 5 NEEDS-VERIFY audit files; run `flutter analyze`/`flutter test` and record actual outputs.

## Resume instructions
1. Read GROUND_TRUTH.md for the screen inventory + route table.
2. If `_flutter_analyze.txt` is complete, record error/warning counts.
3. Continue the next PENDING module: open each screen file + its repository, fill A–J.
4. Append results to this table before moving on.
