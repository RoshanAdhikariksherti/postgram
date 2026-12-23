# audit_groups.md — Groups module (READ-ONLY)

Backend real Firestore: `groups`, `group_invitations`, `group_join_requests`, `groups/{id}/pinned_messages` (`app_constants.dart:78-80`); Cloudinary via `MediaStorageService` in `createGroup`/`updateGroupPhoto` (`group_repository.dart:56-65,195-203`). `groups` is a **separate collection** from `communities`/`channels`. No `Future.delayed`/mock arrays/TODO found.

## Status table
| Screen | file | route | reachable | status |
|---|---|---|---|---|
| GroupsScreen | groups_screen.dart:13 | /groups | Y (shell `responsive_shell.dart:100,172,547`; profile `:258`) | COMPLETE |
| CreateGroupScreen | create_group_screen.dart:15 | /groups/create | Y (`groups_screen.dart:51,107,142`) | COMPLETE |
| GroupDetailScreen | group_detail_screen.dart:24 | /groups/:groupId | Y (`groups_screen.dart:196,251`) | COMPLETE (minor: `_joinGroup` no error handling `:322-332`) |
| GroupMembersScreen | group_members_screens.dart:96 | /groups/:groupId/members | Y | COMPLETE |
| GroupAdministratorsScreen | group_members_screens.dart:616 | /groups/:groupId/administrators | Y | COMPLETE |
| GroupInviteMembersScreen | group_invite_members_screen.dart:41 | /groups/:groupId/invite-members | Y | COMPLETE |
| GroupJoinRequestsScreen | group_join_requests_screen.dart:25 | /groups/:groupId/join-requests | Y | COMPLETE |
| GroupSettingsScreen | group_settings_screens.dart:15 | /groups/:groupId/settings | Y | COMPLETE |
| EditGroupInformationScreen | group_settings_screens.dart:683 | /groups/:groupId/edit-info | Y | COMPLETE |
| GroupPermissionsScreen | group_settings_screens.dart:905 | /groups/:groupId/permissions | Y | COMPLETE |
| GroupMediaScreen (groups) | group_media_screens.dart:24 | /groups/:groupId/media | Y (`group_detail_screen.dart:269`) | PARTIAL (Shared-By decoy `:359-381`; "Files"==All `:116,322-357`) |
| GroupPinnedMessagesScreen | group_media_screens.dart:388 | /groups/:groupId/pinned | Y | COMPLETE |
| GroupInviteLinkScreen | group_media_screens.dart:590 | /groups/:groupId/invite | Y | COMPLETE |
| LeaveGroupScreen | group_media_screens.dart:874 | /groups/:groupId/leave | Y (`group_settings_screens.dart:302`) | COMPLETE |
| GroupInvitationsScreen (groups) | group_members_screens.dart:979 | /groups/invitations | **ORPHAN** (no push/go anywhere in lib) | ORPHAN + PARTIAL (Expired tab hardcoded empty `:1380-1390`; Sent badge hardcoded "Pending" `:1362`; accept/decline fire-and-forget `:1204-1232`) |
| GroupCallScreen | calls/group_call_screen.dart:19 | /groups/:groupId/call | Y | DUPLICATE-NAME (calls module, audited in audit_calls) |

## Key verified findings (file:line)
- **VERIFIED HIGH — any-auth read of private groups.** `firestore.rules:1489` `allow read: if isAuthenticated()` on `/groups/{groupId}` → every signed-in user can read any group doc, exposing `memberUids`, `adminUids`, `permissions`, and the **`inviteLink`** (`group_repository.dart:47,217-225`). Defeats the private/invite-only gate (invite code readable by anyone).
- **VERIFIED — accepting an invite to a Private group fails silently.** `acceptInvitation` self-joins via `addMember` (`group_repository.dart:315-325`), but the group update rule only allows a non-admin self-add when `isGroupJoinable` (`firestore.rules:1493-1509,532-538`); private groups are `joinPolicy='closed'` (`group_repository.dart:36`) → write denied. UI calls it without `await`/try/mounted (`group_members_screens.dart:1227-1232`) → invitation flips to `accepted` but membership never updates. NEEDS-RUNTIME-TEST.
- **VERIFIED — admin escalation / owner removal.** Update rule grants full write to anyone `in adminUids` (`firestore.rules:1495`); `promoteToAdmin`/`removeMember` (`group_repository.dart:100-122,80-91`) let one admin promote/demote/remove anyone incl. the **owner** (no owner-immutability in rules; only client `isOwner` checks `group_members_screens.dart:124,167`).
- **deleteGroup does not cascade** (`group_repository.dart:236-241`) → orphan `group_invitations`/`group_join_requests`/`groups/{id}/pinned_messages`.
- **Silent-success decoys** — `GroupMediaScreen._pickSharedBy` options only `Navigator.pop`, never filter (`group_media_screens.dart:359-381`); "Files" chip behaves identically to "All" (`:116,322-357`).
- **Duplicate class names** — `GroupInvitationsScreen` & `GroupMediaScreen` exist in both `groups/` and `communities/community_extra_screens.dart:97,819`; disambiguated by import prefixes in `app_router.dart` (`:120-123` vs unprefixed `:1249,1297,1302`). Not a routing bug, maintenance hazard.
- **Theme** — heavy hardcoded hex (`group_media_screens.dart:39,190,373,948`; `group_members_screens.dart:150,479,1004,1057,1062,1358`; `group_settings_screens.dart:28,564,599`); `GroupInvitationsScreen` light-only literals (`Colors.white`, `0xFF0F172A`, `0xFFE2E8F0` `:1004,1057,1062`) → won't adapt to dark. **No effects** (only `CircularProgressIndicator`).
- **Quality positives** — controllers disposed (`create_group_screen.dart:41-46`, `group_settings_screens.dart:715-720`, `group_invite_members_screen.dart:60-64`); `mounted`/`context.mounted` guards; `autoDispose` streams; `_GroupComposerDialog` posts via real `postRepository.createPost` (`group_detail_screen.dart:954-963`).

## Rules / indexes review
Rules: create requires `uid in adminUids` (`firestore.rules:1491`); self-join gated `isGroupJoinable` (`:532-538`); `pinned_messages` read=members/write=admin (`:1519-1525`); `group_invitations` create=inviter∈memberUids / update=toUid status-only (`:1543-1567`); `group_join_requests` resolve=manager status-only (`:1622-1628`). Gaps: any-auth read (`:1489`), no owner-immutability, no delete cascade.
Indexes (`firestore.indexes.json`):
- ✅ `group_join_requests (groupId,status,createdAt)` covers `streamJoinRequests` (`group_repository.dart:362-370`).
- ❌ **MISSING** `posts (groupId, createdAt)` for `groupPostsProvider` (`group_discovery_provider.dart:24-28`) — only `(groupId,audience,createdAt)` present (`indexes.json:723-735`); the query filters `groupId` + orders `createdAt` → middle `audience` blocks it → likely runtime "requires index". NEEDS-RUNTIME-TEST.
- ❌ **MISSING** `group_invitations (toUid, status)` for `streamReceivedInvitations` (`group_repository.dart:294-302`) — no `group_invitations` index at all.
- ❌ **MISSING** `group_join_requests (groupId, requesterUid, status)` for `hasPendingJoinRequest` (`group_repository.dart:383-391`).
- Single-field queries (arrayContains, orderBy createdAt) need no composite.

## Verdict
13 of 15 group screens are real, wired, reachable with loading/empty/error and decent lifecycle hygiene. Genuine defects: **orphan `/groups/invitations`** (also decoy Expired/Pending + unhandled accept/decline); **security** any-auth private-group read (`firestore.rules:1489`) leaking member rosters + invite links; **3 missing composite indexes** backing core group queries; admin writes lack owner protection; no delete cascade; partial theming + no effects. Overall **PARTIAL** — production-ready UI, needs rules hardening + indexes + orphan cleanup. Missing-index and private-invitation-accept failures = NEEDS-RUNTIME-TEST.
