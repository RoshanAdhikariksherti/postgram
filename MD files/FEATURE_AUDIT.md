# POSTGRAM FEATURE AUDIT & GAP ANALYSIS

**Date:** 2026-11-24
**Scope:** Full analysis of the Postgram codebase (`lib/`, `server/`, `functions/`, rules, tests) benchmarked against the special features of **Telegram, Instagram, Pinterest, WhatsApp, Messenger, WeChat, Twitter/X, and Discord**.
**Goal:** List every feature that is still missing (`thapna baki`) so development can be planned, plus a test-account / testability setup.

---

## 1. What already exists (verified in code)

| Area | Implemented |
|---|---|
| **Auth** | Email/password sign-up & login, Google Sign-In, Apple Sign-In, Phone OTP, Guest (anonymous) sign-in + upgrade to permanent account, password reset email, change email/password, delete account, logout (`auth_repository.dart`) |
| **Profiles** | Unique username (via `usernames` catalog), display name, avatar/cover upload, bio/location/website, private account flag, deactivate flag, follower/following/post counters, edit-profile screen |
| **Feed / Posts** | 4 tabs (For You / Following / Latest / Popular), text + image carousel + video posts, polls, hashtags, mentions, like/unlike, comments + nested replies + comment likes + edit/delete comment, repost, bookmarks, view counts, drafts, scheduled posts, cursor pagination |
| **Explore / Search** | Search tabs: People, Posts, Hashtags, Groups, Channels, Communities, Media; local search history |
| **Social graph** | Follow/unfollow, follow requests (approve/reject) for private accounts, block/unblock, remove follower |
| **Messaging** | 1-on-1 conversations, text + image attachments, message reactions, edit, delete, reply-to, read receipts (`readByUids`), conversation list with last message |
| **Groups** | Create group, add/remove member, leave, promote admin |
| **Channels** | Create channel, subscribe/unsubscribe, admin publish posts (Telegram-style broadcast) |
| **Communities** | Create / join / leave topic communities |
| **Stories** | Image/video stories, 24 h expiry (Cloud Function cleanup), story viewers, delete |
| **Notifications** | In-app notification stream, mark-all-read, FCM service + routing, Cloud Function sending FCM on new chat message |
| **Calls** | 1-on-1 WebRTC voice/video (flutter_webrtc + Socket.IO signaling server), multi-party group calls via self-hosted mediasoup SFU, coturn TURN/STUN config |
| **App shell** | GoRouter with auth redirect, responsive shell (bottom nav / desktop sidebar), Material 3 light/dark/OLED themes, Firebase Analytics observer, Crashlytics, Firestore offline persistence |
| **Security** | Firestore + Storage security rules, owner checks, counter-only update rules, Cloud Functions |
| **Tests** | PostModel unit test, one trivial widget test |

---

## 2. CRITICAL BLOCKER found during audit

> **Firebase Auth (Identity Toolkit API) is NOT enabled on the live project `postgram-51dc3`.**
> `POST https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=<web-key>` returns `400 CONFIGURATION_NOT_FOUND` for all three platform keys, while Firestore REST responds normally (rules evaluated). This means **no one can sign up / log in on the live project right now** until Email/Password (+ Google/Phone) providers are enabled in Firebase Console → Authentication.
> Fix: Firebase Console → Build → Authentication → Sign-in method → enable **Email/Password** (and Google, Phone, Anonymous as needed).

---

## 3. Missing features vs. each competitor

### Telegram
- [ ] **Secret chats** (end-to-end encrypted, not stored on server)
- [ ] **Self-destruct / disappearing messages** (timer per message)
- [ ] **Forward messages** to other chats; **saved messages** ("Saved Messages" self-chat)
- [ ] **Pinned messages** and **starred messages** in chats
- [ ] **Message scheduling** for chats (posts have it, chats don't); **per-chat drafts**
- [ ] **Bots** (Bot API, inline mode, webhooks)
- [ ] Chat **folders** / archived chats; **mute** per chat
- [ ] **Animated emoji / stickers / GIF** support in messages
- [ ] **Video messages** (round video notes), **voice notes** recording UI (model has `audio` type, UI only sends images)
- [ ] **Live location** sharing; contact sync
- [ ] Group **topics** (forum-style threads inside groups), **slow mode**, granular admin permissions (ban/restrict members with rights)
- [ ] Global **chat search** (search inside a conversation)
- [ ] Multiple accounts on one device; proxy support

### WhatsApp
- [ ] **End-to-end encryption** for messages (currently plaintext in Firestore)
- [ ] **Disappearing messages** per chat; **view-once** media
- [ ] **Starred messages**, **broadcast lists**, chat **pinning / archiving / locking**
- [ ] Voice/video **call history** screen (the `calls` collection exists but no UI lists it)
- [ ] **Last seen / online presence** and **typing indicators** (not implemented in chat UI)
- [ ] Chat **polls**, catalogs, multi-device / linked devices, chat backup
- [ ] Two-step verification (PIN / 2FA)

### Instagram
- [ ] **Reels** (short-form vertical video feed with its own tab)
- [ ] Story **highlights**, **close friends** list, story **archive**, story reactions/"add yours" stickers, music on stories
- [ ] **Collab posts** (co-author a post), pin comments on posts, hide like counts option
- [ ] **Live streaming** (live video broadcast with viewers)
- [ ] **Notes** (text status on profile header)
- [ ] Real **shopping**: the Market screen is a placeholder with disabled purchase buttons
- [ ] DM **vanish mode** and theme/nickname customization in DMs

### Pinterest
- [ ] **Boards** and **Pins** (save any post/image to a board), board sections
- [ ] Visual/image search, Idea Pins, shopping pins
- [ ] Image-first explore grid (current explore is text/search based)

### Messenger
- [ ] Chat **themes**, **nicknames**, word effects, quick-chat gestures
- [ ] **Unsend** ("remove for everyone") vs delete-for-me distinction
- [ ] Watch Together, games, **Messenger Payments**, rooms, bots

### WeChat
- [ ] **Moments** (exists as feed), **Official Accounts** (channels partially cover this)
- [ ] **Mini Programs**, **WeChat Pay / wallet** (Market has no payments)
- [ ] Stickers/GIF store, group announcements, "Shake"/People Nearby

### Twitter/X
- [ ] **Spaces** (public live audio rooms with discovery) — group calls exist but no public rooms listing
- [ ] **Lists** (curated user lists), bookmark **folders**
- [ ] **Trends** page (explore has hashtag search but no trending algorithm)
- [ ] **Community Notes**, long-form Articles, edit history for posts
- [ ] Verified-badge request flow (the `isVerified` field exists but nothing sets it)
- [ ] Group DMs (covered by Groups), Circles

### Discord
- [ ] Server **roles & permission matrix**, **threads**, forum channels, stage channels
- [ ] **Bots & webhooks**, slash commands, screen share, server boosts
- [ ] Pins, slowmode, moderation tools (kick/ban/timeout), nicknames per server
- [ ] Server discovery directory

### Cross-cutting gaps (all apps)
- [ ] **FCM token is never persisted** — `notification_service.dart` has a `// Save newToken to Firestore user document` TODO and never saves the initial token, so push notifications cannot reach devices even though the Cloud Function reads `fcmToken`
- [ ] **Incoming-call push trigger** is an empty placeholder in `NotificationService`
- [ ] **No post edit UI** (rules allow author edits; repository only has `deletePost`)
- [ ] No quote-post flow (only plain repost), no share-to-external apps
- [ ] No privacy settings screen (blocked list UI, last-seen controls, read-receipt toggle), no 2FA, "active sessions" is a static dialog, no login alerts
- [ ] No i18n / multi-language, no deep links, no App Check, no rate limiting
- [ ] Tests: only 2 baseline tests — no repository/auth/widget coverage for real flows

---

## 4. Security-rule weaknesses (audit findings)

| Rule | Problem | Fix |
|---|---|---|
| `usernames/{username}` `allow read: if true` | Unauthenticated username enumeration | `if isAuthenticated()` |
| `groups/{groupId}` `allow write: if isAuthenticated()` | Any signed-in user can edit/delete ANY group | Restrict to `memberUids`/`adminUids` |
| `communities/{communityId}` `allow write: if isAuthenticated()` | Same issue | Restrict to admins/members |
| `calls/{callId}` `allow read, write: if isAuthenticated()` | Any user can read everyone's call logs | Restrict to call participants |
| Storage `chats/{conversationId}/{allPaths=**}` `allow read, write: if request.auth != null` | **Any authenticated user can read/download ALL chat media** | Check conversation membership via `get()` |
| `notifications` create rule | OK, but story/counter writes rely on client discipline | Prefer Cloud Functions for counters |

---

## 5. Testing setup delivered with this audit

- `scripts/create_test_account.sh` — idempotent script that creates **`test@postgram.com` / `12345678`** on the live Firebase project via the Auth REST API and provisions the Firestore `users/{uid}` + `usernames/testgram` documents. (Blocked today only by the Auth-not-enabled issue in §2; run it after enabling Email/Password in the console.)
- `scripts/seed_test_data.mjs` — seeds the same test account **plus demo data** (posts, group, channel, community, story, conversation, notifications) into the **Firebase Emulator Suite** using the Admin SDK, so every feature can be tested locally without touching production.
- `firebase.json` — emulator configuration (Auth 9099, Firestore 8080, Storage 9199, UI 4000).
- `lib/main.dart` — in debug builds, pass `--dart-define=USE_FIREBASE_EMULATOR=true` to connect the app to local emulators automatically.
- `lib/features/authentication/screens/login_screen.dart` — debug-only **"Use test account"** button that fills `test@postgram.com` / `12345678` and signs in with one tap.
- `test/` — new tests for the test-account constants and login-screen autofill behavior.

**How to test everything:**

```bash
# 1. Start emulators + seed test account & demo data
firebase emulators:exec --only auth,firestore,storage "node scripts/seed_test_data.mjs"

# 2. Run the app against the emulators (separate terminal)
flutter run -d chrome --dart-define=USE_FIREBASE_EMULATOR=true
#    → tap "Use test account" on the login screen

# 3. Live project (after enabling Auth in console)
./scripts/create_test_account.sh
```

---

## 6. Recommended development priority

1. **P0 – blockers:** enable Auth providers on live project; persist FCM token; fix the 5 security-rule holes; ship test account + emulator flow (done in this change).
2. **P1 – messaging completeness:** forward, pin, star/save, archive, mute, voice notes, video/doc/location attachments, delete-for-everyone, typing + online status, call history UI, E2EE groundwork.
3. **P2 – social completeness:** post edit UI, quote posts, story highlights/close-friends/archive, reels tab, trending algorithm, lists, bookmark folders, notifications for likes/comments/follows.
4. **P3 – ecosystem:** Spaces, server roles/threads/moderation (Discord), bots/webhooks, real Market with payments, 2FA + real session management, i18n, App Check, CI.
