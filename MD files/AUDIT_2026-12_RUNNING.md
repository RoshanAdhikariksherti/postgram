# Postgram Audit – Working Notes (Phases 1–6)

## PHASE 1 – Architecture map (read-only)

**Stack**
- Flutter 3.41.4 / Dart 3.11.1, 653 Dart files, ~225k LOC, 161 `*_screen.dart` files, 255 `*Screen` classes, 288 `GoRoute`s.
- State: **Riverpod** (`flutter_riverpod`) is the primary system (208 files); `flutter_bloc`/`bloc` is still used by 8 feature areas (call_history, disappearing_messages, encryption, reels, sessions_management, story_highlights, two_factor_auth, voice_notes).
- Routing: `go_router` in `lib/core/network/app_router.dart` (2155 lines, 288 routes, single auth redirect based on `FirebaseAuth.instance.currentUser`, public path allow-list).
- Theme: `AppTheme.build(DesignMode.{light,dark,oled}, accent:)` + `Palette` ThemeExtension (`context.palette`); legacy `AppColors`/`PostgramColors`/`DesignTokens` still widely referenced; ~1000 raw `Color(0x..)` and ~1270 `Colors.*` literals remain.
- Design system: `lib/core/design_system` (colors, typography, spacing, shadows, borders, icons, components + effects).
- Entry: `main.dart` → `Firebase.initializeApp` → `ProviderScope(PostgramApp)`; `PostgramApp` wires presence, incoming calls, scheduled-post publisher, notification service, permissions, theme/accent sync, textScale.
- Backend surface: **Firebase** (Auth, Firestore, Messaging, Analytics, Cloud Functions) + **Node REST backend** (`backend/`, port 3100) for `/health`, `/v1/gifs/trending`, `/v1/gifs/search`, `/v1/link-preview` (all Bearer-ID-token protected except `/health`), + **WebRTC signaling/SFU** (`server/`, socket.io) + third-party HTTP (Strava-free: Overpass/Nominatim/ipapi/ipify, Google OAuth token).
- Cloud Functions: 2FA callables (setupTwoFactor, verifyTwoFactorSetup, verifyTwoFactor, regenerateTwoFactorBackupCodes, disableTwoFactor), SMS/Email/Push verification callables, `onNewChatMessage`, `onNotificationCreated`, `cleanupExpiredStories`.

**Screens (by feature folder)**
onboarding (splash, welcome, onboarding 1-3, permissions, select-interests, roles, sports, crosscheck_showcase), authentication (login, register, account-setup, choose-username, forgot/reset/set-new-password, phone-auth, sms-verify, verification-code, verify-account/email, session-expired, set-up-profile, setup-complete), feed (home, latest, filter), posts (create/detail/rich editor/insights/reposts/scheduled/schedule/quote/tag/audience/location/gif/video picker/menu/publish), stories (feed, viewer, create, archive, audience, insights, question sticker, text editor, sticker picker, viewers, discovery), story_highlights, reels, live, channels, communities, groups, messaging, comments, notifications, search, trending/hashtags, profile/profiles, followers/discovery, settings (account/security/privacy/appearance/language/storage/help/legal/feed prefs/2FA/sessions), calls/video/voice/group calling, market, bookmarks, collections, reels, drafts, editor, polls, voice_notes, audio_library, links, media, notes, creator, system, sessions_management.

**REST API in use (non-Firebase)**
| Endpoint | Method | Auth | Body | Response |
|---|---|---|---|---|
| `GET {POSTGRAM_API_URL}/health` | GET | none | – | `{status, service}` |
| `GET /v1/gifs/trending?limit&offset` | GET | Bearer ID token | – | `{gifs[], total, nextOffset}` |
| `GET /v1/gifs/search?q&limit&offset` | GET | Bearer | – | same |
| `GET /v1/link-preview?url=` | GET | Bearer | – | `{url,title,description,imageUrl,domain}` |
| `{us-central1-<pid>}.cloudfunctions.net/<fn>` | POST | Bearer | `{data:{…}}` | `{result:{…}}` (2FA/verification callables) |
| Google OAuth token / Overpass / Nominatim / ipapi / ipify | various | – | – | third-party |

**Firebase/Firestore collections** from `AppConstants`: users, posts, comments, follows, follow_requests, conversations, messages, groups, channels, communities, stories, notes, calls, notifications, bookmarks, hashtags, blocks, reports, likes, poll_votes (+ many feature-local collections, `users/{uid}/preferences/*`, `user_links`, `market_*`, `sessions`…).

## Baseline measurements (before changes)
- `flutter analyze`: **0 errors**, 47 warnings, 506 infos (555 total). Top: 428 `prefer_const_constructors`, 18 `unused_local_variable`, 10 `unused_field`, 5 `duplicate_import`, 4 `unused_import`, 16 `use_build_context_synchronously`.
- `flutter test`: **146 tests, 16 failing** at baseline:
  - `crosscheck_screens_test.dart`: 12 failures (text/layout expectations drifted for LoginScreen, CrosscheckShowcase, GifPicker, SelectVideo, CreatePoll, StoriesFeed, PublishingPost, AddLink, Bookmarks, CommentsDark, PostMenuSheet, FilterFeed).
  - `market_system_backend_test.dart`: 1 (MarketScreen reads `FirebaseAuth.instance` in build → no Firebase app in test).
  - `profile_screen_test.dart`: 2 (Firestore access without app).
  - `system_legal_screens_test.dart`: 1 (multi-exception).
- `backend npm test`: 4/4 pass. `backend` real server: `/health` 200; no-auth → 401; wrong method → 405; missing `FIREBASE_WEB_API_KEY` → 503.
- **Port 3100 is occupied on this machine by a different Next.js app** → `POSTGRAM_API_URL` default `http://localhost:3100` hits the wrong server (404 HTML) in local dev.
- `backend/.env` missing → `FIREBASE_WEB_API_KEY`, `GIPHY_API_KEY` unset → GIF/link-preview return 503 locally.
- Test scripts `create_test_account.dart` in `test/` produce 17 `avoid_print` infos, `feed_repository_test.dart` unused import.
- `flutter_svg`, `media_kit_libs_linux`, `media_kit_libs_windows_audio` have 0 direct imports (pubspec cleanup candidates; media-kit libs may be needed at runtime).
- Uncommitted working tree: 114 modified + 11 untracked files (13.5k insertions) on `main` — all pre-existing.
- No emulator/desktop run yet; Windows desktop + Chrome + Edge devices available.

## Plan for Phases 2–6 (in order, small commits)

### Phase 2 – Overflows & states
1. Add a reusable overflow/a11y test harness (`test/responsive_audit_test.dart`) that pumps target screens at: 320x568 (small portrait), 360x640, 412x915, 768x1024, 1280x800 (large landscape), 360x640 with `textScale 1.5/2.0`, and fails on RenderFlex overflow / clipped content (`tester.takeException()`).
2. Write a static scan script for risk patterns (unbounded `Column`/`Row` in dialogs/sheets, fixed heights on text, `Expanded` inside scrollables, missing `Flexible` around long text, non-scrollable forms).
3. Fix the highest-risk real screens first: login/register/onboarding/auth, chat, feed/home, post card, profile, settings, dialogs & bottom sheets, market, stories, reels overlays, calls. Use `Flexible`/`Expanded`, `SingleChildScrollView`, `Wrap`, `FittedBox(fit: scaleDown)`, `maxLines`+ellipsis, `LayoutBuilder`/`MediaQuery`, `resizeToAvoidBottomInset`/`viewInsets` padding. No fake fixed sizes.
4. Verify loading / empty / error / offline state exists on each audited screen; add shared `AsyncStateView`-style handling where missing.

### Phase 3 – UI/UX review
- Scoreboard per screen group (visual consistency, spacing, radius, touch ≥48, contrast, nav/back, form UX, dark/light), then targeted fixes. Fix `use_build_context_synchronously`, 48px touch targets, ellipses.

### Phase 4 – Frontend ↔ backend connection
- Run backend on a free port with test env; curl every endpoint + error matrix (200/400/401/403/404/405/429/500/503/timeout/no-internet); verify Dart parsers match JSON exactly; check every UI trigger hits the right API and uses real data; verify token refresh (getIdToken) + logout (deleteTokenForCurrentUser, google sign-out, Firestore listeners). Produce the Screen | Feature | API | Working | Problem | Fix table.

### Phase 5 – Consistency / quality / perf
- Fix all 47 warnings + info classes in `lib` (const, unused, duplicates, deprecated); `dart format`; remove dead files; extract repeated UI; unify theme source (keep `Palette`, migrate obvious hardcoded colors); check `const`, `dispose`, list builders (`ListView.builder`), image cache.

### Phase 6 – Verify & report
- `flutter analyze`, `flutter test`, run app (web/desktop), final report: issues found / fixed / still needs decision / backend-vs-frontend problems.

## Ambiguities / decisions needed (will not guess)
1. Test scripts `test/create_test_account.dart`, `test/comprehensive_test_script.dart`, `test/integration_tests.dart` — move to `tool/` (or delete)?
2. Two state systems (Riverpod + Bloc): keep both, or migrate the 8 Bloc areas? (Recommend keep; no rewrite.)
3. Is `backend/` the only REST backend, or should the signaling/SFU `server/` also be audited for API contract in Phase 4? (Will include read-only.)
4. Port 3100 is used by an unrelated Next.js app on this machine — should the default `POSTGRAM_API_URL` stay `:3100` or become `:3101`/env-only?
