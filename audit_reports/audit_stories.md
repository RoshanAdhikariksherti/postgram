# audit_stories.md — Stories module (READ-ONLY)

Barrel `stories.dart:13-17` exports only 5 screens. Highlights & Close-friends are SEPARATE modules.

## Status table
| Screen | Route | Reachable | Status |
|---|---|---|---|
| StoriesScreen (viewer) | /stories | Y | **COMPLETE** |
| StoriesScreen (alias) | /stories/view | N | **DOC-MISMATCH (dead alias)** |
| CreateStoryScreen | /stories/create | Y | **COMPLETE** |
| StoryArchiveScreen | /stories/archive | Y | **COMPLETE** |
| StoryInsightsScreen | /stories/insights | Y | **COMPLETE** |
| StoryViewersScreen | /stories/viewers | Y | **COMPLETE** |
| StoryAudienceScreen | /stories/audience | Y | **COMPLETE** |
| QuestionStickerScreen | /stories/question-sticker | Y | **COMPLETE (returns value)** |
| StoriesDiscoveryScreen | /stories/discovery | showcase-only | **ORPHAN (real data)** |
| NewStoryScreen | /stories/new | showcase-only | **ORPHAN (redundant)** |
| StoryTextEditorScreen | /story/text-editor | showcase-only | **ORPHAN (real)** |
| StickerPickerScreen | /story/stickers | showcase-only | **ORPHAN / UI-ONLY list** |
| StoriesFeedScreen | /stories-feed | showcase-only (public route) | **ORPHAN / DEMO (real data)** |

## Key verified findings (file:line)
- **Real primary path:** Home rail (`home_story_rail.dart:57,78`) → `openStoryViewer` (`story_navigation.dart:7`) → StoriesScreen `/stories` → CreateStoryScreen `/stories/create` (`create_story_screen.dart:362` uploadStory → `stories_repository.dart:108-174` bytes→Cloudinary + `stories/{id}` doc, `expiresAt = now+24h`) → live `streamActiveStories` audience buckets `:557-752` → `markStoryAsViewed` transaction `:96` → question responses subcollection → archive `streamArchivedStories:119` with client expiry sweep + reshare/delete `:578/:646`.
- Viewer: watches `activeStoriesProvider` `stories_screen.dart:113`, `.when` loading/error/empty `:126-153`, retry invalidate `:150`; reply via chat repo `:272`, question `:403`, share `:346`. Hero media `:594`. Controllers disposed `:574-583`.
- StoryAudienceScreen writes `users/{uid}.storyAudience/storyAudienceUids` `:124-130`; close-friends edit links `/close-friends` `:417`.
- **Rules/indexes OK:** `match /stories/{storyId}` `firestore.rules:2110-2194` (canViewStory `:2118`, owner create, metadata-limited update, viewer append `:2134`, question_responses ≤500); close-friends enforced via `exists(users/{author}/closeFriends/{uid})` `:433-437,:475-479`; `story_archive` owner-only `:2200-2217`; indexes `firestore.indexes.json:370-438`.
- **Parallel orphan cluster (real but not in shipped nav):** StoriesFeedScreen (`/stories-feed`, a **public** route `app_router.dart:325`) + NewStoryScreen → StoryTextEditorScreen → StickerPickerScreen + StoriesDiscoveryScreen are only launched from the debug `crosscheck_showcase_screen.dart:725`. StoriesFeedScreen and StoriesScreen are near-**duplicates** (two independent viewers); NewStoryScreen is a **redundant** composer (CreateStoryScreen already picks media). `/stories/view` is a dead alias to StoriesScreen.
- StickerPickerScreen `_allStickers` is a static in-memory list `:40-53` returning a Map `:70` (acceptable for a picker; no backend sticker store).
- Design deviation: StoryViewersScreen hardcodes hex `:25-27`. StoryInsightsScreen documents that shares/likes/reach are NOT tracked (`:10-12,:198-203`) — honest, not mock.
- No mock/TODO/dummy/empty-handler in module.

## Verdict
Core stories pipeline is real and production-grade (upload, 24h expiry, audience/close-friends gating, viewers, questions, archive). The defect is a **duplicate/parallel showcase cluster** (StoriesFeedScreen + NewStory/TextEditor/StickerPicker/Discovery) that is functionally real but unreachable in the shipped app → orphan/demo surfaces to reconcile, plus 1 dead alias route.
