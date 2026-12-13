# Postgram Current Work Status

Updated: 2026-12-07

## Current feed and media update (2026-12-07)

- The home feed error came from a missing live Firestore composite index on
  `posts(audience ASC, createdAt DESC)`. The repository already defined it;
  indexes are now deployed to `postgram-51dc3`. Firestore may need time to
  finish building new indexes before a refresh succeeds.
- New app uploads for posts, reels, stories, profiles, chat, voice notes,
  groups, channels, collections, marketplace and the Media Library go directly
  to Cloudinary. Cloudflare R2 and Firebase Storage upload fallbacks have been
  removed. Existing R2 URLs remain readable through the legacy CDN rewrite.
- The Firebase Storage SDK is not a project dependency, the emulator is
  disabled, and `storage.rules` is no longer deployed by `firebase.json`.

## Completed in this UI improvement batch

- Help Center search, category navigation, FAQ and guide actions are wired. The support chat writes private support tickets to Firestore. Report attachments are not uploaded.
- Account information reads the signed-in Firebase user/profile. Account deletion/deactivation and connected-app management are explicitly unavailable instead of showing fake success.
- Security settings report only capabilities backed by the current client/server flow. Passkeys and security scans remain unavailable; 2FA status now comes from its owner-scoped record.
- Profile Settings routes mention/tag controls to Privacy, copies the signed-in user's profile link, and describes identity verification as unavailable.
- Cover Editor loads the signed-in user's existing cover, accepts a gallery photo or mobile camera capture, uploads owned cover images directly to Cloudinary, saves the resulting URL to the profile, and removes the profile reference plus its owned Cloudinary object when admin credentials are available. Fake title/crop/grid controls were removed because those values are not stored by the profile model.
- Story text editor has text undo/redo, pen drawing and clear, text effect/background controls, and routes for sticker, music and GIF selection.
- Community Rules no longer shows an unverified update date or a nonfunctional Edit button. The screen identifies its content as general guidance and explains that community-specific rules are not loaded.
- Fixed the missing feed-repository barrel export and nullable author UID passed to like/repost notifications; removed unused transaction reads.
- Following screen now uses the authenticated UID, guards against stale route data, shows other users' lists read-only, loads the owner profile, shows real mutual follower counts, sorts by follow date, and paginates with an explicit Load more action. Empty/error/search states are distinct, and search can be cleared.
- Following management can toggle feed mutes and social-notification mutes. Feed providers refresh after a mute change; in-app notifications and the FCM Cloud Function honor the notification mute preference. Added owner-only Firestore rules for that preference.
- Profile screen was rebuilt against the owner-profile reference (`UIUX/a (77).png`): compact cover with profile actions, overlapping editable avatar, aligned stats, profile details and actions, and Posts/Replies/Media/Likes tabs. The cover and profile details scroll while the tabs stay pinned. Website links open externally. Bottom navigation was left untouched.

## Verification

- Latest targeted analysis of `lib/features/profiles/screens/profile_screen.dart`: no issues found.
- Earlier batch analysis: `flutter analyze --no-pub` reported 0 errors, 112 warnings and 1,690 info notices; targeted analysis of the earlier changed files reported 0 errors and 0 warnings.
- `node --check functions/index.js`: passed.
- Latest web release build and Android debug APK build completed successfully. The earlier WebAssembly dry-run warning came from third-party `socket_io_common`; final web build skipped that dry run and succeeded.
- Signaling server TypeScript build completed successfully.
- Firestore and Storage emulators started with the updated rules and exited without a rules compile error. No authenticated allow/deny scenarios were run.
- Automated tests and device-to-device call checks were not run in this batch.

## Two-factor authentication batch (2026-12-01)

### Completed in source

- Replaced the fake SHA-derived TOTP check and SMS/email/demo success paths with authenticated Cloud Functions callable endpoints for TOTP setup, verification, lockout, one-time backup-code use, backup-code regeneration, and disable.
- Backup codes are generated with 64 bits of randomness, hashed server-side, and returned as plaintext once. Client read/write access to the hash collection is denied; the owner-visible document stores only the remaining count.
- Setup and sensitive management actions require a valid authenticator code. The manage screen follows the supplied `UIUX/b (39).png` sections, shows SMS/email and recovery as unavailable, and does not present saved hashes as usable backup codes.
- The setup flow renders the actual `otpauth://` payload as an on-device QR and copies the real manual setup key to the clipboard. Added `qr_flutter` for local widget-based QR rendering.
- Changed community detail from downloading the full community collection to listening to only its selected document.

### Verification

- Flutter web release build: passed after the 2FA and QR UI changes.
- Firestore emulator: loaded current rules successfully; no signed-in allow/deny scenarios were run.
- `node --check functions/index.js` and `firestore.indexes.json` JSON parsing: passed.
- Targeted 2FA analysis had no compile errors; it reports existing style/deprecation infos. Automated tests were not run.

### Still required for 2FA production use

- Cloud Functions and Firestore rules/indexes are source changes only and have not been deployed. Deploy the functions and rules together, then verify callable behavior with authenticated staging users.
- Existing legacy 2FA documents may have used the old fake TOTP algorithm. Confirm/migrate those accounts before enforcing 2FA; SMS/email delivery, self-service recovery, remembered-device enrollment, and actual login enforcement remain unimplemented.
- Compare all four 2FA screens with their references on devices; this pass visually checked the dashboard reference only.

## Calls, Messaging and Rules batch (2026-12-01)

### Completed

- Added owner/participant scoped Firestore rules for private collections, sessions, call history, 2FA records, key exchanges, disappearing messages, voice notes, live streams, reels, reel likes/saves/views/comments, and comment likes. Group invitations are now restricted to group members and their invitees.
- Added Storage coverage for voice notes, stories, reels, channels, communities, groups, and story highlights. Upload rules validate owner/participant, media type and size; delete rules no longer depend on a non-null upload request.
- Routed the ten formerly orphaned voice-note, reel, story-highlight, blocked-profile and full-screen viewer screens. Static routes are ordered before matching dynamic routes.
- Wired incoming and active one-to-one call screens to authenticated Socket.IO signaling and WebRTC. Group calls use authenticated peer-mesh signaling and currently cap at eight participants; the server permits mesh join when its SFU router is unavailable.
- Wired chat voice notes and disappearing-message timers to Firestore, added expiry fields and server cleanup for expired message/voice-note documents and media.
- Channel settings hub and channel detail editing now load/save channel fields. Community setting toggles and call preferences persist under Firestore. Noise/echo preferences are applied when opening one-to-one and group calls.
- Kept bottom navigation unchanged.

### Still partial / not verified

- Call setup is compile-checked, not proven in a live two-device call. Deployment needs a reachable `SIGNALING_URL`, Firebase Admin credentials, and TURN configuration for networks where STUN alone cannot connect.
- Group calls use peer-to-peer mesh, not the Mediasoup SFU media transports. Eight participants is the current upper limit.
- Call privacy/auto-answer preferences and community approval/posting preferences are saved, but are not yet enforced by signaling, join, invite or posting flows. Several channel/community settings sub-screens still use static or placeholder actions.
- 2FA recovery, SMS/email delivery, remembered-device enrollment, and login enforcement remain TODO; callable functions are not deployed and existing legacy 2FA records need migration review.
- Rules were compiled by the emulators but not exercised with signed-in test users or staging data. Storage download URLs are bearer-token URLs, so URL distribution still matters for private media.

## Community detail and settings follow-up (2026-12-01)

### Completed in source

- Community settings now load the selected community and its Firestore preferences instead of showing placeholder name, description, category, language, privacy, and member count. Owners/moderators can edit the stored name, description, topics, and privacy.
- Community setting updates merge only recognized nested fields, preserving other settings. Member approval is consumed by the join-request flow. Duplicate invitation toggles and nonfunctional moderation/danger actions were removed; leaving requires confirmation and owners cannot orphan a community by leaving.
- Community detail no longer invents a pinned welcome announcement or a username from the community name. Feed, Popular, Media, and Announcements show explicit unavailable states until those community content backends exist.
- Community role counts now use the selected community's actual owner/moderator/member IDs and link to the member manager; unsupported custom roles are stated as unavailable. Discovery categories, counts, and most-joined communities are read from public community documents, and topic cards open a real filtered list. The community list now reflects joined/requested membership instead of showing fake “Joined” success.
- Requesters may read their own join-request state under Firestore rules; the join-request list avoids duplicate user-profile reads and disables repeated approve/decline taps while a request is being resolved.
- Community member search now uses stored usernames and profile images, debounces queries, filters existing members, and writes selected member UIDs through the community repository. The owner/moderator-only Firestore rule is the final authority for that write.

### Verification and remaining

- Flutter web release build passed after these changes. Targeted community analysis reported 0 errors and 0 warnings, plus 18 info notices (mostly style suggestions; async-context/style notices also remain in the member list).
- Community friend invitations and call invitation signaling still need end-to-end flows; the call-invite route currently only returns selected IDs. Post/media/poll enforcement, moderation queues, and safe community deletion remain unimplemented. Private-community direct document reads are not yet restricted in the Firestore rules. Compare the changed screens on device widths against x (39), x (46), x (54), x (58), and x (59) before claiming visual completion.

## Notification preference behavior audit (2026-12-01)

- The preference screen already loads/saves the signed-in user's Firestore `notification_preferences` record, and Cloud Functions honor push opt-outs for likes, comments, reposts, new followers, mentions, and direct messages.
- Community, email, calls/live switches and sound were persisted without delivery handlers. The screen now identifies these as saved preferences only instead of promising delivery behavior.
- Quiet hours are now enforced server-side for message and supported social pushes, using the saved daily times and device UTC offset (including windows that cross midnight). Email/community/call/live delivery and sound selection remain unimplemented. No notification delivery integration test was run.

## Privacy and content preference persistence (2026-12-01)

- Privacy, content preferences, and blocked terms now load/save in separate owner-scoped Firestore preference documents. Loading/error/retry states are explicit; seeded sample blocked terms and fake “saved” actions were removed.
- The profile privacy controls and feed/content filters are stored preferences only. They are not yet enforced consistently by profile visibility, follow requests, messages, mentions, tags, stories, feed ranking, search, or content rendering.
- Targeted analysis of the privacy settings file reported no errors or warnings and 3 style infos. Web release build passed. Signed-in Firestore read/write behavior was not exercised against an emulator account.

## Session management follow-up (2026-12-01)

- Sign-in from email/password, Google, Apple, phone OTP, guest, and restored Firebase auth state writes one owner-scoped record per app installation. Normal sign-out marks that local installation record ended. Random install IDs are stored in SharedPreferences; Firebase access/refresh tokens are no longer serialized or displayed. A successful sign-in also removes legacy token fields from owner records whose `userId` matches.
- Fixed device trust updates targeting the selected record, active/expired filters, and the previous revoke bug that deleted expiry and could make a record look active. Ended records now store `revokedAt`; current-session lookup is installation-scoped so one device cannot mark another device's record as the local current session.
- Session detail now receives the selected Firestore model via GoRouter `extra`; device rename writes to the owner's record. Settings no longer show non-persisted switches or fake clear/reset success; expired-record cleanup deletes only matching Firestore records.
- Checked UIUX references `UIUX/b (33).png` (device list) and `UIUX/a (50).jpeg` (expired-session screen). The device list is partially aligned; the expired screen/custom inactivity timeout are not implemented.
- Remote record ending does not revoke a remote Firebase Auth token. Device names are platform labels, IP/location is unavailable, and records on uninstalled/offline devices may remain stale. Legacy records not yet touched by a successful sign-in can still contain credentials; rules prevent new credential-bearing writes and allow old fields only when unchanged.
- Targeted analyzer: 0 errors, 0 warnings, 25 info notices. `flutter build web --release --no-wasm-dry-run` passed. A standard web build also passed earlier with a WebAssembly dry-run incompatibility reported in third-party `socket_io_common`. No signed-in Firestore/emulator flow or multi-device sign-out was exercised.

## Collections follow-up (2026-12-01)

- Checked `UIUX/x (35).png`. Removed hard-coded collection cards, item counts, shared users and repeated sample post photos. Owner collections now stream from Firestore into an image-cover grid with actual saved-post counts and the private lock marker.
- Collection detail watches the chosen collection ID and its saved post IDs, resolves those IDs to real posts, opens post detail, and lets the owner remove an item. Add Saved Posts selects from actual bookmark documents and updates the collection.
- New/edit form now loads stored fields, picks and uploads a cover image to an owner-scoped Storage path, creates/updates collection docs and confirms real delete. Bookmark screen's Collections tab shows those same owner records.
- Shared Collections now reads the signed-in user's `sharedWith` collection-group query and the user's own collections, with All / Shared With Me / Shared By Me tabs and live name filtering. Owners can search usernames, grant/remove view-only access (limit 100); invited users can read collection data and cover storage, leave the collection, and cannot edit posts or collection metadata.
- Firestore rules limit owner updates and allow a collaborator to remove only their own UID. Storage rules grant invited members read access to cover files while uploads/deletes remain owner-only. Existing Firebase download URLs are bearer links; a recipient can copy a cover URL, and removing access does not revoke a previously copied URL.
- Firestore/Storage emulator `emulators:exec --only firestore,storage` loaded the rules successfully; targeted analysis reported no issues, and `flutter build web --release --no-wasm-dry-run` passed after the share UI changes. No signed-in allow/deny or user-to-user sharing scenario was executed, and the share action does not send a push notification.
- References `UIUX/x (30).png`, `x (35).png`, and `x (22).png` informed the list/detail work. Device screenshot comparison remains; form references x (43)/(66) and bookmark-to-collection end-to-end account testing remain.

## Reels feed and access follow-up (2026-12-01)

- Reviewed `UIUX/a (29).png` and `a (30).png`. Replaced the former legacy Reels mock route with a compatibility wrapper around the Firestore feed; the feed now fills the available page area with video and keeps the existing app navigation untouched.
- Fixed Following to read the actual `users/{uid}/following` documents. Followee IDs are queried in Firestore-supported chunks, merged by creation time, and paged with a document cursor. For You and Following now load viewer-specific likes/saves; Firestore indexes were added for these queries.
- The feed video controller now changes with the active reel, handles rapid page changes, retries media failures, and avoids force-unwrapping missing creator profiles. The detail screen plays the selected video, shows live saved/liked state, loads comments and related reels, and submits reports to `reports`.
- New reel media paths include owner and reel IDs. Firestore and Storage rules allow only the owner to read private reels; public reels remain readable to signed-in users. The composer exposes Everyone/Only me and persists audience. Tag selection and location return values are stored with the reel. The second Share Reel button now publishes instead of silently closing.
- Removed the camera screen's sample location, timer, gallery thumbnail, flip behavior and dead effect controls. It now opens the real system camera video picker or gallery. Cross-post, scheduled publishing, close-friends/follower audience, external sharing, audio preview, and hidden view counts are unavailable and labeled as such.
- Targeted analyzer for changed Reels source reported no issues. Firestore/Storage emulator loaded current rules, `firestore.indexes.json` parsed, and `flutter build web --release --no-wasm-dry-run` passed. No signed-in allow/deny, upload, multi-user follow feed, native camera, or live media playback flow was tested.
- This is a partial UIUX match: no device screenshot comparison was run. Previously stored Firebase download URLs may remain bearer links; a copied URL cannot be invalidated by changing a Firestore rule. New uploads now go to Cloudinary. Chunking the Following feed is functional but its read cost at large follow counts has not been measured.

## Media screens and moderation follow-up (2026-12-01)

- Reviewed `UIUX/x (52).png` (Media Library), `x (78).png` (Upload Manager), `x (19).png` (Storage Management), `x (1).png` (Moderation Center), and `a (73).png` (Avatar Lightbox). Replaced fixed media totals, repeated sample images, fake upload rows, hard-coded quota/breakdown numbers, and fake report names with Cloudinary/Firestore data.
- Media Library scans the signed-in user's owned Cloudinary assets under `user_media`, posts, reels, stories, highlights, avatar, cover, and collection folders. It supports image/video filters, filename search, date ordering, selection, upload, and Firestore-backed albums. Deletion is restricted to standalone `user_media/{uid}` uploads so existing post/reel/story/avatar references are not broken.
- Upload Manager shows the current app-session Cloudinary upload queue with progress, retry, and completed items. Uploads cannot be paused or cancelled by the client; the queue and local file handles do not survive restart. The picker reads each selected item into memory before upload, so very large videos may consume substantial device memory.
- Storage Management totals bytes from discoverable Cloudinary media and can review/delete standalone library videos at least 50 MB. Device cache, offline downloads, duplicate detection, and draft cleanup are not measured here.
- Moderation Center shows each signed-in user's own reports. Accounts with the Firebase custom claim `admin: true` can load the latest 100 reports and change only report status/reviewer fields (`pending`, `under_review`, `resolved`, `dismissed`) under Firestore rules. Admin claim provisioning is external to this code; pending-post, join-request, restricted-member queues and community-health stats lack a backend source. No signed-in admin/user report flow was exercised.
- Avatar Lightbox now takes profile display values and image URL from route `extra`, opens from another user's profile photo, supports zoom and copies the image link. Own-profile photo tap remains the edit action. Device photo saving remains explicitly unavailable. Media Viewer now plays video, pages the supplied media list, zooms images/video, and uses callbacks for like/save.
- Targeted analysis of the seven changed Dart files reported no issues. The Firestore emulator loaded the updated rules; the emulator printed a Java deprecated-Unsafe runtime warning but exited successfully. The final `flutter build web --release --no-wasm-dry-run` passed after profile-photo tap integration (49.2s). No device screenshot comparison, native gallery upload, actual multi-user data access, or admin-token validation was done.
- `UIUX_SCREEN_AUDIT.md` records each screen and its remaining limitations. The app bottom navigation was not changed.

## Remaining work

### UI and product behavior

- Map every UIUX reference to its actual route/state and compare device screenshots. This has not been completed across the whole app.
- Privacy, content and blocked-word controls now persist to owner-scoped Firestore documents; enforcement across consuming screens and queries remains incomplete. Collections have direct UID-based, read-only collaborator access, but no share notification, public link, signed-in sharing verification, or revocation of copied Storage download URLs.
- Community setting toggles now load/save; only member approval is currently enforced by join. Invite/post/media/poll policies, community moderation queues, community feed, and several channel settings pages remain static or disconnected.
- Support report submission has no online endpoint. Identity verification, passkeys/security scanning, connected apps, and destructive account lifecycle actions are unavailable in this build.
- Other feature screens still contain unfinished actions (for example some story/editor controls, message forwarding, and group/community/channel availability). Each needs either a real end-to-end implementation or an explicit unavailable state. Reels still lack the options listed in the Reels follow-up section.

### Backend and release readiness

- Exercise Firestore/Storage allow/deny behavior and signaling authorization against emulator/staging accounts before production use.
- Verify privacy and media access behavior with Firebase Emulator/staging accounts; successful builds do not prove live permissions, calls or cleanup jobs.
- Deploy and exercise the 2FA callable functions, strict Firestore rules, and composite backup-code indexes together; no live/staging 2FA flow was verified.
- Resolve the 112 analyzer warnings, prioritizing unused code and potentially unsafe/deprecated API usage; the 1,698 info notices are largely style/deprecation guidance.
- Add and run the project’s automated test suite when requested, then validate target platforms and responsive layouts on devices/browsers.

## Status meaning

“Completed” here means implemented and compile-checked for the listed scope. It does not mean production backend verification or full visual parity with every UIUX reference.

## Profile, settings, support and live-screen follow-up (2026-12-01)

### Implemented in source

- Visually checked and used `UIUX/a (61).png`, `a (92).png`, `a (3).png`, and `a (4).png` for Profile Settings, Add Link, Live Summary, and Invite Guests. The profile gear and `a (61)` showcase now open `/profile-settings`; the page keeps its existing bottom navigation.
- Profile website links now load from and write to the signed-in user's profile, have live URL-preview loading, and support edit/remove. The duplicate under `features/links` is now a compatibility wrapper around the same persisted screen.
- Blocked Accounts now reads the signed-in user's `users/{uid}/blocks` records, resolves real profiles, supports unblock, and opens a dynamic blocked profile. Added owner-only block rules for the nested repository path.
- Appearance, accessibility, data-usage, language/region, translation, and login-alert preferences now load/save owner-scoped Firestore preference documents. Explanatory text identifies controls that are only saved or previewed and are not enforced app-wide.
- Removed invented mobile/Wi-Fi usage totals. `/settings/storage` now routes to the Cloudinary media inventory instead of a mock GB counter. Login Activity and Trusted Devices routes now use the real session manager; remote Firebase Auth token revocation remains unavailable.
- Connected Apps now shows an accurate empty state rather than sample services. Account lifecycle buttons remain disabled because Auth-only deletion would leave profile/content data behind and no safe deactivation/deletion backend exists.
- Report a Problem writes a private `support_tickets` record. No screenshot upload is implemented. Added owner/admin Firestore access rules and a live My Reports status view. The chat remains an on-device assistant; there is no deployed human support/admin queue UI yet.
- Live Guest Invites now load followed profiles, write host-owned Firestore invite records, create an in-app notification, and support FCM route/preferences in source. Live Summary now reads the ended live stream, duration, final viewer count and chat count; Go Live opens it when a stream ends.

### Still partial or requires deployment

- Guest invitations open the live stream but do not join a co-host seat. Peak/cumulative/unique viewers, follower delta, likes, gifts, and replay recording are not captured, so the summary labels these as untracked/unavailable.
- Accent/density/chat background/accessibility/data preferences are stored, but most are not applied globally. Language selection does not localize the app, and translation preferences have no translation provider.
- Security login alerts are saved but no sign-in alert is sent. Passkeys, automated security scan, third-party OAuth, account deactivation/deletion, legal document hosting, and agent-based support remain unavailable.
- Privacy/content/blocked-word settings persist, but their enforcement is still incomplete in feed, search, messaging, tags, stories, and profile discovery.
- Exact reference screenshots for the other settings pages were not mapped in the repository; only the four named references above were visually checked in this pass. No bottom-navigation changes were made.
- Firestore/Storage rules and Cloud Functions were edited but not deployed. Both rules emulators started; the Storage rules runtime printed Java Unsafe deprecation warnings, and no signed-in rule allow/deny cases were exercised. `node --check functions/index.js` passed. Targeted `flutter analyze` on the changed screen/router files reported no errors or warnings and 97 style/info notices. No automated test suite was run.

## Full UIUX image inventory and Story Highlights pass (2026-12-01)

- Visually inspected all 280 files in `UIUX/` using 14 labeled contact sheets. The 29 same-basename PNG/JPEG pairs are different image content, not duplicate formats. Generated `UIUX_IMAGE_SCREEN_CROSSCHECK.md` with a row for every image plus the current screen-class backlog.
- The catalog is not a claim of full UI completion: the tracker has 229 screen rows, 163 still need exact route/reference/data-flow review, and 154 image files have no exact feature/screen mapping in the existing feature map. The app was not launched for per-screen screenshot comparison.
- Story Highlights list taps now open the routed story viewer. It loads the persisted `storyIds`, plays image/video stories, pages by swipe/tap, marks active story views and records a unique highlight view. Rules limit public/follower reads and require an authenticated per-view marker alongside the aggregate counter increment.
- Added a real edit route for existing highlights. It loads the owner's active/archived stories, saves selection and order, supports cover selection, and retains existing covers unless changed. The management list now persists highlight reorder and delete actions.
- Verification: targeted `flutter analyze` reported 37 info-level notices and no errors/warnings; it exits non-zero because of those notices. `firebase emulators:exec --only firestore` loaded the rules, but signed-in allow/deny cases were not run. `flutter build web --no-pub` succeeded; its Wasm dry run reported a third-party `socket_io_common` interoperability warning. No automated test suite was run, and no bottom navigation was changed.

## Question Sticker editor and response flow (2026-12-01)

- Cross-checked `UIUX/a (36).png` against `QuestionStickerScreen`. The image now has an exact Stories mapping in `UIUX_IMAGE_SCREEN_CROSSCHECK.md`.
- Replaced the fixed remote café preview and placeholder undo/redo with selected-media preview, validated prompt editing, working history, color/shape/alignment/style previews, and a result returned to Create Story.
- Create Story previews and persists the sticker config. Story viewers can send a private answer; the story owner sees responses in Story Insights.
- Response writes check the story audience and response documents are readable only by their sender and story owner. Top-level story documents remain readable to any signed-in user because the active-story feed is currently an unconstrained cross-author query; fixing that needs audience-constrained feed queries. Emulator loaded `firestore.rules`, but signed-in allow/deny scenarios have not been exercised.
- Targeted analyzer reported 15 info-level notices and no errors/warnings. `flutter build web --no-pub` succeeded after these edits; its Wasm dry run still reports the third-party `socket_io_common` interop lint. Device screenshot parity remains unverified; no automated test suite was run and bottom navigation was not changed.

## Story Archive reference follow-up (2026-12-01)

- Cross-checked `UIUX/a (33).png`. The archive already streams owner data and supports photo/video filters, date selection, deletion and copying the selected media link.
- Added a month date picker and a See All toggle. Creating a highlight from an archived story now preselects that exact archived story in the highlight editor and returns a success message.
- Video archive cards show an explicit video placeholder because no poster thumbnail is stored. The reference's like/comment counts are also omitted because the story backend does not store those metrics.
- Targeted analyzer and web build completed as reported above. Screenshot parity on a device and signed-in Firestore allow/deny cases remain unverified.

## Story Viewers reference follow-up (2026-12-01)

- Cross-checked `UIUX/a (35).png` and mapped it to `/stories/viewers`.
- Added an active filter sheet for All, Following, and Not following based on the signed-in viewer's actual follow records. Search filters resolved profiles, and tapping a viewer opens their profile.
- The screenshot's total repeat views, likes, replies, and Follow back action are not represented as live metrics/actions because the current story backend does not store these events and the existing follow write path is blocked by profile-write rules. The screen shows unique viewers and follow state only.
- Targeted analyzer reported 15 info-level notices and no errors/warnings. `flutter build web --no-pub` succeeded in 179.2 seconds; its Wasm dry run flagged `socket_io_common` from a third-party dependency. No device screenshot comparison, signed-in rules scenarios, or automated test suite was run.
