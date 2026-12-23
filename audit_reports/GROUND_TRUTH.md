# STEP 0 — GROUND TRUTH (code-derived, not doc-derived)

> **Re-derived 2026-12-22 against the current working tree** (after voice_notes/call_history gutting + shop rules added). Current authoritative counts: **267 unique `*Screen` classes (271 declarations) · 297 GoRoutes · 666 Dart files · 49 feature dirs · app_router 2235 lines · firestore.rules 3594 lines · storage.rules STILL ABSENT.** The figures below predate the voice_notes route deletion (266/299) and the shop rules expansion (rules 3479→3594); see `docs/DOCUMENTATION_AUDIT.md`.

Method: static scan of `lib/` (excluding `build/`, `.dart_tool/`, `.claude/worktrees/`,
`node_modules/`, `reference_repositories/`, `.demo/`). Screen = public class
`extends StatelessWidget|StatefulWidget|ConsumerWidget|ConsumerStatefulWidget` whose name
ends in `Screen`. Route table parsed from `lib/core/network/app_router.dart`.

## Real screen count
- **266 unique `*Screen` class names** (public, non-underscore).
- **270 class definitions** — 4 names are declared twice in different files (import-collision risk, see below).
- Total public widget classes (screens + UI-kit widgets): 655. Only the 266 `*Screen` classes are treated as candidate screens.

## Route table (app_router.dart)
- **299 `GoRoute` path entries**, all unique (0 duplicate paths).
- **299/299 routes resolve to a real `*Screen` class** (0 builders missing, 0 pointing to a non-existent class).
- **262** of the 266 screen classes are used as a route's primary builder.
- Full table: `ROUTE_TABLE.csv` (route_line, path, primary_screen, screen_file).

## Orphan analysis — effectively ZERO dead screens
4 classes are not a route's *primary* builder, but all are reachable:
| Class | Reachable via | Evidence |
|---|---|---|
| LiveStreamViewerScreen | Nested route builder + live list push | app_router.dart:911, live_streams_screen.dart:171 |
| MediaViewerScreen | Navigator.push | media_admin_screens.dart:262 |
| MentionPeopleScreen | Navigator.push | create_post_screen.dart:338 |
| ScreensGalleryScreen | Debug-only route (its own file) | screens_gallery.dart:309 |

## Duplicate class-name declarations (real finding — name collision)
Same identifier, two files. Importing both in one file would be a compile error; routing
resolves by whichever is imported, so one of each pair may be shadowed:
| Name | File A | File B |
|---|---|---|
| GroupInvitationsScreen | communities/screens/community_extra_screens.dart:97 | groups/screens/group_members_screens.dart:979 |
| GroupMediaScreen | communities/screens/community_extra_screens.dart:819 | groups/screens/group_media_screens.dart:24 |
| AddLinkScreen | links/screens/add_link_screen.dart:8 | profile/screens/add_link_screen.dart:20 |
| StorageManagementScreen | media/screens/media_admin_screens.dart:1181 | settings/screens/data_storage_screens.dart:201 |

## Modules present in lib/features (49 dirs)
audio_library, authentication, bookmarks, calls, call_history, channels, close_friends,
collections, comments, communities, creator, disappearing_messages, discovery, drafts,
editor, encryption, explore, feed, followers, group_calling, groups, hashtags, links,
live, market, media, messaging, notes, notifications, onboarding, polls, posts, presence,
profile, profiles, reels, search, sessions, sessions_management, settings, shop, stories,
story_highlights, system, trending, two_factor_auth, video_calling, voice_calling.
Note: `close_friends`, `disappearing_messages`, `encryption`, `explore`, `group_calling`,
`presence`, `sessions`, `voice_calling` contain **no `*Screen` class** — to be classified
in their module audit (STUB / helper-only / feature-logic-only).

## Doc-vs-code discrepancy (the headline contradiction)
- Docs claim **229 / 206 / 196** screens (SCREENS.md, PROJECT_AUDIT_STATUS.md, summaries disagree).
- Code ground truth: **266 screen classes, 299 routes, 100% routing coverage.**
- Conclusion: the docs UNDER-count and are mutually inconsistent; the actual tree is larger and more fully routed than any single doc states. Per-screen completeness (backend vs UI-only) is what the module audits must determine — routing coverage ≠ feature completeness.

## flutter analyze (Step 0.5)
Parsed from `_flutter_analyze.txt` (full-tree analyze, --no-pub):
- **lib/: 0 errors**, 26 warnings, 481 info → the application code compiles clean.
- **test/: 56 errors**, 3 warnings, 22 info → the test suite is BROKEN against the current
  lib API (e.g. `test/integration_tests.dart` references undefined `TrendingContentType` /
  `TrendingTimeRange`; `test/market_system_backend_test.dart` calls undefined
  `marketItemsProvider`; `test/profile_screen_test.dart` has a notifier signature mismatch).
- Consequence: `flutter test` will not pass as-is. Treat test coverage as NON-functional until
  the suite is reconciled. (lib error count is the meaningful "does it build" signal: it does.)

## Backend / infra (Step 0.4)
- `firestore.rules` = **3479 lines** (substantial ruleset exists — per-module rule checks follow).
- `firestore.indexes.json` = **1008 lines** (many composite indexes declared).
- **`storage.rules` is ABSENT from the project root.** Only a stale copy exists under
  `.artifacts/crosscheck_baseline_2026-11-27/storage.rules`. `firebase.json` has **no `storage`
  section** → Firebase Storage is not configured for deploy and has no in-repo rules.
  → SECURITY_FINDINGS item (unmanaged storage rules).
- Firebase project: `postgram-51dc3` (android/ios/web/macos/windows configs present).
- `functions/` present (index.js, emailVerification.js) — BUT project is on **Spark plan**
  (no billing), so Cloud Functions are **not deployable**; any flow relying on them is
  code-complete only, not live. Verify per feature.
- `server/` is a real Node/TS backend: `src/sfu`, `src/signaling`, `src/turn`, `src/video`,
  `src/index.ts` → group-call signalling / SFU / TURN have a dedicated server (not Cloud
  Functions). Relevant to the Calls/Live feature-flow audit.

## Tooling note (environment)
Bash/PowerShell in this workspace stalls on `flutter`/`node` inline; `flutter analyze` was
launched detached (PID tracked) writing to `_flutter_analyze.txt`. Counts above come from
bounded Node scripts run against the real tree.
