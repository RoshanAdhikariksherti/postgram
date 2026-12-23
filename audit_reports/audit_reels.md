# audit_reels.md — Reels module (READ-ONLY)

## Status table
| Screen | Route | Reachable | Status |
|---|---|---|---|
| ReelsFeedScreen | /reels | Y | **COMPLETE** |
| ReelCameraScreen | /reels/camera | Y | **COMPLETE** |
| ReelPublishScreen | /reels/publish | Y | **COMPLETE** |
| ReelSoundScreen | /reels/sound/:soundId | Y | **COMPLETE** |
| ReelViewerScreen | /reels/:reelId | Y | **COMPLETE** |
| ReelsScreen | /reels/legacy | N | **DUPLICATE/ORPHAN (alias)** |
| FullScreenReelsViewer | /reels/fullscreen | N | **DUPLICATE/ORPHAN (alias)** |
| ReelPlayerWidget | (exported widget) | — | **ORPHAN + STUB** |
| ReelsCubit | — | — | **ORPHAN** (Riverpod used instead) |

## Key verified findings (file:line)
- **VERIFIED: ReelsScreen & FullScreenReelsViewer are dead aliases** — `reels_screen.dart:9` and `:17` both `return const ReelsFeedScreen()`. Routes `/reels/legacy`,`/reels/fullscreen` only referenced by router.
- **Real camera:** `reel_camera_screen.dart:167` CameraController.initialize, `:230` startVideoRecording, `:265` stopVideoRecording, `:266` ReelVideoFileService.makeLocalCopy; gallery fallback `:310`; sound pick `:337`; pushes `/reels/publish` `:355`. (Web has no camera build → gallery-only message `:141-149`.)
- **Real publish pipeline:** `reel_publish_screen.dart:124` ReelAudioMixerService.mixTrackIntoVideo (FFmpeg amix/volume, `reel_audio_mixer_service.dart:45-92`), `:292-294` reelServiceProvider.createReelFromFile → Cloudinary + Firestore (`reel_service.dart:62-123`), progress `:311`, prepend feed `:319-320`, `:324` go('/reels').
- Feed: `reelFeedProvider` → `getTrendingReels`/`getFollowingReels` Firestore (`reel_repository.dart:376,294`); **pagination works** (`reels_feed_screen.dart:895,988` call loadMore — unlike feed module); personalized For-You scorer `reel_providers.dart:39-93`; cursor `:164`.
- Actions wired: like `:1058`, save `:1075`, comment sheet `:1120`, share `:1638`, follow `:1169`, duet, report; viewer `reel_viewer_screen.dart:439/488/471/203`.
- Rules/indexes OK: reels + subcollections `firestore.rules:2894-3066`; indexes `firestore.indexes.json:216,256`.
- No mock/TODO/Future.delayed/dummy (only legit CachedNetworkImage placeholders).
- **ReelPlayerWidget is orphan+stub:** exported (`widgets.dart`) but live feed/viewer use their own inline players; widget still has empty `onPressed` at `reel_player_widget.dart:375,461`. **ReelsCubit** (`reels_cubit.dart:7`) unreferenced.
- Design: `context.palette` tokens throughout. Effects: custom heart-burst `:1525`, AnimatedScale `:1459` — no SkeletonShimmer/PressScale/HeroMedia. Quality: controllers disposed `:114-124`, mounted/requestId guards `:515,524`.

## Verdict
Reels is one of the most complete modules — real camera, FFmpeg audio mixing, Cloudinary upload, Firestore feed with working pagination and engagement writes. Defects are hygiene only: 2 dead alias screens, 1 orphan stub widget, 1 orphan cubit.
