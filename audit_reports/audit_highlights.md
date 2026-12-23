# audit_highlights.md — Story Highlights module (READ-ONLY)

Firestore paths are **subcollections** `users/{uid}/story_highlights/{id}` (+ `…/views/{viewerUid}`, `story_highlight_categories`), NOT top-level. `StoryHighlightsEditScreen` and `StoryHighlightCategoryScreen` live inside `story_highlights_screen.dart:290` / `story_highlight_viewer_screen.dart:623` (not separate files).

## Status table
| Screen / class | Route | Reachable | Status |
|---|---|---|---|
| NewHighlightScreen | /highlights/new | Y (from story_archive) | **COMPLETE** |
| NewHighlightScreen (edit alias) | /highlights/:highlightId/edit | N | **DUPLICATE** (dead edit route) |
| StoryHighlightsMainScreen | /highlights | deep-link only | **ORPHAN** |
| StoryHighlightsEditScreen | /story-highlights/edit | deep-link only | **PARTIAL** |
| StoryHighlightsScreen | /story-highlights/:userId | deep-link only | **ORPHAN** |
| StoryHighlightCategoryScreen | /story-highlights/:userId/category/:category | N | **ORPHAN** |
| StoryHighlightViewerScreen | /story-highlights/:userId/highlight/:highlightId | deep-link only | **PARTIAL** |
| StoryHighlightCard | (widget) | Y (via orphan screens) | COMPLETE |
| StoryHighlightGridItem / CategoryPicker | (widget) | N | **ORPHAN** |
| StoryHighlightsPreview / MainScreenPreview | (none) | N | **UI-ONLY / dead** |
| StoryHighlightsCubit | (bloc) | only orphan screens | **PARTIAL** (bypassed by reachable screen) |

## Key verified findings (file:line)
- **Backend is REAL (not mock).** Reads `story_highlights_main_screen.dart:62`→`story_highlight_repository.dart:118-134`; writes create `new_highlight_screen.dart:309-315`→repo `:33-77` (`.set` `users/{uid}/story_highlights/{id}`), update repo `:163`, delete `story_highlights_main_screen.dart:428-430`→repo `:177-197`, reorder/pin cubit `:180,205`→repo `:210,278`. Cover upload→Cloudinary `MediaStorageService().uploadImageFile` repo `:80-93`; delete via `cloudinaryAdminClient` `:200-207`. grep clean: no mock/dummy/TODO/Future.delayed/empty-onPressed.
- **VERIFIED — MISSING composite index (NEEDS-RUNTIME-TEST, likely runtime fail).** `getHighlights()` orders `position`+`createdAt` (`story_highlight_repository.dart:124-125`); `getHighlightsForUser()` filters `privacy IN` + orders `position`+`createdAt` (`:143-152`). The ONLY `story_highlights` index declared is `(authorUid ASC, createdAt DESC)` (`firestore.indexes.json:356-368`) — **wrong field** (`authorUid`; code stores/queries `userId`, see `story_highlight_model.dart:179`) and **missing `position`/`privacy`** → expect `FAILED_PRECONDITION needs index`.
- **VERIFIED — rules OK for the live paths.** `firestore.rules:868-912` `users/{userId}/story_highlights/{highlightId}`: read=`canReadStoryHighlight` (`:35-47` owner/authPublic/followers), create=`isOwner && data.userId==userId`, update=`isOwner || isRecordingStoryHighlightView`, delete=`isOwner`; `views/{viewerUid}` `:884-910` matches `recordView` transaction repo `:248-275`. `story_highlight_categories` `:916-920` `isOwner`. Top-level `/story_highlights/{highlightId}` block `:2582-2594` is **unused** (no code writes top-level).
- **DEAD + would-be-broken:** `incrementViewCount` (cubit `:225`→service `:99`→repo `:231-243`) never called (viewer uses `recordView` `story_highlight_viewer_screen.dart:438`); it targets `users/{_currentUserId}/…` (`:235`) = viewer's own doc → would be denied for a foreign highlight.
- **Duplicate editors / dead alias:** `/highlights/:highlightId/edit` (`app_router.dart:836-840`) builds `NewHighlightScreen(highlightId:)` but nothing navigates there; live edit uses `/story-highlights/edit?id=` (`:1766`). Two independent editors exist: `new_highlight_screen.dart` edit-mode and `story_highlights_screen.dart:437` `_HighlightEditor`.
- **Duplicate/dead model:** `class StoryHighlight` (`story_highlight_model.dart:393`) never instantiated; main screen defines its own local `StoryHighlight` (`story_highlights_main_screen.dart:12-24`).
- **Orphan entry:** no in-app `push/go('/highlights'|'/story-highlights/:userId'|'/category/')`; `crosscheck_showcase_screen.dart:268-277` lists fake labels rendering `NewHighlightScreen` (debug only). `StoryHighlightsPreview` (`story_highlight_viewer_screen.dart:727`) never used → **profile shows no highlights strip**.
- **Theme:** `new_highlight_screen.dart` hardcodes hex `0xFF7C3AED/0xFFEDE9FE/0xFF6B46C1/0xFF4B5563/0xFFF3F0FA` (`:122,150,249,331,430,603,615,672,704`). Viewer `Colors.black/white*` is intentional dark media overlay (`story_highlight_viewer_screen.dart:36,266,275`).
- **Quality:** controllers disposed (`new_highlight_screen.dart:48-51`, `story_highlights_screen.dart:474,1225,1413`, viewer `:156-160,579-582`); no Timer; mounted guards present; no hardcoded uid (uses `currentUser?.uid`).

## Verdict
Genuinely Firestore+Cloudinary-backed CRUD with correct, non-trivial security rules for `users/{uid}/story_highlights` + `views` — not mock/UI-only. But the module is **largely unreachable**: only `NewHighlightScreen` (from stories archive) is a live entry; main/per-user/category/viewer/edit screens are orphan or deep-link-only; profile highlights strip + 2 widgets + a duplicate model are dead. **Material risk = missing composite index** (verified: declared index uses non-existent `authorUid` field) → likely runtime failure. Secondary: dead `incrementViewCount` (would also violate rules), duplicate edit route/editor, hardcoded hex, cubit bypassed by the only reachable screen.
