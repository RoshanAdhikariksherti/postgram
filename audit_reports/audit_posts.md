# audit_posts.md — Posts module (READ-ONLY)

Barrel `screens/screens.dart` exports only **7 of 19** screens.

## Status table
| Screen | Route | Reachable | Status |
|---|---|---|---|
| CreatePostScreen | /create-post | Y | **COMPLETE** |
| CreatePostSheet | (modal) | Y | **COMPLETE** |
| AudienceSelectionScreen | /audience-selection | Y | **COMPLETE (picker)** |
| AddLocationScreen | /add-location | Y | **COMPLETE (picker)** |
| TagPeopleScreen | /tag-people | Y | **COMPLETE (picker)** |
| GifPickerScreen | /gif-picker | Y | **COMPLETE** |
| PublishingPostScreen | /publishing-post | Y | **COMPLETE** |
| PublishSuccessScreen | /publish-success | Y | **COMPLETE** |
| PostDetailScreen | /post/:postId | Y | **COMPLETE** |
| QuotePostScreen | /quote-post | Y | **COMPLETE** |
| RepostsScreen | /post/:postId/reposts | Y | **COMPLETE** |
| ScheduledPostsScreen | /scheduled-posts | Y | **COMPLETE** |
| CreatePostRichScreen | /create-post-rich | N | **DUPLICATE/ORPHAN** (alias) |
| MultipleImagesPickerScreen | /multiple-images | N | **ORPHAN route** (picker works) |
| SelectVideoScreen | /select-video | N | **ORPHAN route** (picker works) |
| PostDetailViewScreen | /post-detail-view | N | **ORPHAN route** (works) |
| PostMenuSheetScreen | /post-menu-sheet | N | **effectively orphan** (only from orphaned detail) |
| PostInsightsScreen | /post/:postId/insights | N | **ORPHAN route** (works) |
| SchedulePostScreen | /schedule-post | Y | **PARTIAL** (no write) |

## Key verified findings (file:line)
- **VERIFIED: CreatePostRichScreen is a dead alias** — `create_post_rich_screen.dart:12` returns `const CreatePostScreen()`. Route `/create-post-rich` only referenced by router + debug crosscheck.
- **VERIFIED: SchedulePostScreen does not write.** `schedule_post_screen.dart:247-248` literal comment: *"Here you would call your repository to save the scheduled post / For now, we'll just show a success message and navigate back"*; `:250-258` shows a SnackBar then pops with the value. The real `schedulePost` write lives in `create_post_screen.dart:549` / `post_repository.dart:851-880`. Preview engagement numbers hardcoded `'1.2K'/'148'/'32'/'2h ago'` (`:414,522,542,562`); timezone/reminder selections never persisted; audience labels (`Friends`/`Private`) don't match repo values (`close_friends`/`only_me`).
- **Post-type coverage:** image (`create_post_screen.dart:578` uploadMedia→mediaUrls), carousel (`post_detail_screen.dart:346` PageView), video (`post_repository.dart:114-130` uploadVideoBytes→videoUrl), poll (`post_repository.dart:200-208,264-267`), GIF (`create_post_screen.dart:262` URL in mediaUrls), schedule (`post_repository.dart:851-880`), quote (`quote_post_screen.dart:77` createPost(originalPostId)), repost (`post_repository.dart:436-509` transaction). **AUDIO is NOT a wired post type** — no audioUrl/voice field in `shared/models/post_model.dart`, composer exposes no audio action. → DOC-MISMATCH if docs claim audio posts.
- **Dead code:** `features/posts/models/post_model.dart` defines a legacy `Post` class unused by the write path (live model = `shared/models/post_model.dart` `PostModel`, imported at `post_repository.dart:17`). `features/posts/repositories/comment_repository.dart` is dead (never instantiated; live one is `features/comments/repositories/comment_repository.dart`) and targets a flat `comments` collection inconsistent with canonical `posts/{id}/comments`.
- **Leftover demo artifact:** `reposts_screen.dart:415` `if (post.content.contains('TheFuture.com'))` overlay.
- Rules/indexes OK: posts `firestore.rules:966-986` (canViewPost `:459-483`, counter-only update `:509-528`), reposts `:994-1000`, comments `:1006-1032`, scheduled_posts `:2698-2710`. Composite indexes present.
- Design: widespread hardcoded hex in newer crosscheck-matched screens — `create_post_sheet.dart:115,128,166,183`, `select_video_screen.dart:20-22`, `publishing_post_screen.dart`, `quote_post_screen.dart`, `post_detail_screen.dart:24-27`, `post_menu_sheet_screen.dart` (heavy dark palette + fake bottom-nav chrome). RepostsScreen is the cleanest (tokens).
- Quality: controllers disposed + mounted guards across composer/detail; `publishing_post_screen.dart:99` uses `Timer.periodic` to fake progress on the onboarding-showcase path only (not production publish).

## Verdict
The posts write/read/engagement pipeline is genuinely Firestore+Cloudinary-backed for image/carousel/video/poll/GIF/schedule/quote/repost. Defects are structural hygiene: 1 dead alias screen, 7 orphan routes, 2 dead files, 1 PARTIAL non-writing schedule screen, hardcoded colors, and audio-posts claim not implemented.
