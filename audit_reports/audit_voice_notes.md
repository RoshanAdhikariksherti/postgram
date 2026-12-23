# audit_voice_notes.md — Voice Notes Module

> **Status:** Static cleanup complete — duplicate standalone Voice Notes UI/cubit/service/repository stack removed. Messaging is the sole live voice-note implementation.  
> **Updated:** 2026-12-22  
> **Scope:** Read-only verification + audit report update. No production Firebase data or rules were modified.

---

## Status Table

| Class / Artifact | Former Route / Location | Current Status | Notes |
|---|---|---|---|
| `VoiceRecorderScreen` | `/voice-notes/record/:conversationId` | **REMOVED** | Orphan screen + route deleted (`lib/features/voice_notes/screens/voice_recorder_screen.dart`, `app_router.dart`) |
| `VoiceNotePlayerScreen` | `/voice-notes/player` | **REMOVED** | Orphan screen + route deleted (`lib/features/voice_notes/screens/voice_note_player_screen.dart`, `app_router.dart`) |
| `VoiceRecorderWidget` | `lib/features/voice_notes/widgets/voice_recorder_widget.dart` | **REMOVED** | Dead duplicate widget deleted |
| `VoicePlayerWidget` | `lib/features/voice_notes/widgets/voice_player_widget.dart` | **REMOVED** | Dead duplicate widget deleted |
| `VoiceNoteWithSenderWidget` | `lib/features/voice_notes/widgets/voice_player_widget.dart` | **REMOVED** | Removed with `voice_player_widget.dart` |
| `FloatingVoiceRecorder` | `lib/features/voice_notes/widgets/voice_recorder_widget.dart` | **REMOVED** | Removed with `voice_recorder_widget.dart` |
| `VoiceRecorderCubit` / `VoiceNotePlayerCubit` | `lib/features/voice_notes/cubits/` | **REMOVED** | Entire `cubits/` directory deleted (5 files) |
| `VoiceNoteService` | `lib/features/voice_notes/services/voice_note_service.dart` | **REMOVED** | Included dead `recordAndSendVoiceNote` stub |
| `VoiceNoteRepository` | `lib/features/voice_notes/repositories/voice_note_repository.dart` | **REMOVED** | Duplicate `voice_notes` write/query path removed |
| `VoiceNoteModel` + barrel/model docs | `lib/features/voice_notes/models/voice_note_model.dart`, `voice_notes.dart` | **RETAINED** | Documents Firestore `voice_notes` schema and is imported by tests |
| Messaging voice notes (`AudioRecorderService` + `ChatRepository` + `ChatDetailScreen`) | `lib/features/messaging/` | **LIVE (sole implementation)** | Inline record, upload, playback, and batch delete |

---

## Verified Static Cleanup Evidence

### 1. Removed files & git diff (`lib/features/voice_notes`)
`git diff --stat -- lib/features/voice_notes` reports **14 files changed, 7 insertions(+), 2,648 deletions(-):**
- Deleted `cubits/cubits.dart`, `cubits/voice_note_player_cubit.dart`, `cubits/voice_note_player_state.dart`, `cubits/voice_recorder_cubit.dart`, `cubits/voice_recorder_state.dart`
- Deleted `repositories/voice_note_repository.dart`
- Deleted `screens/screens.dart`, `screens/voice_note_player_screen.dart`, `screens/voice_recorder_screen.dart`
- Deleted `services/voice_note_service.dart`
- Deleted `widgets/voice_player_widget.dart`, `widgets/voice_recorder_widget.dart`, `widgets/widgets.dart`
- Updated `lib/features/voice_notes/voice_notes.dart` (`lines 3–8`) to export only `models/models.dart` and document why the standalone stack was removed.

Remaining files under `lib/features/voice_notes/`:
- `voice_notes.dart`
- `models/models.dart`
- `models/voice_note_model.dart`

### 2. No dangling imports or route references
Searching all `*.dart` files under `lib/` for:
`package:postgram/features/voice_notes`, `features/voice_notes`, `/voice-notes/record`, `/voice-notes/player`, `VoiceRecorderScreen`, `VoiceNotePlayerScreen`, `VoiceRecorderWidget`, `VoicePlayerWidget`, `VoiceNoteWithSenderWidget`, `FloatingVoiceRecorder`, `VoiceRecorderCubit`, `VoiceNotePlayerCubit`, `VoiceNoteService`, `VoiceNoteRepository`, `recordAndSendVoiceNote`

- **Result:** **0 matches** (exit code 0).
- `git diff -- lib/core/network/app_router.dart` confirms the 3 imports (`voice_recorder_screen.dart`, `voice_note_player_screen.dart`, `voice_note_model.dart`) and both `GoRoute` entries (`/voice-notes/record/:conversationId` and `/voice-notes/player`) were removed and replaced with a comment at `app_router.dart:1746–1749`.

### 3. Messaging live voice-note path verified intact
- **Recording:** `lib/features/messaging/providers/audio_recorder_provider.dart` (`AudioRecorderService`, `audioRecorderProvider`), wired in `chat_detail_screen.dart:919, 948`. Uses WAV (mono) on web (`kIsWeb`) and AAC-LC on non-web platforms.
- **Upload:** `chat_repository.dart:77` uploads bytes via `storage.uploadAudioBytes(...)`.
- **Persistence (create):** `chat_repository.dart:135–144` atomically writes the `voice_notes/{id}` doc inside the message + conversation `WriteBatch`. Payload built at `chat_repository.dart:284–299`; `messageData` attaches `voiceNoteId` and `voiceNoteDurationSeconds` at `:315–318`.
- **Playback:** Inline `AudioPlayer` in `chat_detail_screen.dart:57, 188, 203–211, 1640–1641` with duration display at `:1689–1693`.
- **Deletion:** `chat_repository.dart:423–427` batch-deletes `voice_notes/{message.voiceNoteId}` alongside the message document.

### 4. Firestore schema, rules & indexes compatibility
- **Model vs live payload:**
  - `chat_repository.dart:284–299` writes: `id`, `messageId`, `conversationId`, `senderId`, `senderName`, `senderPhotoUrl`, `audioUrl`, `duration`, `durationMs`, `size` (`int`), `sentAt` (`Timestamp`), `isPlayed` (`false`), `expiresAt` (`Timestamp`).
  - `VoiceNoteModel.fromFirestore` (`voice_note_model.dart:40–59`) safely reads all of those fields (`size` converted via `.toDouble()`, `sentAt`/`playedAt` as `Timestamp?`, optional `waveform`/`waveformData`/`playedAt` nullable).
  - **Minor schema note:** `expiresAt` is written by `chat_repository.dart:298` and checked by `firestore.rules:1309`, but is not modeled on `VoiceNoteModel`.
- **Security rules (`firestore.rules:1285–1310`, unchanged in `git diff`):**
  - `read`: `isConversationParticipant(resource.data.conversationId)` — compatible.
  - `create`: participant + `senderId == request.auth.uid` + `messageId is string` + `audioUrl is string` — satisfied by `chat_repository.dart:284–299`.
  - `update`: participant + `affectedKeys().hasOnly(['isPlayed', 'playedAt'])` + `senderId` immutable — compatible (not currently called by Messaging).
  - `delete`: participant + (`senderId == request.auth.uid` or `expiresAt` reached) — satisfied by `chat_repository.dart:423–427`.
- **Indexes (`firestore.indexes.json`):** No `voice_notes` composite indexes exist (0 matches). None are needed for the live Messaging path, which only performs direct `.doc(id)` batch writes/deletes.

### 5. Working-tree git diff check
- The working tree is **not** isolated to Voice Notes: `git diff --stat` shows **245 files changed (24,630 insertions, 10,939 deletions)** across multiple features (including `firestore.rules`, `firestore.indexes.json`, `lib/features/trending/*`, `lib/features/stories/*`, `lib/features/calls/*`, etc.).
- Voice-note-specific changes are cleanly scoped to `lib/features/voice_notes/` (14 files) and the route/import removal in `lib/core/network/app_router.dart`.
- The `match /voice_notes/{voiceNoteId}` block in `firestore.rules` has **no diff** against `HEAD`.

---

## Static Analysis & Test Outputs

### Dart / Flutter Analyzer
Command:
```text
flutter analyze --no-fatal-infos --no-fatal-warnings lib/features/voice_notes lib/features/messaging lib/core/network/app_router.dart test/comprehensive_test_script.dart test/integration_tests.dart test/chat_detail_screen_test.dart
```
- **Exit code:** `1` (`54 issues found. (ran in 20.6s)`)
- **`lib/features/voice_notes`:** 0 issues.
- **`lib/core/network/app_router.dart`:** 0 issues.
- **`test/chat_detail_screen_test.dart`:** 0 issues.
- **`lib/features/messaging`:** 1 info (`use_build_context_synchronously` at `chat_detail_screen.dart:539:7`), 0 errors.
- **`test/comprehensive_test_script.dart` & `test/integration_tests.dart`:** 53 errors — **all unrelated** to Voice Notes. Caused by deleted `package:postgram/features/trending/models/trending_model.dart` (`TrendingContentType`, `TrendingTimeRange`, `TrendingItemModel`, `TrendingListModel`).

### Unit & Integration Tests
1. **`flutter test test/chat_detail_screen_test.dart`**
   - **Exit code:** `0` — **All tests passed! (`+2`)**
     - `composer reveals send and passes the selected recipient` — PASS
     - `failed send keeps the draft and shows an error` — PASS
2. **`flutter test test/comprehensive_test_script.dart test/integration_tests.dart --plain-name "VoiceNoteModel"`**
   - **Exit code:** `1` (`+0 -2: Some tests failed.`)
   - **Cause:** Compile failure in both files before any test ran due to the **unrelated** missing `package:postgram/features/trending/models/trending_model.dart` import (line 9 in both files). Neither file reported any error in `VoiceNoteModel` or `voice_notes`.

---

## Verification Classification

### Completed (Static Cleanup & Verification)
- Orphan `/voice-notes/*` routes, screens, widgets, cubits, service, and duplicate repository removed.
- Zero dangling references or imports in `lib/`.
- Zero analyzer errors in `lib/features/voice_notes`, `lib/features/messaging`, `lib/core/network/app_router.dart`, and `test/chat_detail_screen_test.dart`.
- Messaging voice-note record/upload/write/playback/delete code paths verified intact.
- `voice_notes` Firestore rules and schema compatibility verified statically.
- `chat_detail_screen_test.dart` passing (`2/2`).

### Not Verified (Requires Runtime / Device Testing & Unrelated Test Fix)
- **Runtime / device verification pending:** Audio recording, microphone permissions, Cloudinary/storage upload, inline playback, seeking, and batch deletion have **not** been tested on physical devices or emulators across Android, iOS, web, or desktop. Do not treat cross-platform voice recording/playback as verified until runtime tests are executed.
- **Unrelated test blocker:** `test/comprehensive_test_script.dart` and `test/integration_tests.dart` cannot compile until the missing `lib/features/trending/models/trending_model.dart` reference is resolved separately.
