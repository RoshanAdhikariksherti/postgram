# Post and Composer UIUX Audit

Updated: 2026-12-01

## Result

All 19 listed routes/files have a screen or sheet UI. The UIUX reference images were inspected and compared with the corresponding source. The clearest visual gap was Tag People; its layout now includes the post preview, quick-add people, selected people, suggestions and a pinned search field. The Create Post composer now includes the formatting toolbar shown in the composer reference.

This was a source/reference review, not a device screenshot comparison. Exact pixel parity across device sizes remains unverified.

## Screen status

| # | Screen / route | Reference | UI status and notes |
|---|---|---|---|
| 1 | CreatePostScreen — `/create-post` | `a (32).jpeg`, `a (86).png` | Present. Main composer layout and actions are implemented; added the missing formatting toolbar. |
| 2 | CreatePostRichScreen — `/create-post-rich` | `a (86).png` | Present as an intentional alias of CreatePostScreen, so it shares the same UI and behavior. |
| 3 | CreatePostSheet — `showCreatePostSheet()` | Composer sheet variant | Present as a modal composer with draft save and route actions. It is a function, not a GoRouter route. |
| 4 | PostDetailScreen — `/post/:postId` | `a (98).png` | Present with real post data and comment actions. |
| 5 | PostDetailViewScreen — `/post-detail-view` | `a (96).png` | Present with expanded post details, comments and suggested profiles. |
| 6 | PostInsightsScreen — `/post/:postId/insights` | Insights dashboard references | Present with post counters and analytics visuals. |
| 7 | PostMenuSheetScreen — `/post-menu-sheet` | `a (99).png` | Reference preview UI is present. It uses sample content; real post menus are handled by `PostMenuBottomSheet`. |
| 8 | PublishSuccessScreen — `/publish-success` | `a (80).png` | Present with the success state and post preview/actions. |
| 9 | PublishingPostScreen — `/publishing-post` | `a (90).png` | Reference progress UI is present; progress and file details are simulated. |
| 10 | QuotePostScreen — `/quote-post` | `a (94).png` | Present with quote composer, original post and discussion. |
| 11 | RepostsScreen — `/reposts` | `a (95).png` | Present with repost list and user actions. |
| 12 | SchedulePostScreen — `/schedule-post`, `/schedule-post-preview` | `a (89).png` | Present with post preview, date/time, audience and schedule controls. |
| 13 | ScheduledPostsScreen — `/scheduled-posts` | `a (91).png` | Present with scheduled post management and calendar/list UI. |
| 14 | SelectVideoScreen — `/select-video` | `a (84).png` | Reference gallery layout is present, but its thumbnails/count are demo data. The composer has a separate real system video picker. |
| 15 | MultipleImagesPickerScreen — `/multiple-images` | `a (79).png` | Present with system gallery selection, preview, reorder and continue UI. |
| 16 | GifPickerScreen — `/gif-picker` | `a (81).png` | Present with search, featured/trending, category, recent and suggestion sections; selected GIF URL returns to composer. |
| 17 | TagPeopleScreen — `/tag-people` | `a (87).png` | Updated to the reference layout while retaining live Firestore search and selected profile return. The selected post image is shown when available. |
| 18 | AddLocationScreen — `/add-location` | `a (105).png` | Present with location search, nearby/recent places, map card and confirmation. |
| 19 | AudienceSelectionScreen — `/audience-selection` | `a (41).jpeg` | Present with Public, Followers, Close Friends and Only Me choices. |

## Known limits

- The post-menu route is a visual preview; the app's real post menu is a separate widget.
- Publishing progress is simulated, and Select Video's displayed gallery is sample data. These are functional/data gaps, not missing screen layouts.
- Bold, italic and underline controls currently affect the composer text field; the post model stores caption text as plain text, so those styles are not preserved after publishing.
- The images use a shared bottom navigation design. No bottom navigation component or styling was changed in this pass.

## Verification

- `dart format` completed for the modified screen/router files.
- Targeted analysis found no compile errors in the changed screens. Existing analyzer warnings remain in the router and some screens.
- `flutter build web` succeeded. Flutter reported a WebAssembly dry-run compatibility warning from third-party `socket_io_common`; the normal web build completed.
- No automated tests or device-level screenshot comparison were run.
