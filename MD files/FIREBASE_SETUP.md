# FIREBASE SETUP & DEPLOYMENT GUIDE

## Prerequisites
- Node.js (v18+)
- Firebase CLI (`npm install -g firebase-tools`)

---

## 1. Project Initialization
```bash
firebase login
firebase init
```
Select:
- Firestore
- Functions
- Storage
- Emulators (optional for offline testing)

---

## 1b. Guest (Anonymous) Sign-In

The "Continue as Guest" button on the login screen uses Firebase Anonymous
Authentication. To enable it:

1. Firebase Console > Authentication > Sign-in method > enable **Anonymous**.
2. Make sure the web API key in `lib/firebase_options.dart` is a
   real key (placeholders reject all Auth REST calls with HTTP 400).

Guest sessions:
- Get an anonymous uid plus an auto-provisioned profile (`Guest` /
  `guest_<uid-suffix>`) so Firestore-backed features work immediately.
- Can be upgraded to a permanent account: registering while a guest session
  is active calls `AuthRepository.upgradeGuestAccount` (`linkWithCredential`),
  which keeps the uid, profile, posts, and social graph.

## 1c. Google Analytics + Crashlytics

Crashlytics is wired to Analytics in this app for crash-free user metrics and
breadcrumb logs (the exact user actions leading up to a crash). The app side
is already implemented in `lib/main.dart`:

- `FlutterError.onError` and `PlatformDispatcher.onError` forward all fatal
  errors to `FirebaseCrashlytics` (native platforms only; web is a no-op).
- `FirebaseAnalyticsObserver` records screen views as breadcrumbs.
- `logAppOpen()` fires at startup.

To finish activation:

1. **Link Analytics**: Firebase Console > Crashlytics > enable, following the
   prompts to link the Google Analytics property (required for crash-free
   user metrics and breadcrumbs).
2. **Android**: the Crashlytics Gradle plugin is already applied in
   `android/settings.gradle.kts` and `android/app/build.gradle.kts`.
3. **iOS**: add the dSYM upload build phase so symbolicated crash reports
   arrive in the console:
   Xcode > Runner target > Build Phases > new Run Script phase (drag it just
   after the "[CP] Embed Pods Frameworks" phase) with:
   `"${PODS_ROOT}/FirebaseCrashlytics/upload-symbols" -gsp
   "${PROJECT_DIR}/GoogleService-Info.plist" "${DWARF_DSYM_FOLDER_PATH}"`
4. Release builds only: Crashlytics reports arrive from release (or
   debug-report-forced) sessions; debug builds need
   `FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true)`
   (already called in `main.dart`).
5. Real API keys: the generated configuration in `lib/firebase_options.dart`
   must contain the actual keys for the selected Firebase project.

## 2. Deploying Security Rules
```bash
# Deploy Firestore rules
firebase deploy --only firestore:rules

# Deploy Storage rules
firebase deploy --only storage
```

---

## 3. Deploying Cloud Functions
```bash
cd functions
npm install
cd ..
firebase deploy --only functions
```

---

## 4. FCM Push Notification Setup
1. Download `google-services.json` (Android) and `GoogleService-Info.plist` (iOS) from the Firebase Console.
2. Place `google-services.json` inside `android/app/`.
3. Place `GoogleService-Info.plist` inside `ios/Runner/`.
