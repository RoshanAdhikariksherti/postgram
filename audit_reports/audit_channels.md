# audit_channels.md — Channels module (READ-ONLY)

Backend real Firestore: top-level `channels` (`app_constants.dart:79`) + subcollections `members`, `posts`, `bans`, `reports`, `scheduled_posts`, `invites`, `invitations` (`channel_management.dart:10-13`). Separate collection from groups/communities. **No mock/decoy data** — grep clean for `Future.delayed`/dummy/sample/TODO.

## Status table
| Screen | file | route | reachable | status |
|---|---|---|---|---|
| ChannelsScreen | channels_screen.dart | /channels | Y (profile `:264`, shell `:93/160/548`, home `home_channels_section.dart:124`) | COMPLETE |
| CreateChannelScreen | create_channel_screen.dart | /channels/create | Y (`channels_screen.dart:39,131`) | COMPLETE |
| ChannelSearchScreen | channel_search_screen.dart | /channels/search | Y (`channels_screen.dart:34`) | COMPLETE |
| ChannelHomeScreen | channel_home_screen.dart | /channel/:channelId | Y (`channels_screen.dart:195`) | COMPLETE |
| ChannelPostComposerScreen | channel_post_composer_screen.dart | /channel/:channelId/compose | Y (home `:284,455`) | COMPLETE |
| ChannelSettingsHubScreen | channel_settings_screens.dart:30 | /channel/:channelId/settings | Y (home `:250`) | COMPLETE (hub) |
| EditChannelInformationScreen | channel_settings_screens.dart:338 | .../edit | Y (hub `:100`) | COMPLETE |
| ChannelNotificationSettingsScreen | channel_settings_screens.dart:796 | .../notifications | Y (hub `:156`) | COMPLETE |
| ChannelRulesScreen | channel_settings_screens.dart:994 | .../rules | Y (hub `:114`) | COMPLETE |
| ChannelInviteLinkScreen | channel_settings_screens.dart:1282 | .../invite-link | Y (hub `:107`) | COMPLETE |
| InviteToChannelScreen | channel_invite_screen.dart | .../invite | Y (hub `:212`) | COMPLETE |
| ChannelMembersScreen | channel_members_screens.dart:265 | .../members | Y (hub `:135`) | COMPLETE |
| ChannelAdministratorsScreen | channel_members_screens.dart:610 | .../administrators | Y (hub `:170`) | COMPLETE |
| ChannelRolesScreen | channel_members_screens.dart:750 | .../roles | Y (hub `:177`) | COMPLETE |
| ChannelPermissionsScreen | channel_members_screens.dart:883 | .../permissions | Y (hub `:142`) | **DECOY** (matrix unenforced) |
| BannedMembersScreen | channel_members_screens.dart:1107 | .../banned | Y (hub `:191`) | COMPLETE |
| MutedMembersScreen | channel_members_screens.dart:1340 | .../muted | Y (hub `:198`) | COMPLETE |
| ChannelModerationQueueScreen | channel_moderation_screens.dart:357 | .../moderation | Y (hub `:184`) | COMPLETE (real reports) |
| ChannelPinnedPostsScreen | channel_moderation_screens.dart:586 | .../pinned | Y (hub `:121`) | COMPLETE |
| ChannelScheduledPostsScreen | channel_moderation_screens.dart:844 | .../scheduled | Y (hub `:241`) | COMPLETE (no auto-publish trigger, see below) |
| ChannelAnalyticsScreen | channel_moderation_screens.dart:1209 | .../analytics | Y (hub `:219`) | COMPLETE (computed, not fabricated) |

All 21 routes registered + reachable via in-app nav; none orphan/deep-link.

## Key verified findings (file:line)
- **Analytics real, not fabricated.** `loadAnalytics` reads channel doc + `posts`, sums `viewsCount/likesCount/commentsCount`, computes engagement/top-posts (`channel_management.dart:492-556`); screen renders with empty/error/loading (`channel_moderation_screens.dart:1242-1295`).
- **Moderation reads real `reports`** (`streamReports` `channel_management.dart:223-236`; resolve `:239-262`).
- **VERIFIED — Permissions screen is a silent-success decoy.** `_save` persists `permissions.{role}` (`channel_management.dart:377-385`, screen `:968-975`) but **nothing consumes it**: rules never read `permissions`, and `publishChannelPost` only checks `adminUids` (`channel_repository.dart:174`). Toggling Publish/Pin/Manage has zero effect.
- **VERIFIED — Moderator role has no server enforcement (app↔rules mismatch).** `setMemberRole` writes member `role=moderator` + edits `adminUids` but never channel `moderatorUids` (`channel_management.dart:50-78`). Rules `isChannelStaff()` gates bans/reports/invites on `adminUids` OR `moderatorUids` (`firestore.rules:1800-1810`), and `moderatorUids` is **only ever written for communities** (grep: 18 hits, all in `community_model.dart`/communities screens/`community_repository.dart`; zero in channels). → a promoted moderator gets client `canModerate` UI (`channel_access.dart:35`) but every staff write is denied. NEEDS-RUNTIME-TEST.
- **VERIFIED — private channels readable by any-auth.** `firestore.rules:1708` channel doc, and `members`/`posts`/`scheduled_posts` (`:1760,1820,1934`) `allow read: if isAuthenticated()` → any signed-in user reads a private channel's roster/posts/metadata (client gates UI, data exposed).
- **Scheduled posts have no client auto-publish** — `schedulePost` writes (`channel_management.dart:1122`) but nothing publishes at `publishAt`; needs a backend worker (Spark-blocked). NEEDS-RUNTIME-TEST.
- **Quality solid** — controllers disposed (`channel_post_composer_screen.dart:45`, `channel_members_screens.dart:284/1123/1358`, `channel_invite_screen.dart:60`, `channel_moderation_screens.dart:1108`); pervasive `mounted`/`context.mounted`; null-safe model parsing (`channel_models.dart:111-126`). States centralized in `ChannelPage` (`channel_access.dart:93-168`). Theme `context.palette`/`Pk.*` tokens; only minor `Colors.white` on colored buttons (`channel_search_screen.dart:284,316`). Owner backfill uses a module-level guard set (`channel_access.dart:14,128-143`) — a throw before completion could stick an id (low risk).

## Rules / indexes review
`match /channels/{channelId}` (`firestore.rules:1706-1940`): create `ownerUid==uid && uid in adminUids` (`:1710-1714`); delete owner-only (`:1754`); update admin OR tightly-checked self subscribe (`:1716-1752`); `posts` create `publisherUid==uid && admin` (`:1762-1766`), update/delete admin (`:1768-1770`); `members` staff/self-limited (`:1832-1844`); bans/invites/invitations/reports staff-gated (`:1850-1928`) — structurally correct but staff relies on never-written `moderatorUids`. No denied-all / `if true`.
Indexes: ✅ pinned `isPinned+pinnedAt` on collectionGroup `posts` (`firestore.indexes.json:580-590`) matches `channel_management.dart:267-275`. ❌ **MISSING** collectionGroup `reports (status, createdAt)` for `streamReports` (`channel_management.dart:228-232`) → moderation queue read throws at runtime (shows error state). NEEDS-RUNTIME-TEST. Other queries single-field.

## Verdict
Functional, fully Firestore-backed, all 21 routes reachable, good hygiene, palette theming. Three real defects: (1) **Permissions decoy** (unenforced matrix), (2) **moderator enforcement gap** (`moderatorUids` never written for channels → staff writes denied), (3) **missing `reports` composite index** (moderation queue fails at runtime). Secondary: private channel docs/subcollections any-auth readable; scheduled auto-publish needs a backend worker. All runtime uncertainties = NEEDS-RUNTIME-TEST.
