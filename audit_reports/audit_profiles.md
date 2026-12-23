# audit_profiles.md — Profiles module (READ-ONLY)

`ProfileSettingsScreen` lives in a **different** module (`features/profile` singular) — out of scope. `username_profile_route.dart` is a **redirect widget**, not a screen.

## Status table
| Screen | Route | Reachable | Status |
|---|---|---|---|
| ProfileScreen | /profile, /profile/:uid | Y (nav bar, drawer, followers, search, mentions) | **COMPLETE** |
| UserProfileViewScreen | /user-profile | Y (responsive_shell:1143,1156; discovery) | **DUPLICATE** of ProfileScreen |
| EditProfileScreen | /edit-profile | Y (profile:589, user_profile_view:363) | **PARTIAL** (null-safety crash) |
| EditProfilePhotoScreen | /edit-profile-photo | Y (profile:377) | **COMPLETE** |
| EditCoverScreen | /edit-cover | Y (profile:423) | **COMPLETE** |
| ProfileMediaScreen | /profile/:uid/media | Y (profile:1355) | **COMPLETE** |
| ProfileRepliesScreen | /profile-replies | Y | **COMPLETE** |
| PinnedPostsScreen | /profile/:uid/pinned | Y (profile:683) | **PARTIAL** (missing index) |
| BlockedProfileScreen | /blocked/:userId | Y (blocked_accounts:154) | **COMPLETE** |
| BlockedAccountsScreen | /settings/blocked-accounts | Y (settings) | **COMPLETE** |
| UsernameProfileRoute | /u/:username | Y (mentions) | COMPLETE (redirect) |
| CoverEditorController + cover_model | — | N | **DEAD** |

## Key verified findings (file:line)
- **VERIFIED CRITICAL — username change breaks at runtime.** `profile_repository.dart:345` `transaction.delete(oldUsernameDoc)` inside `updateUsername()` (`:323-348`), but `firestore.rules:954-960` for `/usernames/{username}` defines **only `allow read` + `allow create` — NO `allow delete`** → delete denied → username change fails after reserving the new handle (orphaned old entry). NEEDS-RUNTIME-TEST.
- **VERIFIED — PinnedPosts missing composite index.** `pinned_posts_screen.dart:64-67` queries `posts` with `.where('authorUid',==).where('isPinned',==true)` (two equality filters). `firestore.indexes.json` only has `(isPinned ASC, pinnedAt DESC)` (`:577-589`) — **no `(authorUid, isPinned)`** → `FAILED_PRECONDITION needs index`. NEEDS-RUNTIME-TEST.
- **DUPLICATE viewers (verified by barrel + nav).** `profile_screen.dart:44` and `user_profile_view_screen.dart:22` are two independent profile viewers (same 4 tabs, same `profilePostsProvider`/`profileRepliesProvider`/`profileMediaProvider`/`profileFollowersProvider`). `UserProfileViewScreen` is NOT exported from `screens.dart` (imported directly `app_router.dart:19`) yet both are reachable in prod → ~600 lines duplicated logic.
- **NULL-SAFETY crash:** `edit_profile_screen.dart:212` `uid: _currentProfile!.uid` force-unwrap with no null/loading guard → tapping Save before `_loadProfile()` (`:70`) completes throws.
- **Repository bypass:** `blocked_profile_screen.dart:459-463`, `blocked_accounts_screen.dart:45-49`, `pinned_posts_screen.dart:64,206-208` use `FirebaseFirestore.instance` directly instead of `ProfileRepository`/`followRepositoryProvider`.
- **Nav gap:** `profile_screen.dart:649` pushes `/messaging/new-chat` without `targetUid`; `app_router.dart:1708-1710` reads only `storyToShare` from extra → recipient never pre-selected (even `user_profile_view_screen.dart:332-338` extra is dropped).
- **Rules coverage OK (except usernames delete above):** `users/{uid}` read=isAuthenticated (`:536`), update owner + counter-only (`:540-548`); followers/following (`:554-592`); blocks owner-only `!=self`; `usernames` read/create only (`:954-960`) — **the delete gap is the finding**.
- **Dead code:** `cover_controller.dart:22` (`coverEditorControllerProvider`) never imported; `cover_model.dart` types exist only for it. `models.dart:1-2` exports only `cover_model` (omits `blocked_user_model`, `profile_media_model`).
- **Theme:** hardcoded hex `edit_cover_screen.dart:332,390,431,460,466` (`0xFF8B5CF6/0xFF6D28D9/0xFFEF4444`), `profile_screen.dart:472,584` gradients, `edit_profile_screen.dart:176,186,196,279` `Colors.red`, `:846` `Colors.black` default.
- **DOC-MISMATCH:** `PROFILE_UI_UPDATE.md` claims 3 tabs; code `profile_screen.dart:62` `TabController(length: 4)`.
- **Public routes without auth:** `app_router.dart:316-317` `/user-profile`, `/profile-replies` in `_publicPaths`, but Firestore reads need auth → generic error, no login prompt.
- **Quality:** controllers disposed + mounted guards across screens; EditProfilePhotoScreen clean (palette, pinch-zoom, guards).

## Verdict
Functionally complete, genuinely Firestore/Cloudinary-backed for all reachable screens. Two **runtime-breaking** defects verified: username-change delete has no rule, and the pinned-posts query has no matching composite index. Plus a significant duplicate-viewer problem (ProfileScreen vs UserProfileViewScreen), a null-safety crash in EditProfileScreen, dead cover controller/model, repository bypasses, and hardcoded hex in 3 screens. Production-ready only after fixing the rule + index (or confirming via runtime test).
