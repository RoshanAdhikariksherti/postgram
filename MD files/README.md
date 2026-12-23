# Postgram

A cross-platform social media application built with **Flutter + Riverpod**, backed by **Firebase** (Auth, Firestore, Cloud Messaging, Cloud Functions) with **Cloudinary** media storage and a custom **Node.js + TypeScript WebRTC** backend (Socket.IO signaling, mediasoup SFU, coturn STUN/TURN) for real-time calling and live streaming.

> This file was rewritten on **2026-12-22**. The previous version described an early 5-screen UI prototype and was entirely out of date. For verified current implementation status, see the [`audit_reports/`](../audit_reports/) system and [`docs/README.md`](../docs/README.md).

## At a glance (verified 2026-12-22)

| Metric | Value |
|---|---:|
| Dart files in `lib/` | 666 |
| Unique `*Screen` classes | 267 |
| Registered `GoRoute`s | 297 |
| Feature modules (`lib/features/`) | 49 |
| `firestore.rules` | ~3,479 lines |
| `firestore.indexes.json` | ~1,008 lines |

## Technology stack

- **Client:** Flutter (Dart SDK `>=3.8.0`, Flutter `>=3.32.0`), Material 3, responsive layouts for mobile / tablet / desktop web.
- **State management:** Riverpod (`flutter_riverpod`) primary; `flutter_bloc` still used by a few areas (encryption, sessions_management, story_highlights, two_factor_auth, and others).
- **Routing:** `go_router` (`lib/core/network/app_router.dart`, single auth redirect based on `FirebaseAuth.instance.currentUser`).
- **Backend:** Firebase Auth, Cloud Firestore, Firebase Messaging, Firebase Analytics, Cloud Functions (`functions/`).
- **Media:** Cloudinary for uploads; `image_picker`, `camera`, `flutter_image_compress`, `ffmpeg_kit`, `archive`.
- **Real-time comms:** `flutter_webrtc` + `socket_io_client` against `server/` (signaling + `mediasoup` SFU + coturn TURN).
- **REST backend:** `backend/` (Node, port 3100) — `/health`, `/v1/gifs/trending`, `/v1/gifs/search`, `/v1/link-preview` (Bearer ID-token protected except `/health`).
- **Audio:** `just_audio` (+ media_kit for Linux/Windows), `record` for voice capture.
- **Other:** `google_sign_in`, `firebase_auth` phone, `cloud_functions`, `qr_flutter`, `flutter_contacts`, `url_launcher`, `share_plus`, `crypto`.

## Platforms

Android, iOS, Web, Windows, macOS, Linux (Flutter desktop configs present; `firebase_core` platform interface pinned).

## Feature modules

Authentication, onboarding, feed, posts (create/detail/repost/quote/schedule/insights), comments, stories, story highlights, reels, live streaming, messaging, calls (1:1 audio/video, group), video_calling, voice_calling, notifications, search, discovery, trending, hashtags, profiles, followers, groups, channels, communities, market, **shop**, bookmarks, collections, drafts, polls, notes, editor, media, creator, settings, sessions_management, two_factor_auth, audio_library, links, encryption, presence, close_friends, disappearing_messages, explore, system.

> Feature completeness varies widely (fully wired / partial / UI-only / infrastructure-dependent). Do **not** treat module presence as feature completion — consult the per-module audit in `audit_reports/`.

## Getting started

### Prerequisites
- Flutter SDK `>=3.32.0` with Dart `>=3.8.0`
- Firebase project configured (see `firebase.json`, `.firebaserc`, generated `firebase_options.dart`)
- Cloudinary account + keys (via environment — never commit secrets)
- Node.js for `backend/` and `server/`

### Install & run
```bash
flutter pub get
flutter run                 # pick a connected device
```

### Backend services
```bash
# REST backend (GIF + link-preview)
cd backend && npm install && npm start     # default http://localhost:3100

# WebRTC signaling / SFU / TURN
cd server && npm install && npm run dev
```

Environment variable names and values: see [`ENVIRONMENT_VARIABLES.md`](ENVIRONMENT_VARIABLES.md). Never commit real keys.

## Repository layout

```
lib/
  main.dart / app.dart          Entry + ProviderScope wiring
  core/                          config, network (app_router), design_system, services, widgets
  features/<module>/             screens, repositories, providers, models, services, widgets
  shared/models/                 cross-feature models
  screens/                       legacy / misc screens
backend/                         Node REST (gifs, link-preview)
server/                          Node/TS WebRTC signaling + mediasoup SFU + TURN
functions/                       Firebase Cloud Functions (2FA, verification, notifications)
firestore.rules / firestore.indexes.json / firebase.json
test/                            Flutter tests
docs/                            Documentation index (this control system)
audit_reports/                   Evidence-based current-state audit (authoritative)
MD files/                        Project documentation (mixed current + historical)
```

## Documentation map

Start at [`docs/README.md`](../docs/README.md). Architecture: [`ARCHITECTURE.md`](ARCHITECTURE.md). Current state: [`audit_reports/GROUND_TRUTH.md`](../audit_reports/GROUND_TRUTH.md).

## License

MIT
