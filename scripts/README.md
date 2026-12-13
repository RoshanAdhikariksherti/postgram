# Postgram test scripts

## Test account (testing account)

| Field | Value |
|---|---|
| Email | `test@postgram.com` |
| Password | `12345678` |
| Username | `@testgram` |
| Display name | Postgram Test Account |

## 1. Live Firebase project (`postgram-51dc3`) — `create_test_account.sh`

```bash
./scripts/create_test_account.sh
```

Creates the Auth user (or verifies the password if it already exists) and
provisions the Firestore `users/{uid}` profile + `usernames/testgram` documents.

> ⚠️ **Prerequisite:** enable **Email/Password** under Firebase Console →
> Build → Authentication → Sign-in method. The audit found that the live
> project currently returns `CONFIGURATION_NOT_FOUND` from the Identity
> Toolkit API, i.e. Auth is not enabled yet.

## 2. Local testing with Firebase Emulator Suite — `seed_test_data.mjs`

Seeds the test account **plus demo data** (posts, poll, comment, story, group,
channel, community, conversation + messages, notifications) into the local
emulators using the Admin SDK:

```bash
cd scripts && npm install && cd ..
firebase emulators:exec --only auth,firestore "node scripts/seed_test_data.mjs"
```

Then run the app against the emulators and tap **"Use test account"** on the
login screen (the button exists only in debug builds):

```bash
firebase emulators:start                                  # terminal 1
flutter run -d chrome --dart-define=USE_FIREBASE_EMULATOR=true   # terminal 2
```

Emulator UI: http://localhost:4000 — you can inspect Auth users and Firestore
documents there.

## 3. In-app quick login

In debug builds the login screen shows a **"Use test account"** button that
autofills `test@postgram.com` / `12345678` and signs in with one tap. It is
compiled out of release builds (`kDebugMode`).
