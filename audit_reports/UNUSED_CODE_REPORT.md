# UNUSED CODE AUDIT — Phase A (read-only inventory, NO deletions)

> Generated 2026-12-22 against the **current working tree** (666 Dart files in `lib/`,
> 319 files concurrently modified by other sessions at scan time).
> Method: Dart analyzer findings (`_flutter_analyze.txt`) re-verified against live files +
> a Node import/export/part reference-graph scan + pubspec/dependency grep.
> Every item carries `file:line` evidence. Nothing below has been deleted.
>
> **Status: Phase B EXECUTED (user-approved). Phases C/D/E pending further go-ahead.**

## Phase B — executed 2026-12-22 (analyzer-verified unused code removed)

Re-read each target region first (319 concurrent-modified files), confirmed every removed
expression was side-effect-free, then removed. `dart analyze` on all 12 touched files after:
**0 errors, 0 warnings** (only pre-existing `info` lints remain — none introduced).

Removed:
- **2 unused imports**: `staggered_reveal.dart` (design_tokens), `drafts_screen.dart` (colors).
- **8 unused local variables**: `animated_progress_indicator.dart` (progress),
  `animated_story_ring.dart` (palette, unviewedCount, viewedAngle),
  `social_actions.dart` (theme), `schedule_post_screen.dart` (textColor, timeText),
  `crosscheck_ui_105.dart` (isSelected).
- **6 write-only private fields**: `animated_presence_indicator.dart` (_previousStatus + 2 assignments),
  `elastic_button.dart` (_focused ×2 + their dead setState assignments; the onFocusChange handler
  that also forwarded `widget.onFocusChange` was preserved), `staggered_reveal.dart` (_visibleIndices),
  `media_storage_config.dart` (_kApiKey, _kApiSecret, _envApiKey, _envApiSecret — dead constants;
  the actual deprecated client-secret fields and all security logic left intact).
- **2 unreferenced private methods**: `choose_username_screen.dart` (_showError),
  `two_factor_method_selector.dart` (_selectMethod). Verified `_errorMessage` and `_selectedMethod`
  are still read elsewhere → no new orphans.

Intentionally RETAINED:
- `system_screens.dart:29` `extra` param — public widget constructor param; removal is a public-API
  change with no functional benefit (task §"Preserve public APIs").
- All 4 conditional-import web/stub files (false positives).

Files changed (12):
`staggered_reveal.dart`, `drafts_screen.dart`, `animated_progress_indicator.dart`,
`animated_story_ring.dart`, `social_actions.dart`, `schedule_post_screen.dart`,
`crosscheck_ui_105.dart`, `animated_presence_indicator.dart`, `elastic_button.dart`,
`media_storage_config.dart`, `choose_username_screen.dart`, `two_factor_method_selector.dart`.

---

## A. Analyzer-verified unused code — SAFE removal candidates (Phase B)

These are proven by the Dart analyzer to have no references. Re-confirmed present in the live tree.
Mechanical, reversible, low-risk.

### A1. Unused imports (lib/)
| File:line | Import |
|---|---|
| `lib/core/design_system/components/effects/staggered_reveal.dart:3` | `package:postgram/core/theme/design_tokens.dart` |
| `lib/features/drafts/screens/drafts_screen.dart:6` | `package:postgram/core/design_system/colors.dart` |

### A2. Unused local variables (lib/)
| File:line | Variable |
|---|---|
| `lib/core/design_system/components/effects/animated_progress_indicator.dart:703` | `progress` |
| `lib/core/design_system/components/effects/animated_story_ring.dart:290` | `palette` |
| `lib/core/design_system/components/effects/animated_story_ring.dart:298` | `unviewedCount` |
| `lib/core/design_system/components/effects/animated_story_ring.dart:355` | `viewedAngle` |
| `lib/core/widgets/social_actions.dart:334` | `theme` |
| `lib/features/posts/screens/schedule_post_screen.dart:688` | `textColor` |
| `lib/features/posts/screens/schedule_post_screen.dart:695` | `timeText` |
| `lib/screens/crosscheck_ui_105.dart:175` | `isSelected` |

### A3. Write-only private fields (analyzer: value never read)
| File:line | Field | Note |
|---|---|---|
| `lib/core/design_system/components/effects/animated_presence_indicator.dart:70` | `_previousStatus` | assigned at :75,:96 but never read → remove field + both assignments |
| `lib/core/design_system/components/effects/elastic_button.dart:77` | `_focused` | |
| `lib/core/design_system/components/effects/elastic_button.dart:257` | `_focused` | |
| `lib/core/design_system/components/effects/staggered_reveal.dart:298` | `_visibleIndices` | |
| `lib/core/services/storage/media_storage_config.dart:65,66,90,94` | `_kApiKey`,`_kApiSecret`,`_envApiKey`,`_envApiSecret` | **verify before removing** — these look like Cloudinary key holders; confirm the live path reads keys elsewhere (security-adjacent, do not blind-delete) |

### A4. Unreferenced private methods / elements
| File:line | Declaration |
|---|---|
| `lib/features/authentication/screens/choose_username_screen.dart:109` | `_showError` (a *different* `_showError` in `login_screen.dart:77` IS used) |
| `lib/features/two_factor_auth/widgets/two_factor_method_selector.dart:102` | `_selectMethod` |
| `lib/features/system/screens/system_screens.dart:29` | `extra` param never passed (`unused_element_parameter`) |

### A5. Unused imports (test/) — suite already broken (56 errors), fix alongside test reconciliation
`test/feed_repository_test.dart:3`, `test/responsive_audit_test.dart:12,135`.

---

## B. Orphan FILE candidates (Phase C) — NOT yet safe; needs per-file confirmation

My scan flags a file "orphan" when no other Dart file `import`/`export`/`part`s it.
**Caveat applied:** conditional platform imports (`if (dart.library.js_interop) …`) are invisible to
a naive import-graph, so those were manually re-checked.

### B1. FALSE POSITIVES — DO NOT DELETE (referenced via conditional/platform imports)
| File | Referenced by |
|---|---|
| `lib/features/authentication/repositories/windows_google_sign_in_stub.dart` | `auth_repository.dart:12` (conditional) |
| `lib/features/messaging/providers/voice_blob_reader_web.dart` | `chat_detail_screen.dart:11` (conditional) |
| `lib/features/messaging/providers/audio_recording_file_web.dart` | `audio_recorder_provider.dart:6` (conditional) |
| `lib/core/services/storage/media_bytes_reader_web.dart` | `reel_publish_screen.dart:10` (conditional) |

### B2. STRONG orphan candidates — review individually (large, superseded, or duplicate impls)
These are real Dart files with public classes that nothing imports. Each needs a manual
"confirm no dynamic/string usage" pass before deletion. Listed largest-first.
| File | Lines | Likely reason |
|---|---|---|
| `lib/core/design_system/postgram_theme.dart` | 1012 | Duplicate `PostgramTheme` (also `lib/utils/theme.dart:28`) — consolidation, not delete |
| `lib/core/widgets/post_creation_components.dart` | 555 | superseded by feature-local widgets |
| `lib/features/posts/widgets/post_card_v2.dart` | 454 | "v2" variant — confirm which card is live |
| `lib/core/widgets/social_actions.dart` | 444 | superseded |
| `lib/features/reels/cubits/reels_cubit.dart` | 294 | reels uses a different state path |
| `lib/features/comments/widgets/post_preview_widget.dart` | 276 | superseded |
| `lib/widgets/profile_header.dart` | 255 | superseded by feature/profiles |
| `lib/widgets/search_user_card.dart` | 167 | superseded |
| `lib/widgets/explore_post_card.dart` | 162 | superseded |
| `lib/widgets/user_suggestion_card.dart` | 160 | superseded |
| `lib/models/video_creation_model.dart` | 132 | duplicate model layer (`lib/models` vs feature models) |
| `lib/models/sticker_model.dart` | 106 | |
| `lib/shared/models/call_model.dart` | 99 | duplicate `CallModel` (also `features/calls/models/call_model.dart`) |
| `lib/models/live_summary_model.dart` | 98 | |
| `lib/core/config/firebase_options.dart` | 71 | duplicate `DefaultFirebaseOptions` (also `lib/firebase_options.dart`) — main.dart uses root one |
| `lib/core/utilities/text_parser.dart` | 65 | |
| `lib/core/widgets/search_field.dart` | 50 | |
| `lib/models/post_model.dart` | 44 | duplicate `Post`/`User` (also `features/posts/models/post_model.dart`) |
| `lib/core/widgets/engagement_badge.dart` | 40 | |
| `lib/features/posts/utils/insights_utils.dart` | 31 | duplicate `NumberFormatter` |
| `lib/core/design_system/components/effects/effect_components.dart` | 24 | |
| `lib/core/widgets/app_bar_title.dart` | 18 | |
| `lib/models/user_model.dart` | 18 | duplicate `User` |
| `lib/core/widgets/app_bar_search_button.dart` | 17 | |
| `lib/core/design/app_colors.dart` | 2 | near-empty shim |
| `lib/screens/crosscheck_showcase_screen.dart` | 2 | crosscheck/debug artifact |

### B3. Barrel / index files (unreferenced `export` shims) — low value, confirm before touching
`lib/lib.dart`, and `features/*/…​.dart` barrels: `sessions_management`, `two_factor_auth`,
`voice_calling`, `drafts`, `disappearing_messages`, `encryption`, `links`, `voice_notes`,
`settings`, `authentication`, `call_history`, `discovery`, `feed`, `reels`, `audio_library`,
`followers`, `hashtags`, `group_calling`, `sessions`, `trending`, plus nested
`feed/screens/filter/index.dart`, `story_highlights/{screens,models,widgets}/…`,
`bookmarks/widgets/widgets.dart`, `shared/widgets/widgets.dart`, `audio_library/services/services.dart`,
`followers/controllers/controllers.dart`.
> Note: several of these are the **module facade files** — deleting them is harmless only if truly
> nothing imports them, but they are cheap to keep and low-risk to leave. Recommend LEAVE unless
> the user wants aggressive pruning.

---

## C. Duplicate class declarations (Phase D — consolidation, NOT deletion)

34 class names are declared in two files. Some are genuine duplicate implementations to reconcile;
others are intentional (e.g. a barrel re-export). Highest-value real duplicates:

| Class | Location A | Location B | Action |
|---|---|---|---|
| `DefaultFirebaseOptions` | `core/config/firebase_options.dart:6` | `firebase_options.dart:16` | confirm which main.dart imports, drop other |
| `PostgramColors` | `core/design_system/colors.dart:20` | `utils/theme.dart:2` | consolidate theming |
| `PostgramAppBar` | `core/design_system/components/app_bar.dart:19` | `shared/widgets/app_app_bar.dart:3` | pick authoritative |
| `PostgramTheme` | `core/design_system/postgram_theme.dart:947` | `utils/theme.dart:28` | consolidate |
| `AppConstants` | `core/config/app_constants.dart:2` | `core/utils/constants.dart:11` | consolidate |
| `AppColors` | `core/theme/app_colors.dart:14` | `core/utils/constants.dart:146` | consolidate |
| `PrimaryButton` | `core/widgets/postgram_ui_kit.dart:539` | `shared/widgets/primary_button.dart:2` | pick authoritative |
| `CallModel` | `features/calls/models/call_model.dart:16` | `shared/models/call_model.dart:15` | drop shared dup |
| `CommentRepository` | `features/comments/repositories/…:9` | `features/posts/repositories/…:12` | **trace callers, pick one** |
| `CommentWidget` | `features/comments/widgets/…:12` | `features/posts/widgets/…:15` | **trace callers, pick one** |
| `Post` / `User` | `features/posts/models/post_model.dart:10` | `models/post_model.dart:1` | drop legacy `models/` |
| `PollOption` | `features/polls/models/poll_model.dart:134` | `shared/models/post_model.dart:3` | consolidate |
| `ProfileStats` | `features/profiles/models/…:231` | `models/profile_model.dart:1` | consolidate |
| `StoryHighlight` | `…/story_highlight_model.dart:392` | `…/story_highlights_main_screen.dart:11` | consolidate |
| `TrendingTopic` | `features/explore/models/…:3` | `features/trending/models/…:124` | consolidate |
| `GroupInvitationsScreen` / `GroupMediaScreen` | `communities/screens/community_extra_screens.dart` | `groups/screens/…` | routing shadowing risk — verify which is routed |
| `AddLinkScreen` | `links/screens/add_link_screen.dart:7` | `profile/screens/add_link_screen.dart:19` | verify routed |
| `StorageManagementScreen` | `media/screens/media_admin_screens.dart:1180` | `settings/screens/data_storage_screens.dart:200` | verify routed |
| `NumberFormatter` | `features/posts/models/post_insights_model.dart:291` | `features/posts/utils/insights_utils.dart:1` | drop unused |
| `PopularAccountsPage` | `discovery/repositories/discovery_repository.dart:401` | `discovery/repositories/popular_accounts_repository.dart:6` | verify |
| Effects dups (`AnimatedStoryRing`,`AnimatedToast`,`ElasticButton`,`ExpandableText`,`HeroMedia`,`LivePulseIndicator`,`ParallaxHeader`,`ProgressiveImage`,`StaggeredReveal`,`SwipeActionContainer`,`TypingIndicator`,`VoiceWaveform`) | `core/design_system/components/effects/*` | `core/effects/*` | **two parallel effect modules — decide authoritative** |

> **Do NOT merge different systems with similar names** (task §6): 1:1 calling, group calling, live
> WebRTC stay separate.

---

## D. Unused dependencies (Phase E) — triaged, NOT confirmed-safe yet

| Package | Verdict | Reason |
|---|---|---|
| `flutter_svg` | **Likely removable** | no `package:flutter_svg` / `SvgPicture` anywhere in lib |
| `media_kit_libs_linux` | **Needs dep-tree check** | main `media_kit` not imported; only `just_audio_media_kit` used — confirm it doesn't pull these at build |
| `media_kit_libs_windows_audio` | **Needs dep-tree check** | same as above |
| `cupertino_icons` | **KEEP** | provides the Cupertino icon font used implicitly by `CupertinoIcons` (flutter SDK) — removal breaks icons |
| `flutter_lints` | **KEEP** | referenced by `analysis_options.yaml` |
| `flutter_launcher_icons` | **KEEP** | build-time tool in dev deps |

---

## E. Assets, fonts, animations — NOT RUN this pass
Asset-reference scan deferred to next batch (would flag unused images/fonts). No claims made.

## F. Cloud Functions / server / rules / indexes — CRITICAL INFRA, do not touch
`firestore.rules` (3594L), `firestore.indexes.json`, `functions/`, `server/` (SFU/signaling/TURN)
are infrastructure. `storage.rules` is **absent** (a security gap, not dead code). No deletions.

---

## Summary of counts (Phase A)
- Dart files inspected: **666** (lib) + test scan.
- Analyzer-verified unused items (safe Phase B): **2 imports, 8 local vars, 6 write-only fields, 3 unreferenced methods, 3 test imports**.
- Orphan files: 60 flagged → **4 false positives (conditional imports)**, **~26 strong review candidates**, **~28 barrel/facade files (recommend keep)**.
- Duplicate class declarations: **34** (consolidation work, Phase D).
- Unused deps: **1 likely (`flutter_svg`)**, **2 needs-check (`media_kit_libs_*`)**, **3 keep**.

## Recommended execution order (pending go-ahead)
1. **Phase B (safe):** remove A1–A5 analyzer-verified items (re-run `dart analyze` on touched files after).
2. **Phase C (reviewed):** confirm + delete B2 strong orphans one-by-one with diff review.
3. **Phase D:** consolidate duplicates in C (highest value: the two parallel `core/effects` vs `core/design_system/components/effects` modules; the `models/` legacy layer).
4. **Phase E:** `flutter_svg` (+ `media_kit_libs_*` after tree check), then asset scan.

> ⚠️ **Concurrency risk:** 319 files are modified by other active sessions. Before any deletion I will
> re-read the exact target region and confirm it still matches, to avoid clobbering concurrent work.
