# UIUX image-to-screen cross-check and implementation backlog

Updated: 2026-12-01

## Audit result

- UIUX/ has **280 reference files**: 250 PNG and 30 JPEG. Prefix counts: a 114, b 88, x 78.
- There are 29 same-basename PNG/JPEG pairs. Their bytes differ, so these are **different reference screens**, not duplicate formats. The remaining JPEG is a (57).jpeg.
- All 280 files were visually scanned in 14 labeled contact sheets under .artifacts/uiux_contact_sheets/. This confirms what each reference image looks like; it does **not** mean every image has been matched to the running app.
- The prior screen tracker lists 229 screen rows (its header says 224 declarations at its earlier baseline): 159 still say Pending exact route/reference/data-flow review after the six story-highlight rows and four Stories rows were reclassified with current code notes. Other rows contain partial/implementation notes and should not be treated as fully verified.
- The audit's feature reference map explicitly associates 128 files with feature groups. The other 152 files do not yet have an exact image-to-feature/screen mapping in the tracker.
- The existing showcase source has 82 ScreenInfo entries. It covers some a references only; its route/title is not assumed to describe a same-basename JPEG because those paired files are visually different.
- FLUTTER_UI_CROSSCHECK_REPORT.md describes an older 114-file crosscheck/ subset, not all current 280 UIUX/ files. Its DONE labels are historical claims and are not used as a full-set completion proof.

## What is implemented vs what remains

**Implemented in source, but not all are fully verified against all references:** saved/bookmark flows, main post/reel/story flows, profiles, notifications/preferences, settings slices, live invite/summary, sessions, 2FA, media/storage, collections, voice notes and call signaling have implementation notes in the existing audit/status files. Each has the limits recorded below or in the screen inventory.

**Implemented during this pass:** Story Highlights opens the routed viewer from both list surfaces; the viewer loads stored story IDs, plays image/video media, supports paging, and records unique views. The edit route now updates selected stories, their order, title and cover from Firestore; the management list can reorder highlights.

**Also implemented during this pass:** Question Sticker Editor matches `UIUX/a (36).png`, previews the selected story media, provides working undo/redo and live styling controls, returns a validated sticker config to the composer, persists it with the story, accepts private viewer responses and displays them in owner Insights. Response writes check the story audience and response reads are limited to the sender and story owner. Top-level story documents remain readable to any signed-in account because the current active-story feed uses an unconstrained cross-author query; audience-based story-read enforcement still needs a query redesign. Responsive device comparison and signed-in allow/deny scenarios remain pending.

**Story Archive follow-up:** `UIUX/a (33).png` matches the existing live calendar/filter/archive grid and delete flow. Added month selection, a real See All month bypass and passed the selected archived story into the highlight picker, including expired archived items. Like/comment counts in the reference are not shown because those story metrics are not stored.

**Story Viewers follow-up:** `UIUX/a (35).png` is now mapped to `/stories/viewers`. The page filters real viewer profiles by search and follow state, links to each profile, and reads follow state from the signed-in viewer's actual follow records. Total repeated views, likes and replies are not stored, so the screen shows unique viewers only.

**Still unverified / backlog:** exact route and backend review for the 160 pending screen rows; reference-to-route association for 152 images; visual comparison for all partial feature groups; functionality gaps noted in the audit map such as community feed/announcement enforcement, reel effects/audio/share, creator analytics/monetization, story-audience read enforcement, session remote sign-out, settings enforcement, call-device verification, and live co-host/replay metrics.

## Reference-to-screen inventory (all 280 files)

Status labels: Mapped candidate means a feature row mentions this file; Showcase label means an a PNG title/route exists in source; Extension collision means a paired file is visually different so the showcase mapping is unsafe; Unmapped means no exact feature row or safe showcase mapping exists.

| Reference image | Candidate feature | Showcase title / route | Cross-check state |
|---|---|---|---|
| `UIUX/a (1).jpeg` | `—` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (1).png` | `—` | User Profile View / /user-profile-view | Showcase label; current route/data flow still needs verification |
| `UIUX/a (2).png` | `—` | Saved Bookmarks / /bookmarks | Showcase label; current route/data flow still needs verification |
| `UIUX/a (3).png` | `live` | Live Stream Summary / /live-summary | Showcase label; current route/data flow still needs verification |
| `UIUX/a (4).png` | `live` | Invite Guests to Live / /live-invite-guests | Showcase label; current route/data flow still needs verification |
| `UIUX/a (5).png` | `—` | Live Stream Viewer / /live-stream-viewer | Showcase label; current route/data flow still needs verification |
| `UIUX/a (23).png` | `—` | Live Stream Send Gift / /live-stream-viewer | Showcase label; current route/data flow still needs verification |
| `UIUX/a (24).png` | `—` | Live Streams Discovery / /live-streams | Showcase label; current route/data flow still needs verification |
| `UIUX/a (25).png` | `—` | Edit Cover Frame / /edit-cover | Showcase label; current route/data flow still needs verification |
| `UIUX/a (26).png` | `audio_library` | Audio Library / /audio-library | Showcase label; current route/data flow still needs verification |
| `UIUX/a (27).png` | `editor` | Video Editor Timeline / /video-editor | Showcase label; current route/data flow still needs verification |
| `UIUX/a (28).png` | `—` | Create Post with Music / /create-post | Showcase label; current route/data flow still needs verification |
| `UIUX/a (29).jpeg` | `—` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (29).png` | `reels` | Reel Fullscreen Viewer / /reel-viewer | Showcase label; current route/data flow still needs verification |
| `UIUX/a (30).jpeg` | `—` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (30).png` | `reels` | Reels Feed / /reels-feed | Showcase label; current route/data flow still needs verification |
| `UIUX/a (31).jpeg` | `—` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (31).png` | `story_highlights` | New Highlight Picker / /new-highlight | Showcase label; current route/data flow still needs verification |
| `UIUX/a (32).jpeg` | `—` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (32).png` | `story_highlights` | Story Highlights / /story-highlights | Showcase label; current route/data flow still needs verification |
| `UIUX/a (33).jpeg` | `—` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (33).png` | `stories` | Story Archive / /stories/archive | Partial: calendar, filters, See All, archive delete and selected-story highlight are data-backed; likes/comments not tracked; device comparison pending |
| `UIUX/a (34).jpeg` | `—` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (34).png` | `creator` | Story Insights / /stories/insights | Partial: real story viewer count, audience and Q&A responses; impressions/reach/reply analytics are not stored; device comparison pending |
| `UIUX/a (35).jpeg` | `—` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (35).png` | `stories` | Story Viewers / /stories/viewers | Partial: real viewer profiles/search/follow-state filtering and profile links; repeated views/likes/replies not tracked; device comparison pending |
| `UIUX/a (36).jpeg` | `—` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (36).png` | `stories` | Question Sticker Editor / /stories/question-sticker | Matched to reference; editor returns styling to composer and saves Q&A with response flow; device comparison pending |
| `UIUX/a (37).jpeg` | `onboarding` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (37).png` | `stories` | Story Audience / /story-audience | Showcase label; current route/data flow still needs verification |
| `UIUX/a (38).jpeg` | `—` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (38).png` | `—` | Poll Editor / /poll-editor | Showcase label; current route/data flow still needs verification |
| `UIUX/a (39).jpeg` | `—` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (39).png` | `—` | Add Music Picker / /audio-library | Showcase label; current route/data flow still needs verification |
| `UIUX/a (40).jpeg` | `—` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (40).png` | `—` | Trending Topic Detail / /topic-detail | Showcase label; current route/data flow still needs verification |
| `UIUX/a (41).jpeg` | `stories` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (41).png` | `—` | Explore Photos & Videos / /discover | Showcase label; current route/data flow still needs verification |
| `UIUX/a (42).jpeg` | `explore` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (42).png` | `—` | Discover Categories / /discover-categories | Showcase label; current route/data flow still needs verification |
| `UIUX/a (43).jpeg` | `—` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (43).png` | `—` | Suggested for You / /suggested-for-you | Showcase label; current route/data flow still needs verification |
| `UIUX/a (44).jpeg` | `explore` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (44).png` | `—` | Popular Accounts / /popular-accounts | Showcase label; current route/data flow still needs verification |
| `UIUX/a (45).jpeg` | `—` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (45).png` | `—` | Trending Hashtags / /trending-hashtags | Showcase label; current route/data flow still needs verification |
| `UIUX/a (46).jpeg` | `—` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (46).png` | `—` | Trending Topics / /trending-topics | Showcase label; current route/data flow still needs verification |
| `UIUX/a (47).jpeg` | `onboarding` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (47).png` | `—` | Recent Searches / /recent-searches | Showcase label; current route/data flow still needs verification |
| `UIUX/a (48).jpeg` | `two_factor_auth` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (48).png` | `—` | Search Results Media / /search-results-media | Showcase label; current route/data flow still needs verification |
| `UIUX/a (49).jpeg` | `onboarding` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (49).png` | `—` | Hashtag Detail / /hashtag-detail | Showcase label; current route/data flow still needs verification |
| `UIUX/a (50).jpeg` | `sessions_management` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (50).png` | `—` | Search Results Posts / /search-results-posts | Showcase label; current route/data flow still needs verification |
| `UIUX/a (51).jpeg` | `—` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (51).png` | `—` | Account Setup / /account-setup | Showcase label; current route/data flow still needs verification |
| `UIUX/a (52).jpeg` | `—` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (52).png` | `—` | Login Screen / /login | Showcase label; current route/data flow still needs verification |
| `UIUX/a (53).jpeg` | `onboarding` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (53).png` | `onboarding` | Onboarding 3 / /onboarding/3 | Showcase label; current route/data flow still needs verification |
| `UIUX/a (54).jpeg` | `onboarding` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (54).png` | `onboarding` | Onboarding 2 / /onboarding/2 | Showcase label; current route/data flow still needs verification |
| `UIUX/a (55).jpeg` | `onboarding` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (55).png` | `onboarding` | Onboarding 1 / /onboarding | Showcase label; current route/data flow still needs verification |
| `UIUX/a (56).jpeg` | `onboarding` | — | Extension collision; image needs its own screen mapping |
| `UIUX/a (56).png` | `onboarding` | Welcome Screen / /welcome | Showcase label; current route/data flow still needs verification |
| `UIUX/a (57).jpeg` | `onboarding` | Splash Screen / / | Showcase label; current route/data flow still needs verification |
| `UIUX/a (61).png` | `profile` | Profile Settings / /profile-settings | Showcase label; current route/data flow still needs verification |
| `UIUX/a (62).png` | `—` | Close Friends List / /close-friends | Showcase label; current route/data flow still needs verification |
| `UIUX/a (63).png` | `—` | Mutual Followers / /mutual-followers | Showcase label; current route/data flow still needs verification |
| `UIUX/a (64).png` | `—` | Suggested for You / /suggested-for-you | Showcase label; current route/data flow still needs verification |
| `UIUX/a (65).png` | `—` | Follow Requests / /follow-requests | Showcase label; current route/data flow still needs verification |
| `UIUX/a (66).png` | `—` | Following List / /following | Showcase label; current route/data flow still needs verification |
| `UIUX/a (67).png` | `—` | Followers List / /followers | Showcase label; current route/data flow still needs verification |
| `UIUX/a (68).png` | `profiles` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/a (69).png` | `profiles` | Profile Replies & Likes / /profile-replies | Showcase label; current route/data flow still needs verification |
| `UIUX/a (70).png` | `profiles` | Profile Replies / /profile-replies | Showcase label; current route/data flow still needs verification |
| `UIUX/a (71).png` | `profiles` | User Profile View / /user-profile-view | Showcase label; current route/data flow still needs verification |
| `UIUX/a (72).png` | `profiles` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/a (73).png` | `profiles` | Avatar Lightbox / /avatar-lightbox | Showcase label; current route/data flow still needs verification |
| `UIUX/a (74).png` | `profiles` | Edit Cover Photo / /edit-cover | Showcase label; current route/data flow still needs verification |
| `UIUX/a (75).png` | `profiles` | Edit Profile Photo / /edit-profile-photo | Showcase label; current route/data flow still needs verification |
| `UIUX/a (76).png` | `profiles` | Edit Profile Screen / /edit-profile | Showcase label; current route/data flow still needs verification |
| `UIUX/a (77).png` | `profiles` | Main Profile Screen / /profile | Showcase label; current route/data flow still needs verification |
| `UIUX/a (78).png` | `—` | Photo Editor / /photo-editor | Showcase label; current route/data flow still needs verification |
| `UIUX/a (79).png` | `—` | Multiple Images Picker / /multiple-images-picker | Showcase label; current route/data flow still needs verification |
| `UIUX/a (80).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/a (81).png` | `—` | GIF Picker Screen / /gif-picker | Showcase label; current route/data flow still needs verification |
| `UIUX/a (82).png` | `—` | Post Drafts / /drafts | Showcase label; current route/data flow still needs verification |
| `UIUX/a (83).png` | `—` | Video Editor / /video-editor | Showcase label; current route/data flow still needs verification |
| `UIUX/a (84).png` | `—` | Select Video / /select-video | Showcase label; current route/data flow still needs verification |
| `UIUX/a (85).png` | `—` | Create Poll / /create-poll | Showcase label; current route/data flow still needs verification |
| `UIUX/a (86).png` | `—` | Create Rich Post / /create-post-rich | Showcase label; current route/data flow still needs verification |
| `UIUX/a (87).png` | `—` | Tag People / /tag-people | Showcase label; current route/data flow still needs verification |
| `UIUX/a (88).png` | `—` | Stories Feed / /stories-feed | Showcase label; current route/data flow still needs verification |
| `UIUX/a (89).png` | `—` | Schedule Post / /schedule-post | Showcase label; current route/data flow still needs verification |
| `UIUX/a (90).png` | `—` | Publishing Post Progress / /publishing-post | Showcase label; current route/data flow still needs verification |
| `UIUX/a (91).png` | `—` | Scheduled Posts List / /scheduled-posts | Showcase label; current route/data flow still needs verification |
| `UIUX/a (92).png` | `links` | Add Link to Post / /add-link | Showcase label; current route/data flow still needs verification |
| `UIUX/a (93).png` | `—` | Saved Bookmarks / /bookmarks | Showcase label; current route/data flow still needs verification |
| `UIUX/a (94).png` | `—` | Quote Post / /quote-post | Showcase label; current route/data flow still needs verification |
| `UIUX/a (95).png` | `—` | Reposts List / /reposts | Showcase label; current route/data flow still needs verification |
| `UIUX/a (96).png` | `—` | Reply to Post / /reply-post | Showcase label; current route/data flow still needs verification |
| `UIUX/a (97).png` | `—` | Comments Dark Mode / /comments-dark | Showcase label; current route/data flow still needs verification |
| `UIUX/a (98).png` | `—` | Post Detail View / /post-detail-view | Showcase label; current route/data flow still needs verification |
| `UIUX/a (99).png` | `—` | Post Options Menu / /post-menu-sheet | Showcase label; current route/data flow still needs verification |
| `UIUX/a (100).png` | `—` | Feed Filters / /filter-feed | Showcase label; current route/data flow still needs verification |
| `UIUX/a (101).png` | `—` | Feed Preferences / /feed-preferences | Showcase label; current route/data flow still needs verification |
| `UIUX/a (102).png` | `—` | Recommended Feed / /recommended-feed | Showcase label; current route/data flow still needs verification |
| `UIUX/a (103).png` | `—` | Latest Feed & Audio / /latest-feed-audio | Showcase label; current route/data flow still needs verification |
| `UIUX/a (104).png` | `—` | Location-Tagged Feed / /location-tagged-feed | Showcase label; current route/data flow still needs verification |
| `UIUX/a (105).png` | `—` | Add Location / /add-location-picker | Showcase label; current route/data flow still needs verification |
| `UIUX/b (1).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (2).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (3).png` | `channels` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (4).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (5).png` | `channels` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (6).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (7).png` | `live` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (8).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (9).png` | `channels` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (10).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (11).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (12).png` | `channels` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (13).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (14).png` | `channels` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (15).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (16).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (17).png` | `channels` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (18).png` | `channels` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (19).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (20).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (21).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (22).png` | `reels` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (23).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (24).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (25).png` | `reels` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (26).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (27).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (28).png` | `settings` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (29).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (30).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (31).png` | `settings` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (32).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (33).png` | `settings` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (34).png` | `editor` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (35).png` | `channels` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (36).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (37).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (38).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (39).png` | `settings` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (40).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (41).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (42).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (43).png` | `reels` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (44).png` | `settings` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (45).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (46).png` | `reels` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (47).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (48).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (49).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (50).png` | `settings` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (51).png` | `settings` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (52).png` | `voice_notes` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (53).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (54).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (55).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (56).png` | `stories` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (57).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (58).png` | `settings` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (59).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (60).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (61).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (62).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (63).png` | `settings` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (64).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (65).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (66).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (67).png` | `settings` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (68).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (69).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (70).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (71).png` | `creator` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (72).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (73).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (74).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (75).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (76).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (77).png` | `channels` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (78).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (79).png` | `creator` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (80).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (81).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (82).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (83).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/b (84).png` | `channels` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (85).png` | `profiles` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (86).png` | `channels` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (87).png` | `settings` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/b (88).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (1).png` | `media` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (2).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (3).png` | `calls` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (4).png` | `notifications` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (5).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (6).png` | `calls` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (7).png` | `calls` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (8).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (9).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (10).png` | `calls` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (11).png` | `notifications` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (12).png` | `live` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (13).png` | `voice_notes` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (14).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (15).png` | `editor` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (16).png` | `notifications` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (17).png` | `notifications` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (18).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (19).png` | `media` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (20).png` | `groups` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (21).png` | `calls` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (22).png` | `market` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (23).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (24).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (25).png` | `calls` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (26).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (27).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (29).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (30).png` | `collections` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (31).png` | `creator` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (32).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (33).png` | `calls` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (34).png` | `calls` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (35).png` | `collections` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (36).png` | `notifications` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (37).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (38).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (39).png` | `communities` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (40).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (41).png` | `communities` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (42).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (43).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (44).png` | `calls` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (45).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (46).png` | `explore` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (47).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (48).png` | `live` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (49).png` | `groups` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (50).png` | `groups` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (51).png` | `groups` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (52).png` | `media` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (53).png` | `calls` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (54).png` | `communities` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (55).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (56).png` | `calls` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (57).png` | `calls` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (58).png` | `communities` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (59).png` | `communities` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (60).png` | `communities` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (61).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (62).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (63).png` | `calls` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (64).png` | `groups` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (65).png` | `groups` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (66).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (67).png` | `creator` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (68).png` | `communities` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (69).png` | `communities` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (70).png` | `communities` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (71).png` | `communities` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (72).png` | `editor` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (73).png` | `communities` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (74).png` | `communities` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (75).png` | `communities` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (76).png` | `calls` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (77).png` | `—` | — | Unmapped to a screen/route in current tracker |
| `UIUX/x (78).png` | `media` | — | Mapped candidate; exact screen/route validation pending |
| `UIUX/x (79).png` | `—` | — | Unmapped to a screen/route in current tracker |

## Screen inventory and remaining checks

Rows below are copied from the current screen tracker. Pending exact route/reference/data-flow review means the tracker has not checked all three; it is not proof that the screen is absent. A placeholder/static hint is a reason to inspect, not a completion judgment.

### audio_library — 1 screens/pages; 1 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `AudioLibraryScreen` | `lib/features/audio_library/screens/audio_library_screen.dart` | Name referenced | placeholder marker | Needs route/reference/data review |

### authentication — 10 screens/pages; 10 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `AccountSetupScreen` | `lib/features/authentication/screens/account_setup_screen.dart` | Name referenced | static data candidate | Needs route/reference/data review |
| `ChooseUsernameScreen` | `lib/features/authentication/screens/choose_username_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ForgotPasswordScreen` | `lib/features/authentication/screens/forgot_password_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `LoginScreen` | `lib/features/authentication/screens/login_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `PhoneAuthScreen` | `lib/features/authentication/screens/phone_auth_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `RegisterScreen` | `lib/features/authentication/screens/register_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ResetPasswordScreen` | `lib/features/authentication/screens/reset_password_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `SessionExpiredScreen` | `lib/features/authentication/screens/session_expired_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `SetupCompleteScreen` | `lib/features/authentication/screens/setup_complete_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `VerifyEmailScreen` | `lib/features/authentication/screens/verify_email_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

### bookmarks — 2 screens/pages; 2 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `BookmarksScreen` | `lib/features/bookmarks/screens/bookmarks_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `SavedGridScreen` | `lib/features/bookmarks/screens/saved_grid_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

### calls — 8 screens/pages; 8 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `IncomingCallScreen` | `lib/features/calls/screens/active_call_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ActiveCallScreen` | `lib/features/calls/screens/active_call_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `CallHistoryScreen` | `lib/features/calls/screens/call_history_screen.dart` | Name referenced | placeholder marker | Needs route/reference/data review |
| `CallParticipantsScreen` | `lib/features/calls/screens/call_participants_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `CallPermissionsScreen` | `lib/features/calls/screens/call_permissions_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `CallSettingsScreen` | `lib/features/calls/screens/call_settings_screen.dart` | Name referenced | placeholder marker | Needs route/reference/data review |
| `CallsHubScreen` | `lib/features/calls/screens/calls_hub_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `GroupCallScreen` | `lib/features/calls/screens/group_call_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

### channels — 21 screens/pages; 21 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `ChannelHomeScreen` | `lib/features/channels/screens/channel_home_screen.dart` | Name referenced | placeholder marker | Needs route/reference/data review |
| `ChannelMembersScreen` | `lib/features/channels/screens/channel_members_screens.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ChannelAdministratorsScreen` | `lib/features/channels/screens/channel_members_screens.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ChannelRolesScreen` | `lib/features/channels/screens/channel_members_screens.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ChannelPermissionsScreen` | `lib/features/channels/screens/channel_members_screens.dart` | Name referenced | not detected | Needs route/reference/data review |
| `BannedMembersScreen` | `lib/features/channels/screens/channel_members_screens.dart` | Name referenced | not detected | Needs route/reference/data review |
| `MutedMembersScreen` | `lib/features/channels/screens/channel_members_screens.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ChannelModerationQueueScreen` | `lib/features/channels/screens/channel_moderation_screens.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ChannelPinnedPostsScreen` | `lib/features/channels/screens/channel_moderation_screens.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ChannelScheduledPostsScreen` | `lib/features/channels/screens/channel_moderation_screens.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ChannelAnalyticsScreen` | `lib/features/channels/screens/channel_moderation_screens.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ChannelPostComposerScreen` | `lib/features/channels/screens/channel_post_composer_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ChannelSearchScreen` | `lib/features/channels/screens/channel_search_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ChannelSettingsHubScreen` | `lib/features/channels/screens/channel_settings_screens.dart` | Name referenced | not detected | Needs route/reference/data review |
| `EditChannelInformationScreen` | `lib/features/channels/screens/channel_settings_screens.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ChannelNotificationSettingsScreen` | `lib/features/channels/screens/channel_settings_screens.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ChannelRulesScreen` | `lib/features/channels/screens/channel_settings_screens.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ChannelInviteLinkScreen` | `lib/features/channels/screens/channel_settings_screens.dart` | Name referenced | not detected | Needs route/reference/data review |
| `InviteToChannelScreen` | `lib/features/channels/screens/channel_settings_screens.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ChannelsScreen` | `lib/features/channels/screens/channels_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `CreateChannelScreen` | `lib/features/channels/screens/create_channel_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

### collections — 6 screens/pages; 0 pending detailed cross-check

Recorded implementation/partial notes (not marked fully complete):
- `MyCollectionsScreen` — `lib/features/collections/screens/collections_screens.dart`: Owner-scoped stream, real counts, cover, private/shared marker, collaborator count; x (35) composition referenced, device screenshot comparison remains.
- `SharedCollectionsScreen` — `lib/features/collections/screens/collections_screens.dart`: All / Shared With Me / Shared By Me tabs, live shared/owner streams, username-independent collection-name filter, owner attribution and view-only badge. Signed-in multi-user verification remains.
- `CollectionShareScreen` — `lib/features/collections/screens/collections_screens.dart`: Username search; owners grant/remove up to 100 view-only collaborators. No push notification. Copied Firebase download URLs are not revocable by removing ACL.
- `CollectionDetailScreen` — `lib/features/collections/screens/collections_screens.dart`: Watches selected document and real saved posts; owner add/share/edit/remove, collaborator view-only and leave actions. x (22) referenced; device screenshot check remains.
- `CollectionFormScreen` — `lib/features/collections/screens/collections_screens.dart`: Create/edit/delete and image cover upload are wired; collections stay private except explicit collaborators. x (43)/(66) comparison pending.
- `CollectionSavedPostsScreen` — `lib/features/collections/screens/collections_screens.dart`: `/collections/add-items` selects saved bookmarks and updates collection post IDs; emulator rules loaded, signed-in allow/deny and device flow pending.

### comments — 3 screens/pages; 3 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `CommentsDarkScreen` | `lib/features/comments/screens/comments_dark_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `CommentsScreen` | `lib/features/comments/screens/comments_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ReplyPostScreen` | `lib/features/comments/screens/reply_post_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

### communities — 17 screens/pages; 10 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `CommunitiesScreen` | `lib/features/communities/screens/communities_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `GroupInvitationsScreen` | `lib/features/communities/screens/community_extra_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `InviteLinkScreen` | `lib/features/communities/screens/community_extra_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `PinnedMessagesScreen` | `lib/features/communities/screens/community_extra_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `GroupMediaScreen` | `lib/features/communities/screens/community_extra_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `AddMembersScreen` | `lib/features/communities/screens/community_extra_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `CommunityInvitationsScreen` | `lib/features/communities/screens/community_extra_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `CommunityActivityScreen` | `lib/features/communities/screens/community_extra_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `CommunityRulesScreen` | `lib/features/communities/screens/community_rules_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `CreateCommunityScreen` | `lib/features/communities/screens/create_community_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

Recorded implementation/partial notes (not marked fully complete):
- `CommunityDetailScreen` — `lib/features/communities/screens/community_detail_screen.dart`: Selected community, membership and join-request state stream from Firestore. Feed/media/announcements are explicitly unavailable; fabricated welcome announcement removed. Match against x (58).png/x (59).png remains partial.
- `JoinRequestsScreen` — `lib/features/communities/screens/community_extra_screens.dart`: Streams pending requests; owners/moderators approve or decline; the requester can read their own pending status; user profile fetch is cached per request.
- `CommunityRolesScreen` — `lib/features/communities/screens/community_extra_screens.dart`: Reads owner/moderator/member counts from the selected community, links to its member manager; custom roles and per-role permissions are not implemented.
- `DiscoverCommunitiesScreen` — `lib/features/communities/screens/community_extra_screens.dart`: Topic counts and most-joined list come from public community documents; topic cards filter the list; exact x (46).png screenshot comparison remains.
- `CommunitySettingsScreen` — `lib/features/communities/screens/community_settings_screens.dart`: Name, description, topics and privacy load/save; settings merge preserves other fields; member approval is consumed by join flow; leave is confirmed. Invite/post/media/poll enforcement and safe community deletion remain unavailable. Compare to x (39).png.
- `CommunityMembersScreen` — `lib/features/communities/screens/community_settings_screens.dart`: Member profiles stream from the community doc; role/remove actions use Firestore. Search/filter and selection are local.
- `AddMembersScreen` — `lib/features/communities/screens/community_extra_screens.dart`: Debounced username search uses stored profiles; community route adds selected UIDs through Firestore and rules require owner/moderator. Call invite route still only returns selected UIDs and is not connected to live call signaling.

### creator — 6 screens/pages; 6 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `CreatorStudioScreen` | `lib/features/creator/screens/creator_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `CreatorAnalyticsScreen` | `lib/features/creator/screens/creator_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `AudienceInsightsScreen` | `lib/features/creator/screens/creator_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `ContentPerformanceScreen` | `lib/features/creator/screens/creator_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `MonetizationScreen` | `lib/features/creator/screens/creator_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `PayoutSettingsScreen` | `lib/features/creator/screens/creator_screens.dart` | Name referenced | empty action | Needs route/reference/data review |

### discovery — 3 screens/pages; 3 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `FindPeopleScreen` | `lib/features/discovery/screens/find_people_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `PopularAccountsScreen` | `lib/features/discovery/screens/popular_accounts_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `SuggestedForYouScreen` | `lib/features/discovery/screens/suggested_for_you_screen.dart` | Name referenced | placeholder marker | Needs route/reference/data review |

### drafts — 1 screens/pages; 1 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `DraftsScreen` | `lib/features/drafts/screens/drafts_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

### editor — 2 screens/pages; 2 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `PhotoEditorScreen` | `lib/features/editor/screens/photo_editor_screen.dart` | No name reference | not detected | Needs route/reference/data review |
| `VideoEditorScreen` | `lib/features/editor/screens/video_editor_screen.dart` | No name reference | placeholder marker | Needs route/reference/data review |

### explore — 1 screens/pages; 1 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `DiscoverCategoriesScreen` | `lib/features/explore/screens/discover_categories_screen.dart` | No name reference | not detected | Needs route/reference/data review |

### feed — 3 screens/pages; 3 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `DiscoverScreen` | `lib/features/feed/screens/discover_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `FilterFeedScreen` | `lib/features/feed/screens/filter/filter_feed_screen.dart` | Name referenced | placeholder marker | Needs route/reference/data review |
| `LatestFeedScreen` | `lib/features/feed/screens/latest_feed_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

### followers — 4 screens/pages; 4 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `FollowRequestsScreen` | `lib/features/followers/screens/follow_requests_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `FollowersScreen` | `lib/features/followers/screens/followers_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `FollowingScreen` | `lib/features/followers/screens/following_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `MutualFollowersScreen` | `lib/features/followers/screens/mutual_followers_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

### groups — 13 screens/pages; 13 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `CreateGroupScreen` | `lib/features/groups/screens/create_group_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `GroupDetailScreen` | `lib/features/groups/screens/group_detail_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `GroupMediaScreen` | `lib/features/groups/screens/group_media_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `GroupPinnedMessagesScreen` | `lib/features/groups/screens/group_media_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `GroupInviteLinkScreen` | `lib/features/groups/screens/group_media_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `LeaveGroupScreen` | `lib/features/groups/screens/group_media_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `GroupMembersScreen` | `lib/features/groups/screens/group_members_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `GroupAdministratorsScreen` | `lib/features/groups/screens/group_members_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `GroupInvitationsScreen` | `lib/features/groups/screens/group_members_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `GroupSettingsScreen` | `lib/features/groups/screens/group_settings_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `EditGroupInformationScreen` | `lib/features/groups/screens/group_settings_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `GroupPermissionsScreen` | `lib/features/groups/screens/group_settings_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `GroupsScreen` | `lib/features/groups/screens/groups_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

### hashtags — 1 screens/pages; 1 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `HashtagDetailScreen` | `lib/features/hashtags/screens/hashtag_detail_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

### links — 1 screens/pages; 0 pending detailed cross-check

Recorded implementation/partial notes (not marked fully complete):
- `AddLinkScreen` — `lib/features/links/screens/add_link_screen.dart`: Removed the hardcoded preview implementation; legacy imports delegate to the Firestore-backed profile website screen. This is not a general post-attachment feature.

### live — 6 screens/pages; 4 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `GoLiveScreen` | `lib/features/live/screens/live_extra_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `LiveScheduleScreen` | `lib/features/live/screens/live_extra_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `LiveStreamViewerScreen` | `lib/features/live/screens/live_stream_viewer_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `LiveStreamsScreen` | `lib/features/live/screens/live_streams_screen.dart` | Name referenced | placeholder marker | Needs route/reference/data review |

Recorded implementation/partial notes (not marked fully complete):
- `LiveInviteGuestsScreen` — `lib/features/live/screens/live_invite_guests_screen.dart`: Uses real followed profiles, owner-scoped stream invite records, in-app notification and push routing. UI compared to `a (4).png`; invitations open the stream, but guest co-broadcast seating/acceptance is not implemented.
- `LiveSummaryScreen` — `lib/features/live/screens/live_summary_screen.dart`: `a (3).png` layout rebuilt from actual ended stream, viewer count at end, chat count and duration. Peak viewers, total unique viewers, new followers, likes, gifts and replay recording are not collected. Go Live now opens the summary after ending.

### market — 1 screens/pages; 1 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `MarketScreen` | `lib/features/market/screens/market_screen.dart` | Name referenced | static data candidate | Needs route/reference/data review |

### media — 6 screens/pages; 0 pending detailed cross-check

Recorded implementation/partial notes (not marked fully complete):
- `AvatarLightboxScreen` — `lib/features/media/screens/avatar_lightbox_screen.dart`: Reviewed `a (73).png`; no screenshot comparison
- `MediaLibraryScreen` — `lib/features/media/screens/media_admin_screens.dart`: Reviewed `x (52).png`; uploads use a new `user_media/{uid}` path; only standalone library uploads can be deleted here so referenced post/reel/story/avatar files are not broken; Storage inventory scans owner folders and can be costly for large libraries
- `UploadManagerScreen` — `lib/features/media/screens/media_admin_screens.dart`: Reviewed `x (78).png`; task history is memory/session scoped and is lost on app restart
- `StorageManagementScreen` — `lib/features/media/screens/media_admin_screens.dart`: Reviewed `x (19).png`; Firebase quota, device cache, downloads, duplicate detection and old-draft cleanup are unavailable
- `ModerationCenterScreen` — `lib/features/media/screens/media_admin_screens.dart`: Reviewed `x (1).png`; other pending-post/join-request/restricted-member queues and health metrics have no data source; admin claim provisioning and signed-in moderation flow remain unverified
- `MediaViewerScreen` — `lib/features/media/screens/media_viewer_screen.dart`: No screenshot comparison or live media playback check

### messaging — 3 screens/pages; 3 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `ChatDetailScreen` | `lib/features/messaging/screens/chat_detail_screen.dart` | Name referenced | placeholder marker | Needs route/reference/data review |
| `ChatListScreen` | `lib/features/messaging/screens/chat_list_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `NewChatScreen` | `lib/features/messaging/screens/new_chat_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

### notifications — 4 screens/pages; 3 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `NotificationsListScreen` | `lib/features/notifications/screens/notification_variants_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `NotificationDetailsScreen` | `lib/features/notifications/screens/notification_variants_screens.dart` | Name referenced | empty action | Needs route/reference/data review |
| `NotificationsScreen` | `lib/features/notifications/screens/notifications_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

Recorded implementation/partial notes (not marked fully complete):
- `NotificationPreferencesScreen` — `lib/features/notifications/screens/notification_variants_screens.dart`: Loads/saves owner preferences. Source Cloud Functions honor social/message push toggles and quiet hours; live invite pushes now honor the `Live Streams` preference. Community/email/call delivery and sound selection remain unconnected. Function deployment is pending.

### onboarding — 6 screens/pages; 6 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `CrosscheckShowcaseScreen` | `lib/features/onboarding/screens/crosscheck_showcase_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `OnboardingScreen` | `lib/features/onboarding/screens/onboarding_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `PermissionsScreen` | `lib/features/onboarding/screens/permissions_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `SelectInterestsScreen` | `lib/features/onboarding/screens/select_interests_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `SplashScreen` | `lib/features/onboarding/screens/splash_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `WelcomeScreen` | `lib/features/onboarding/screens/welcome_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

### polls — 3 screens/pages; 3 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `CreatePollScreen` | `lib/features/polls/screens/create_poll_screen.dart` | No name reference | placeholder marker | Needs route/reference/data review |
| `PollEditorScreen` | `lib/features/polls/screens/poll_editor_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `PollsScreen` | `lib/features/polls/screens/polls_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

### posts — 18 screens/pages; 18 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `AddLocationScreen` | `lib/features/posts/screens/add_location_screen.dart` | Name referenced | placeholder marker | Needs route/reference/data review |
| `AudienceSelectionScreen` | `lib/features/posts/screens/audience_selection_screen.dart` | Name referenced | static data candidate | Needs route/reference/data review |
| `CreatePostRichScreen` | `lib/features/posts/screens/create_post_rich_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `CreatePostScreen` | `lib/features/posts/screens/create_post_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `GifPickerScreen` | `lib/features/posts/screens/gif_picker_screen.dart` | Name referenced | placeholder marker | Needs route/reference/data review |
| `MultipleImagesPickerScreen` | `lib/features/posts/screens/multiple_images_picker_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `PostDetailScreen` | `lib/features/posts/screens/post_detail_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `PostDetailViewScreen` | `lib/features/posts/screens/post_detail_view_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `PostInsightsScreen` | `lib/features/posts/screens/post_insights_screen.dart` | Name referenced | placeholder marker | Needs route/reference/data review |
| `PostMenuSheetScreen` | `lib/features/posts/screens/post_menu_sheet_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `PublishSuccessScreen` | `lib/features/posts/screens/publish_success_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `PublishingPostScreen` | `lib/features/posts/screens/publishing_post_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `QuotePostScreen` | `lib/features/posts/screens/quote_post_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `RepostsScreen` | `lib/features/posts/screens/reposts_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `SchedulePostScreen` | `lib/features/posts/screens/schedule_post_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ScheduledPostsScreen` | `lib/features/posts/screens/scheduled_posts_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `SelectVideoScreen` | `lib/features/posts/screens/select_video_screen.dart` | Name referenced | placeholder marker | Needs route/reference/data review |
| `TagPeopleScreen` | `lib/features/posts/screens/tag_people_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

### profile — 2 screens/pages; 0 pending detailed cross-check

Recorded implementation/partial notes (not marked fully complete):
- `AddLinkScreen` — `lib/features/profile/screens/add_link_screen.dart`: Compared with `a (92).png`; loads/saves/removes the signed-in profile website and fetches URL metadata for the preview. This is a profile website link, not a post attachment.
- `ProfileSettingsScreen` — `lib/features/profile/screens/settings/profile_settings_screen.dart`: Compared with `a (61).png`; added the route and wired profile gear actions to this screen. Existing bottom navigation was left unchanged. Privacy enforcement and verification actions remain partial/unavailable.

### profiles — 10 screens/pages; 8 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `EditCoverScreen` | `lib/features/profiles/screens/edit_cover_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `EditProfilePhotoScreen` | `lib/features/profiles/screens/edit_profile_photo_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `EditProfileScreen` | `lib/features/profiles/screens/edit_profile_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `PinnedPostsScreen` | `lib/features/profiles/screens/pinned/pinned_posts_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ProfileMediaScreen` | `lib/features/profiles/screens/profile_media_screen.dart` | No name reference | not detected | Needs route/reference/data review |
| `ProfileRepliesScreen` | `lib/features/profiles/screens/profile_replies_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `ProfileScreen` | `lib/features/profiles/screens/profile_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `UserProfileViewScreen` | `lib/features/profiles/screens/user_profile_view_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

Recorded implementation/partial notes (not marked fully complete):
- `BlockedAccountsScreen` — `lib/features/profiles/screens/blocked_accounts_screen.dart`: Added owner-scoped list, real profile data, direct unblock, and detail navigation. Rules cover `users/{uid}/blocks/{blockedUid}`. Reference image was not mapped.
- `BlockedProfileScreen` — `lib/features/profiles/screens/blocked_profile_screen.dart`: Removed fake fallback profile; validates the signed-in user's block record and unblocks through `FollowRepository`. Reference image was not mapped.

### reels — 5 screens/pages; 0 pending detailed cross-check

Recorded implementation/partial notes (not marked fully complete):
- `ReelCameraScreen` — `lib/features/reels/screens/reel_camera_screen.dart`: Real gallery and device-camera video selection. No in-app preview, flip, effects, or recording timer.
- `ReelPublishScreen` — `lib/features/reels/screens/reel_publish_screen.dart`: Upload, public/Only me audience, comments/remix flags, selected people/location. Cross-post, scheduled publishing, topics UI, and hidden view-count option are explicitly unavailable.
- `ReelViewerScreen` — `lib/features/reels/screens/reel_viewer_screen.dart`: Real video player, author metadata, like/save state, comments, report writes, related reels. External share and audio preview are unavailable.
- `ReelsFeedScreen` — `lib/features/reels/screens/reels_feed_screen.dart`: Full-screen video layout, public trending/following feeds, all-followee chunk queries, cursor paging and per-user like/save state. a (30) referenced; no device screenshot comparison or live account-flow verification.
- `ReelsScreen` — `lib/features/reels/screens/reels_screen.dart`: Kept for older routes; delegates to `ReelsFeedScreen` instead of the former mock actions and fake bottom toolbar.

### search — 5 screens/pages; 5 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `RecentSearchesScreen` | `lib/features/search/screens/recent_searches_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `SearchHashtagsDarkScreen` | `lib/features/search/screens/search_hashtags_dark_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `SearchResultsMediaScreen` | `lib/features/search/screens/search_results_media_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `SearchResultsPostsScreen` | `lib/features/search/screens/search_results_posts_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `SearchScreen` | `lib/features/search/screens/search_screen.dart` | Name referenced | static data candidate | Needs route/reference/data review |

### sessions_management — 4 screens/pages; 0 pending detailed cross-check

Recorded implementation/partial notes (not marked fully complete):
- `SessionDetailScreen` — `lib/features/sessions_management/screens/session_detail_screen.dart`: GoRouter now passes the selected record; detail shows stored status and flags. IP/location and remote Firebase sign-out are unavailable; reference/device comparison pending.
- `SessionsListScreen` — `lib/features/sessions_management/screens/sessions_list_screen.dart`: Sign-in records are per-install and stream from Firestore; rename, details, filters and counts are data-derived. End Record changes metadata only; no remote Firebase sign-out. b (33) was reviewed but layout/actions are not yet a full match.
- `SessionsSettingsScreen` — `lib/features/sessions_management/screens/sessions_settings_screen.dart`: Removed local-only timeout/trusted-device/notification switches; explains unavailable enforcement. Expired-record cleanup calls Firestore. a (50) timeout screen is not implemented.
- `SessionsStatisticsScreen` — `lib/features/sessions_management/screens/sessions_statistics_screen.dart`: Counts derive from stored session records, not authoritative live Firebase Auth device state; reference/device comparison pending.

### settings — 23 screens/pages; 3 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `AccountSettingsScreen` | `lib/features/settings/screens/account_settings_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `FeedPreferencesScreen` | `lib/features/settings/screens/feed_preferences_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `SettingsScreen` | `lib/features/settings/screens/settings_screen.dart` | Name referenced | static data candidate | Needs route/reference/data review |

Recorded implementation/partial notes (not marked fully complete):
- `AccountInformationScreen` — `lib/features/settings/screens/account_screens.dart`: Shows real Firebase Auth and profile fields. Full layout/reference comparison remains pending.
- `AccountManagementScreen` — `lib/features/settings/screens/account_screens.dart`: Deactivation and full data deletion remain disabled; Auth-only deletion would leave user content behind. No safe lifecycle backend exists yet.
- `ConnectedAppsScreen` — `lib/features/settings/screens/account_screens.dart`: Removed sample Spotify/YouTube/Notion/Drive records. OAuth providers and revocation backend are not configured.
- `AppearanceThemeScreen` — `lib/features/settings/screens/appearance_settings_screens.dart`: Theme mode applies immediately; other appearance choices load/save per user and are labeled as not globally enforced. Reference not mapped.
- `AccessibilityScreen` — `lib/features/settings/screens/appearance_settings_screens.dart`: Choices load/save; size/bold affect only the preview, while global contrast/captions/motion/touch behavior is not connected. Reference not mapped.
- `DataUsageScreen` — `lib/features/settings/screens/data_storage_screens.dart`: Replaced invented mobile/Wi-Fi usage totals with an unavailable state; preferences persist but global media enforcement is incomplete. Reference not mapped.
- `StorageManagementScreen` — `lib/features/media/screens/media_admin_screens.dart`: Settings route now opens the real Storage-object inventory and delete flow. Device cache, OS downloads and Firebase quota are not measurable here. Reviewed `x (19).png`.
- `HelpCenterScreen` — `lib/features/settings/screens/help_support_screens.dart`: Search and FAQ navigation work locally; support content has no CMS source. Reference not mapped.
- `SupportChatScreen` — `lib/features/settings/screens/help_support_screens.dart`: Clearly identified as a local help assistant; it does not connect to an agent or persist conversation history.
- `ReportProblemScreen` — `lib/features/settings/screens/help_support_screens.dart`: Authenticated users can submit a private support ticket and screenshot; status is available in My Reports. No deployed human support/admin workflow has been verified.
- `SupportRequestsScreen` — `lib/features/settings/screens/help_support_screens.dart`: Shows submitted ticket status and admin response fields. Admin queue UI is not available yet.
- `AboutScreen` — `lib/features/settings/screens/help_support_screens.dart`: Version and website/help links work; legal document content remains unavailable. Reference not mapped.
- `LanguageRegionScreen` — `lib/features/settings/screens/language_settings_screens.dart`: Region, format and selected language load/save; app-wide localization is not wired. Reference not mapped.
- `TranslationPreferencesScreen` — `lib/features/settings/screens/language_settings_screens.dart`: Options load/save and language add/remove is functional; translation provider/engine is not connected. Reference not mapped.
- `PrivacySettingsScreen` — `lib/features/settings/screens/privacy_settings_screens.dart`: Loads/saves owner-scoped `privacy_preferences`; no longer uses “Nobody” account visibility. Profile/follow/message/mention/tag/story enforcement remains incomplete.
- `ContentPreferencesScreen` — `lib/features/settings/screens/privacy_settings_screens.dart`: Sensitive-content level, muted topics, media types and interests load/save; feed ranking/filtering does not yet apply every value.
- `BlockedWordsScreen` — `lib/features/settings/screens/privacy_settings_screens.dart`: Filter strength and user-entered terms load/save; seeded fake words and fake Add success removed. Feed/search filtering is not connected yet.
- `SecuritySettingsScreen` — `lib/features/settings/screens/security_settings_screens.dart`: Login-alert preference persists; delivery is not implemented. Password reset, TOTP settings and session routes work; passkeys/security scan remain unavailable. Reference not mapped.
- `LoginActivityScreen` — `lib/features/settings/screens/security_settings_screens.dart`: Replaced hardcoded sessions with signed-in installation records. Remote Firebase Auth revocation and geo/IP data remain unavailable.
- `TrustedDevicesScreen` — `lib/features/settings/screens/security_settings_screens.dart`: Replaced fake device cards with the session manager; session records do not prove authoritative Firebase Auth device inventory. `b (33).png` reviewed in prior pass; layout remains partial.

### stories — 13 screens/pages; 13 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `CreateStoryScreen` | `lib/features/stories/screens/create_story_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `NewStoryScreen` | `lib/features/stories/screens/new_story_screen.dart` | Name referenced | placeholder marker | Needs route/reference/data review |
| `QuestionStickerScreen` | `lib/features/stories/screens/question_sticker_screen.dart` | Route and a (36).png verified | placeholder marker removed | Partial: live media preview, undo/redo, styling controls, composer return and story persistence implemented; viewer responses and owner Insights wired; device and signed-in rule scenarios remain |
| `StoriesDiscoveryScreen` | `lib/features/stories/screens/stories_discovery_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `StoriesFeedScreen` | `lib/features/stories/screens/stories_feed_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `StoriesScreen` | `lib/features/stories/screens/stories_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `_StoryPage` | `lib/features/stories/screens/stories_screen.dart` | No name reference | not detected | Needs route/reference/data review |
| `StoryArchiveScreen` | `lib/features/stories/screens/story_archive_screen.dart` | Route and a (33).png verified | placeholder marker removed | Partial: live calendar/month selection, filters, See All, owner delete and selected archived-story highlight flow; story like/comment metrics and device comparison remain |
| `StoryAudienceScreen` | `lib/features/stories/screens/story_audience_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `StoryInsightsScreen` | `lib/features/stories/screens/story_insights_screen.dart` | Route and a (34).png verified | placeholder marker removed | Partial: real story viewer count, audience and Q&A responses; impressions/reach/reply analytics are not stored; device comparison pending |
| `StickerPickerScreen` | `lib/features/stories/screens/story_sticker_picker_screen.dart` | Name referenced | placeholder marker | Needs route/reference/data review |
| `StoryTextEditorScreen` | `lib/features/stories/screens/story_text_editor_screen.dart` | Name referenced | placeholder marker | Needs route/reference/data review |
| `StoryViewersScreen` | `lib/features/stories/screens/story_viewers_screen.dart` | Route and a (35).png verified | placeholder marker removed | Partial: real profile list, search, follow-state filter and profile links; total repeat views/likes/replies unavailable from current data; device comparison pending |

### story_highlights — 6 screens/pages; partial implementation, screenshot validation pending

- `NewHighlightScreen` — loads the signed-in user's active stories; selected IDs/title/cover persist; edit mode loads the owner's active and archived stories.
- `StoryHighlightViewerScreen` — routed viewer loads the stored storyIds, plays image/video, pages by swipe/tap, and tracks story and unique highlight views.
- `StoryHighlightCategoryScreen` — live category-filtered grid opens the routed viewer.
- `StoryHighlightsMainScreen` — Firestore-backed list cards open the viewer.
- `StoryHighlightsScreen` — profile list opens the viewer; create action uses the story picker and refreshes on return.
- `StoryHighlightsEditScreen` — owner list supports Firestore reorder/delete; tapping opens the dedicated edit flow.
- Reference checks `a (31).png`, `a (32).png`, `b (32).png`, `b (85).png`, device screenshots, and signed-in rules scenarios are still pending.

### trending — 3 screens/pages; 3 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `TopicDetailScreen` | `lib/features/trending/screens/topic_detail_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `TrendingHashtagsScreen` | `lib/features/trending/screens/trending_hashtags_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `TrendingTopicsScreen` | `lib/features/trending/screens/trending_topics_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

### two_factor_auth — 4 screens/pages; 0 pending detailed cross-check

Recorded implementation/partial notes (not marked fully complete):
- `TwoFactorBackupCodesScreen` — `lib/features/two_factor_auth/screens/two_factor_backup_codes_screen.dart`: One-time generated codes are passed to this screen; route/UI reference and save/copy behavior still need device review
- `TwoFactorManageScreen` — `lib/features/two_factor_auth/screens/two_factor_manage_screen.dart`: Updated to `UIUX/b (39).png`; owner counts/status load from Firestore; SMS/email/recovery marked unavailable; source callable deployment pending
- `TwoFactorSetupScreen` — `lib/features/two_factor_auth/screens/two_factor_setup_screen.dart`: Available method list limits setup to TOTP; source callable deployment and full reference comparison pending
- `TwoFactorVerifyScreen` — `lib/features/two_factor_auth/screens/two_factor_verify_screen.dart`: Actual local QR/manual secret and server verification wired; full reference/device review and deployment pending

### video_calling — 2 screens/pages; 2 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `NewCallScreen` | `lib/features/video_calling/screens/new_call_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `OneToOneCallScreen` | `lib/features/video_calling/screens/one_to_one_call_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

### voice_notes — 2 screens/pages; 2 pending detailed cross-check

| Screen/class | Source file | Router note | Code hint | Tracker state |
|---|---|---|---|---|
| `VoiceNotePlayerScreen` | `lib/features/voice_notes/screens/voice_note_player_screen.dart` | Name referenced | not detected | Needs route/reference/data review |
| `VoiceRecorderScreen` | `lib/features/voice_notes/screens/voice_recorder_screen.dart` | Name referenced | not detected | Needs route/reference/data review |

## First implementation item completed in this pass

- Story Highlights: a (31).png, a (32).png, b (32).png, and b (85).png. Both lists now open the routed viewer; it plays persisted storyIds (image or video), supports paging, marks active story views, and records one unique viewer per highlight. Edit mode reorders selected stories and changes the title/cover; the manager supports persisted reorder/delete.
- The final targeted analyzer scan reports 37 info-level issues and no errors or warnings. Firestore emulator loaded the updated rules. Signed-in allow/deny cases and app screenshot comparison were not run.

## Audit limits

- The contact sheets provide a first-pass visual inventory. Pixel-level comparison of 280 references needs a current app screenshot from every corresponding screen; those app screenshots were not captured in this pass.
- Current Firestore and Storage rules were not exhaustively emulator-tested in this cross-check. A source route or repository call alone does not prove production permissions, deployment, or provider integration.
- No screen is labeled fully complete in this report unless its exact reference, route, data path, loading/empty/error states, and access behavior have all been checked.
