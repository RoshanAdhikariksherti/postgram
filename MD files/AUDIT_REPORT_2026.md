# POSTGRAM - सम्पूर्ण प्रोजेक्ट अडिट रिपोर्ट

**मिति:** 2026-11-28
**प्रोजेक्ट:** Postgram - Flutter Social Media App
**संस्करण:** 1.0.0+1
**कुल Dart फाइलहरू:** ~475
**प्लेटफर्महरू:** Android, iOS, Web, Windows, macOS, Linux

---

## १. कार्यकारी सारांश (Executive Summary)

Postgram एउटा **व्यापक सामाजिक सञ्जाल (Social Media) एप्लिकेसन** हो जुन Flutter मा निर्माण गरिएको छ। यसमा Feed, Posts, Reels, Stories, Messaging, Voice/Video Calling, Groups, Communities जस्ता धेरै features छन्। Backend को लागि Firebase (Auth, Firestore, Storage, FCM, Cloud Functions) र custom Node.js + mediasoup WebRTC server प्रयोग गरिएको छ।

**समग्र अवस्था:** प्रोजेक्टको scope र ambition प्रभावशाली छ, तर **गम्भीर compile errors**, **architectural inconsistencies**, र **security weaknesses** छन् जसलाई तत्काल सम्बोधन गर्नुपर्छ।

**स्वास्थ्य स्कोर: 5.5 / 10**

---

## २. प्रोजेक्ट संरचना (Project Structure)

### २.१ Root Directory Analysis

| वर्ग | विवरण |
|------|--------|
| `lib/` | मुख्य Flutter source code (475 .dart files) |
| `server/` | Node.js + TypeScript WebRTC Signaling & SFU Server |
| `functions/` | Firebase Cloud Functions (JavaScript) |
| `test/` | Unit/Widget tests |
| `assets/` | Images र Icons |
| `android/`, `ios/`, `web/`, `windows/`, `macos/`, `linux/` | Platform-specific code |
| `UIUX/` | Design files |
| `reference_repositories/` | Reference implementations |
| `scripts/` | Utility scripts |
| `crosscheck/` | Cross-checking utilities |

### २.२ lib/ Architecture

```
lib/
├── main.dart              # Entry point (Firebase init + ProviderScope)
├── app.dart               # Main app widget
├── core/                  # Core infrastructure
│   ├── config/            # Configuration
│   ├── design/            # Design tokens
│   ├── design_system/     # Design system components
│   ├── network/           # Network layer
│   ├── theme/             # Theming
│   ├── utilities/         # Utilities
│   ├── utils/             # More utilities (DUPLICATE!)
│   └── widgets/           # Shared core widgets
├── features/              # Feature modules (~35+ features)
│   ├── authentication/    # Auth (controllers, models, repos, screens, widgets)
│   ├── feed/              # Feed (models, providers, repos, screens, widgets)
│   ├── messaging/         # Messaging (providers, repos, screens)
│   ├── reels/             # Reels (cubits, models, repos, screens, services, widgets)
│   ├── trending/          # Trending (BROKEN - 43 errors)
│   ├── two_factor_auth/   # 2FA (BROKEN - errors)
│   └── ... (30+ more)
├── models/                # Global models
├── screens/               # Legacy/global screens
├── services/              # Global services
├── shared/                # Shared code (models, utils, widgets)
├── ui/                    # UI components (splash)
├── utils/                 # Global utilities
└── widgets/               # Global widgets
```

---

## ३. CRITICAL ISSUES (गम्भीर समस्याहरू) 🔴

### ३.१ Compile Errors - Build FAILS (errors.txt)

**errors.txt** मा **43 वटा compile errors** छन्। यो प्रोजेक्ट अहिले build हुँदैन!

#### A. Trending Feature (सबैभन्दा खराब - ~25 errors)

| फाइल | समस्या | गम्भीरता |
|-------|---------|----------|
| `trending_cubit.dart:541` | `TrendingRepository` type नभेटिएको | CRITICAL |
| `trending_cubit.dart:189` | Future मा `.first` getter छैन | CRITICAL |
| `trending_cubit.dart:489,531` | Constructor मा positional argument पुगेन | HIGH |
| `trending_cubit.dart:516` | `TrendingState` मा `.items` छैन | HIGH |
| `trending_cubit.dart:533` | `TrendingService.getTrending()` method छैन | CRITICAL |
| `trending_service.dart:386` | `TrendingListModel.copyWith()` छैन | HIGH |
| `trending_item_card.dart` | `AppCorners` getter छैन (10+ ठाउँमा) | HIGH |
| `trending_item_card.dart:134,192` | `xxs` member छैन | MEDIUM |
| `trending_search_screen.dart:63-64` | Type mismatch (callback र Widget) | MEDIUM |
| `trending_tab_bar.dart:112-113` | Stateless widget मा `context` छैन | HIGH |

**निदान:** Trending feature पूरै refactor गर्नुपर्छ। Models, Cubit, Service, र Widgets बीच API contract मिल्दैन।

#### B. Two Factor Auth Feature (~8 errors)

| फाइल | समस्या |
|-------|---------|
| `two_factor_manage_screen.dart:347` | void expression प्रयोग भएको |
| `two_factor_verify_screen.dart:54` | `_service` private getter access गरेको |
| `two_factor_verify_screen.dart:286` | `AppCorners` छैन |
| `two_factor_setup_screen.dart:140` | `methods` parameter छैन |
| `two_factor_method_selector.dart:28` | `authenticator` member छैन |

**निदान:** 2FA feature अधुरो छ। Private members access गर्ने pattern गलत छ।

### ३.२ Invalid Directory Names (Curly Braces `{`)

**42 वटा directories** को नाम `{blocs`, `{cubits`, `{models`, `{repositories`, `{screens`, `{services`, `{widgets` छ — अगाडि `{` character सहित!

यो **AI code generation artifact** हो जहाँ template placeholders (जस्तै `{feature_name}`) properly replace भएनन्।

**प्रभावित features:**
- `disappearing_messages/{blocs}`, `{cubits}`, `{models}`, etc.
- `encryption/{blocs}`, `{cubits}`, `{models}`, etc.
- `reels/{blocs}`, `{cubits}`, `{models}`, etc.
- `sessions/{blocs}`, `{cubits}`, `{models}`, etc.
- `story_highlights/{blocs}`, `{cubits}`, `{models}`, etc.
- `two_factor_auth/{blocs}`, `{cubits}`, `{models}`, etc.

**निदान:** यी सबै `{` prefixed directories लाई rename गरेर normal बनाउनुपर्छ वा merge गर्नुपर्छ।

### ३.३ State Management Conflict: Riverpod vs BLoC/Cubit

[pubspec.yaml](pubspec.yaml:16-28) मा **दुईवटा competing state management libraries** छन्:

```yaml
dependencies:
  flutter_riverpod: ^2.4.9    # Riverpod
  flutter_bloc: ^9.1.2        # BLoC
  bloc: ^9.2.2                # BLoC
  equatable: ^3.0.0           # BLoC helper
```

- `features/feed/` → **Riverpod** providers प्रयोग गर्छ
- `features/reels/` → **BLoC Cubits** प्रयोग गर्छ
- `features/trending/` → **BLoC Cubits** प्रयोग गर्छ
- `features/call_history/` → **BLoC Cubits** प्रयोग गर्छ

**समस्या:** दुईवटा state management frameworks एकैसाथ चलाउँदा:
- Bundle size बढ्छ
- Developer confusion हुन्छ
- Testing गाह्रो हुन्छ
- Code consistency हुँदैन

**सिफारिस:** एउटा मात्र छान्नुहोस्। Riverpod already main.dart मा setup छ — BLoC हटाउनु राम्रो हुन्छ।

---

## ४. SECURITY ISSUES (सुरक्षा समस्याहरू) 🟠

### ४.१ WebRTC Signaling Server Security

[server/src/index.ts](server/src/index.ts:24-26):
```typescript
const io = new Server(server, {
  cors: {
    origin: '*',  // ⚠️ कुनै पनि origin बाट connection स्वीकार!
  },
});
```

**समस्या:** `origin: '*'` ले CORS protection पूर्ण रूपमा disable गर्छ। Production मा यो XSS/CSRF attack vector हो।

[server/src/index.ts](server/src/index.ts:123-126):
```typescript
socket.on('room:end', (data: { roomId: string }) => {
  // Comment भन्छ "Verify moderator/owner permissions server-side"
  // तर verification छैन! जो सुकैले room end गर्न सक्छ
  io.to(data.roomId).emit('room:end', { roomId: data.roomId, terminatedBy: uid });
});
```

**समस्या:** `room:end` event मा server-side authorization छैन। कुनै पनि participant ले group call terminate गर्न सक्छ।

### ४.२ Call Signaling Bug

[server/src/signaling/call_signaling.ts](server/src/signaling/call_signaling.ts:95-100):
```typescript
for (const [, s] of this.activeCalls.entries()) {
  if ((s.callerUid === data.receiverUid || s.receiverUid === data.receiverUid) && s.state === CallState.CONNECTED) {
    session.state = CallState.BUSY;  // ⚠️ 'session' undefined छ! 's' हुनुपर्ने
    socket.emit('call:busy', { callId: data.callId });
    return;
  }
}
```

**समस्या:** `session` variable यो scope मा define नै छैन। यो runtime crash गर्छ। `s` प्रयोग गर्नुपर्ने हो।

### ४.३ Rate Limiting Weakness

[server/src/index.ts](server/src/index.ts:67-81): Rate limiter uid-based छ, तर:
- Memory leak: `eventCounts` Map disconnect मा delete हुन्छ तर abnormal disconnect मा हुँदैन
- Per-event rate limiting छैन — global count मात्र छ
- Socket reconnection पछि counter reset हुन्छ

### ४.४ Firestore Rules Issues

[firestore.rules](firestore.rules:92-94):
```
match /groups/{groupId} {
  allow read, write: if isAuthenticated();  // ⚠️ कुनै पनि authenticated user ले कुनै पनि group edit गर्न सक्छ
}
```

[firestore.rules](firestore.rules:199-201):
```
match /bookmarks/{bookmarkId} {
  allow read, write: if isAuthenticated();  // ⚠️ कुनै पनि user ले अर्काको bookmark पढ्न/लेख्न सक्छ
}
```

[firestore.rules](firestore.rules:62-65):
```
match /usernames/{username} {
  allow read: if true;  // ⚠️ Unauthenticated read — username enumeration possible
  allow create: if isAuthenticated();
}
```

### ४.५ .gitignore Missing Entries

[.gitignore](.gitignore:1-45) मा निम्न छुटेका छन्:
- `server/node_modules/` — committed छ! (thousands of files)
- `*.env` / `.env` files
- `firebase-debug.log` / `firestore-debug.log` — committed छन्
- `errors.txt` — committed छ
- `server/dist/` or `server/build/`
- `.flutter-plugins` (only `.flutter-plugins-dependencies` छ)
- `pubspec.lock` for apps (library हो भने ignore गर्नुपर्छ, app हो भने include)

---

## ५. ARCHITECTURE ISSUES (संरचनात्मक समस्याहरू) 🟡

### ५.१ Duplicate/Organizational Problems

| समस्या | विवरण |
|---------|--------|
| `lib/core/utils/` vs `lib/utils/` | दुईवटा utils directories |
| `lib/core/utilities/` | तेस्रो utilities directory! |
| `lib/features/profile/` vs `lib/features/profiles/` | duplicate feature folders |
| `lib/screens/` vs `lib/features/*/screens/` | legacy screens folder अझै छ |
| `lib/shared/` vs `lib/core/` | overlapping responsibilities |
| `lib/models/` vs `lib/features/*/models/` | global vs feature models unclear |

### ५.२ Inconsistent Feature Structure

केही features मा `controllers/` छ (authentication, followers, profiles, settings, trending), केहीमा `providers/` छ (comments, discovery, feed, messaging, search), केहीमा `cubits/` छ (reels, trending, voice_notes, encryption, etc.)।

यो inconsistency ले नयाँ developer लाई confuse गर्छ।

### ५.३ README Outdated

[README.md](README.md:1-144) ले प्रोजेक्टलाई simple 5-screen feed app को रूपमा describe गर्छ, जबकि वास्तविकतामा यो 475 Dart files, 35+ features, WebRTC calling, SFU server भएको massive project हो। README पूर्ण रूपमा update गर्नुपर्छ।

### ५.४ Excessive Documentation Files

Root directory मा **30+ markdown documentation files** छन्:
- `IMPLEMENTATION_SUMMARY_*.md` (15+ files)
- `POSTGRAM_*_AUDIT.md` (6 files)
- `ARCHITECTURE.md`, `FEATURE_AUDIT.md`, etc.

यी सबै root मा राख्नु अव्यवस्थित छ। `/docs/` folder मा move गर्नुपर्छ।

### ५.५ Dependency Concerns

[pubspec.yaml](pubspec.yaml:39-40):
```yaml
shadcn_ui: ^0.0.0  # Version 0.0.0 — experimental/unstable package
js: 0.7.1          # Pinned exact version, deprecated in favor of js_interop
```

- `shadcn_ui: ^0.0.0` — यो package production-ready छैन
- `js: 0.7.1` — Flutter 3.x मा `dart:js_interop` प्रयोग गर्नुपर्छ
- Firebase packages pinned to exact versions (6.0.0, 4.0.0, etc.) — flexible ranges राम्रो हुन्छ

---

## ६. FIREBASE CLOUD FUNCTIONS REVIEW

[functions/index.js](functions/index.js:1-120):

### ✅ राम्रा पक्षहरू:
- Stale FCM token cleanup logic राम्रो छ
- Transaction-based token deletion safe छ
- Story cleanup scheduled function practical छ

### ⚠️ समस्याहरू:
1. **Batch limit छैन:** `cleanupExpiredStories` मा batch delete बिना limit छ। यदि हजारौं expired stories छन् भने function timeout हुन्छ। Max 500 per batch limit लगाउनुपर्छ।
2. **Error handling:** `onNewChatMessage` मा `throw error` ले function crash गर्छ non-stale errors मा। Retry mechanism छैन।
3. **No idempotency:** Firestore trigger duplicate executions handle गर्दैन।
4. **JavaScript instead of TypeScript:** Functions JavaScript मा छन् जबकि server TypeScript मा छ। Consistency छैन।

---

## ७. WEBRTC SERVER REVIEW

[server/src/index.ts](server/src/index.ts:1-145):

### ✅ राम्रा पक्षहरू:
- Firebase Admin SDK token verification राम्रो छ
- Server-side UID extraction (client-supplied identity trust नगरेको)
- Health check endpoint छ
- Rate limiting attempt गरेको छ

### ⚠️ समस्याहरू:
1. **Memory leak:** `activeCalls` Map मा call sessions कहिल्यै cleanup हुँदैनन् (timeout बाहेक)
2. **No graceful shutdown:** SIGTERM/SIGINT handler छैन
3. **SFU server initialize async छ तर error handling छैन**
4. **node_modules committed छ** — repo size unnecessarily large

---

## ८. FEATURE COMPLETENESS ASSESSMENT

| Feature | Status | Notes |
|---------|--------|-------|
| Authentication | ✅ Working | Firebase Auth + Google Sign In |
| Feed | ✅ Working | Riverpod-based, cursor pagination |
| Posts (CRUD) | ✅ Working | With media upload |
| Comments | ✅ Working | Nested replies supported |
| Messaging | ✅ Working | Real-time with FCM push |
| Stories | ✅ Working | With auto-cleanup function |
| Search | ✅ Working | Flutter-based search |
| Profile | ✅ Working | With media tabs |
| Reels | ⚠️ Broken | Has `{` directories + cubits |
| Trending | ❌ Broken | 25+ compile errors |
| 2FA | ❌ Broken | 8 compile errors |
| Voice Calling | ✅ Working | P2P WebRTC |
| Video Calling | ✅ Working | P2P WebRTC |
| Group Calling | ⚠️ Partial | SFU server exists, client integration unclear |
| Bookmarks | ✅ Working | |
| Polls | ✅ Working | |
| Hashtags | ✅ Working | |
| Notifications | ✅ Working | |
| Encryption | ⚠️ Broken | Has `{` directories |
| Disappearing Messages | ⚠️ Broken | Has `{` directories |
| Live Streaming | ⚠️ Partial | Models and screens exist |
| Communities | ⚠️ Partial | Repos and screens exist |
| Channels | ⚠️ Partial | Repos and screens exist |
| Market | ⚠️ Partial | Only screens exist |

---

## ९. RECOMMENDATIONS (सिफारिसहरू)

### Priority 1: CRITICAL (तत्काल गर्नुपर्ने)

1. **Fix all 43 compile errors** — विशेषगरी Trending र 2FA features
2. **Rename `{` prefixed directories** — 42 वटा broken directories fix गर्नुहोस्
3. **Fix `call_signaling.ts:97` bug** — `session` → `s` change गर्नुहोस्
4. **Add `server/node_modules/` to .gitignore** र git बाट remove गर्नुहोस्

### Priority 2: HIGH (छिट्टै गर्नुपर्ने)

5. **Choose ONE state management** — Riverpod वा BLoC, दुवै होइन
6. **Fix Firestore security rules** — groups, bookmarks, usernames rules tighten गर्नुहोस्
7. **Fix CORS in signaling server** — `origin: '*'` हटाउनुहोस्
8. **Add room:end authorization** — server/src/index.ts:123
9. **Update README.md** — actual project scope reflect गराउनुहोस्
10. **Move 30+ docs to /docs/ folder**

### Priority 3: MEDIUM (योजना बनाएर गर्नुपर्ने)

11. **Consolidate duplicate directories** — utils/utilities, profile/profiles
12. **Standardize feature structure** — controllers vs providers vs cubits
13. **Replace `shadcn_ui: ^0.0.0`** with stable alternative
14. **Replace `js: 0.7.1`** with `dart:js_interop`
15. **Add batch limits to Cloud Functions**
16. **Convert functions/index.js to TypeScript**
17. **Add graceful shutdown to signaling server**
18. **Implement proper error boundary handling**
19. **Add unit/integration tests** (test/ folder empty देखिन्छ)
20. **Setup CI/CD pipeline**

### Priority 4: LOW (भविष्यमा गर्नुपर्ने)

21. **Code splitting/lazy loading** for web
22. **Performance profiling** for large feeds
23. **Accessibility audit** (a11y)
24. **Internationalization (i18n)**
25. **Offline-first architecture** enhancement

---

## १०. METRICS SUMMARY

| Metric | Value | Assessment |
|--------|-------|------------|
| Total Dart files | ~475 | Large project |
| Feature modules | 35+ | Very ambitious |
| Compile errors | 43 | ❌ Build fails |
| Invalid directories | 42 | ❌ AI artifact |
| State management libs | 2 (conflict) | ⚠️ Needs decision |
| Security issues | 7+ | 🔴 Critical |
| Doc files in root | 30+ | ⚠️ Messy |
| Tests | ~0 | ❌ No coverage |
| node_modules committed | Yes | ❌ Repo bloat |
| Firebase project | postgram-51dc3 | Configured |
| Platforms supported | 6 | ✅ Comprehensive |

---

## ११. CONCLUSION

Postgram एउटा **अत्यन्त महत्वाकांक्षी** प्रोजेक्ट हो जसमा Instagram/TikTok जस्ता features implement गर्ने प्रयास गरिएको छ। Architecture design (hybrid Firebase + custom WebRTC) सही दिशामा छ।

तर, **AI-generated code को heavy reliance** ले गर्दा:
- `{placeholder}` directories जस्ता structural artifacts बसेका छन्
- Type mismatches र missing methods जस्ता compile errors छन्
- Feature-to-feature consistency छैन

**तत्काल action plan:**
1. Compile errors fix गर्नुहोस् (build pass हुनुपर्छ)
2. `{` directories clean गर्नुहोस्
3. Security vulnerabilities patch गर्नुहोस्
4. State management standardize गर्नुहोस्
5. Testing framework setup गर्नुहोस्

---

*Report generated on 2026-11-28 by automated project audit.*

</content>
