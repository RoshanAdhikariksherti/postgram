# audit_messaging.md — Messaging / 1-on-1 chat module (READ-ONLY)

Doc paths: `conversations/{id}` + subcollection `conversations/{id}/messages/{msgId}` (`app_constants.dart:76-77`), plus top-level `voice_notes/{id}` (`chat_repository.dart:141`), `users/{uid}`. Media = Cloudinary (not Firebase Storage).

## Status table
| Screen | Route | Reachable | Status |
|---|---|---|---|
| ChatListScreen | /messaging (`app_router:806`) | Y (nav bar `responsive_shell.dart:90,161,216`) | **COMPLETE** (with unread-rule caveat) |
| NewChatScreen | /messaging/new-chat (`:1707`) | Y (FAB/profile/stories) | **FIXED** (targetUid wired + auto-opens chat; runtime pending) |
| ChatDetailScreen | /messaging/chat/:conversationId (`:1713`) | Y + deep-link | **FIXED** (unread now allowlisted; deep-link w/o extra still degrades) |

## Key verified findings (file:line)
- **Backend real + atomic by design.** `ChatRepository` writes conversation + message + optional voice-note in one `WriteBatch` (`chat_repository.dart:128-146`); realtime via `snapshots()` streams `streamMessages:527-540`, `streamConversations:542-553`, `streamUser:556-558`, typing `:562-569`. One-shot `.get()` for `getOtherParticipantUid:191-210`, `markMessagesRead:605-608`, forward users `:634-638`.
- **[FIXED this session] `unread` field added to update allowlist.** Was: `chat_repository.dart:334` writes `'unread.$recipientUid': FieldValue.increment(1)` (and `markMessagesRead` writes `unread.$uid:0` `:625-628`) but `firestore.rules:1084-1096` `allow update: ... affectedKeys().hasOnly([...])` omitted `unread`, so the conversation update — and thus the whole atomic batch — was rejected for every message after the first. Fix: `'unread'` appended to the allowlist (`firestore.rules:1094`, now `...,'typing', 'unread'`). `writeMessageAndConversation` uses `batch.set(merge:true)` (`:133`) → on an existing doc this is an update, so the fix unblocks the 2nd+ send path. NEEDS-RUNTIME-TEST (emulator confirms `affectedKeys` behavior + badge clear).
- **Security posture GOOD (privacy).** Read requires participant: conversations get/list `firestore.rules:1060-1064`, messages read `:1118`, voice_notes read `:1238` — no any-auth read of others' chats. Write requires sender==auth: message create `senderUid==request.auth.uid` `:1120-1130`; voice_notes create `senderId==auth.uid` `:1240-1246`. `allow delete:false` on conversations `:1112` intentional. No denied-all write, no over-permissive read.
- **No mock/stub.** grep clean (no mock/dummy/sample/TODO/empty-onPressed). Audio recorder is **REAL** `package:record` `AudioRecorder().start/stop` (`audio_recorder_provider.dart:3,30,42`) with web/native shims; used by ChatDetail `chat_detail_screen.dart:882,911`. `Future.delayed` `:892` is a legit 60s auto-stop.
- **VERIFIED orphan duplicate:** `features/voice_notes` is a second, parallel `package:record` voice stack writing the SAME `voice_notes` collection (`voice_note_repository.dart:91`) but its route `/voice-notes/record` has **no caller** (see audit_voice_notes). Messaging recorder is the live one.
- **[FIXED this session] targetUid now honored.** Was: `user_profile_view_screen.dart:332-339` pushes `/messaging/new-chat` with `targetUid/targetName/targetPhotoUrl`, but `NewChatScreen` accepted only `storyToShare` and the router read only `story` from extra → recipient dropped, generic picker shown. Fix: `NewChatScreen` now takes `targetUid/targetName/targetPhotoUrl` (`new_chat_screen.dart:18-29`); `initState` schedules `_autoOpenTarget()` when `targetUid` is set and no story is being shared (`:50-54,57-74`), which resolves the conversation id and `pushReplacement` to `/messaging/chat/:id` (reusing the existing `_openChat` navigation shape `:460-469`); router now passes the extras (`app_router.dart:1710-1712`). `dart analyze` clean on `new_chat_screen.dart` + `app_router.dart`. `profile_screen.dart:649` still pushes with no extra → picker (intended for the "new chat" FAB). NEEDS-RUNTIME-TEST (device confirms auto-open).
- **Deep-link to ChatDetail w/o extra** → `targetUid=''`: send still resolves peer via `getOtherParticipantUid` (`:191-210`), but header avatar/name hidden (`chat_detail_screen.dart:1789-1790`) and `markMessagesRead` skipped (`:132-138`).
- **States:** ChatList loading/error/empty/no-match (`chat_list_screen.dart:127-211`); NewChat loading/error+retry/empty (`:143-292`); Detail loading/error/empty (`:1994-2106`).
- **Theme:** mostly `context.palette`+`Theme.colorScheme`; minor `Colors.black54/white` scrims + literal radii (`chat_detail_screen.dart:2345,2356,759`).
- **Quality:** disposal correct (`chat_detail_screen.dart:144-157`, `new_chat_screen.dart:44-48`), mounted guards, per-row `Consumer` to avoid list jank (`chat_list_screen.dart:241`), optimistic media reconciled via pendingId removal (`:600-602`), no hardcoded uid.
- **Indexes OK:** `streamConversations` arrayContains WITHOUT orderBy (`:542-553`) → no composite needed; none declared — consistent (not a gap).

## Remediation applied (this session — code changes, not read-only)
Two defects fixed in source (revertable via git, repo is version-controlled):
1. `firestore.rules:1094` — added `'unread'` to the conversation-update `hasOnly` allowlist (unblocks 2nd+ message send + badge clear).
2. `new_chat_screen.dart:18-29,50-54,57-74` + `app_router.dart:1710-1712` — wired `targetUid/targetName/targetPhotoUrl` so a profile "Message" opens that conversation directly instead of a generic picker.
`dart analyze` on both Dart files: **No issues found**. Firestore rules syntax change is a valid list append. Runtime behavior remains NEEDS-RUNTIME-TEST (emulator/device).

## Verdict
Genuinely wired, non-mock chat (real Firestore subcollections, single-batch atomic write, live streams, Cloudinary media, correctly participant-scoped rules — no privacy leak). The previously VERIFIED **rules-vs-client mismatch** (`unread` absent from the update allowlist, rejecting every 2nd+ message batch) and the **targetUid-drop** on NewChatScreen have both been **FIXED in source this session** and compile clean; they remain NEEDS-RUNTIME-TEST until confirmed on emulator/device. Residual: duplicate, orphaned voice-recorder stack in `features/voice_notes` (see audit_voice_notes) and ChatDetail deep-link-without-extra header degradation.
