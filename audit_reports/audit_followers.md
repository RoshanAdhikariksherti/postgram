# audit_followers.md — Followers / social graph module (READ-ONLY)

Doc paths: `users/{uid}/followers`, `users/{uid}/following`, `users/{uid}/follow_requests` (const `followRequestsCollection='follow_requests'`, `app_constants.dart:75`).

## Status table
| Screen | Route | Reachable | Status |
|---|---|---|---|
| FollowersScreen | /profile/:uid/followers (`app_router:674`), /followers (`:692`) | Y (profile:768,245; profile_settings:117) | **COMPLETE** |
| FollowingScreen | /profile/:uid/following (`:681`), /following (`:818`) | `:681` Y; `:818` debug-only | **COMPLETE** (orphan alias) |
| FollowRequestsScreen | /follow-requests (`:688`) | Y (followers:80, profile:249) | **PARTIAL** (security + copy) |
| MutualFollowersScreen | /profile/:uid/mutual-followers (`:402`), /mutual-followers (`:398`) | `:402` Y; `:398` debug-only | **PARTIAL** (nav bug) |

## Key verified findings (file:line)
- **Follow/unfollow atomicity is CORRECT (verified structure).** `followUser` = single `WriteBatch` writing both sides + both counters (`follow_repository.dart:99-124`: following@113, followers@117, `followingCount`@121, `followersCount`@122, commit@124). `unfollowUser` symmetric (`:153-179`). `approveFollowRequest` updates both collections + both counters atomically (`:200-239`). Private request writes only `follow_requests` doc, no counts (`:88-97`) — correct.
- **VERIFIED SECURITY — `follow_requests` open to all authenticated users.** `firestore.rules:604-608` `match /follow_requests/{requestId} { allow read, write: if isAuthenticated(); }` — **no ownership check**: any signed-in client can read/write ANY account's follow_requests (create/delete/approve), governing the whole accept/reject/cancel flow (`follow_repository.dart:92,205,268,286`).
- **SECURITY — counters client-inflatable.** `firestore.rules:540-548` `allow update: if isOwner(userId) || (isAuthenticated() && affectedKeys.hasOnly(['followersCount','followingCount','updatedAt']))` — any authenticated user can rewrite follower/following counts on any user doc without a relationship write.
- **VERIFIED NAV BUG.** `mutual_followers_screen.dart:307` "View all N mutual followers" pushes `/profile/$_uid/following` (FULL following list) instead of mutuals → wrong destination.
- **Orphan/duplicate routes:** `/mutual-followers` (`:398`) and `/following` (`:818`) referenced only by debug `crosscheck_showcase_screen.dart:506,530`; no prod push. `/followers`@692 & `/following`@818 alias the `/profile/:uid/...` routes. `/mutual-followers` also in `_publicPaths` (`:315`).
- **Dead/duplicate state mgmt:** `followingListProvider` (`following_controller.dart:314-316`) zero references. Two parallel following mechanisms: `followingControllerProvider` (used only by FollowingScreen `:50,63,64`) vs `followingUidsProvider`/`sentFollowRequestsProvider` (`following_provider.dart`, used by discovery/feed/shell) — both hydrate the same `following` collection.
- **Resource leak:** `followingControllerProvider` is a plain `StateNotifierProvider` (NOT autoDispose, `following_controller.dart:106`); `_followingSub` cancelled only on provider drop (`:171-174`), screen never cancels it (`following_screen.dart:55-59`) → subscription lingers after leaving.
- **Race (NEEDS-RUNTIME-TEST):** duplicate-guard `existing=await followingRef.get()` (`follow_repository.dart:85-86`) is read OUTSIDE the batch → rapid double-tap can pass twice before commit.
- **Copy lies:** "Pending requests will expire after 30 days" (`follow_requests_screen.dart:548-549`) — no expiry logic exists. Tab "Pending" shows zero-mutual requests (`:231-233`); header comment `:16` claims a "Hidden" tab not in `_tabs` (`:28`).
- **States:** FollowersScreen loading/empty/no-match (`followers_screen.dart:117-129`); FollowingScreen full incl error+retry (`:324-352`); FollowRequestsScreen loading/empty (`:436-479`); MutualFollowersScreen loading/empty (`:200-220`) but **no error UI** (catch `:56-58` silently hides failures).
- **Theme:** `followers_screen.dart`/`follow_requests_screen.dart` use `DesignTokens.brand` + `Colors.white`/`Colors.red` (no `context.palette`, `:414`/`:379,788,797`); `mutual_followers_screen.dart` mixes palette with literal hex `0xFF0F172A`/`0xFF6D28D9` (`:84,137,205,309`).
- **Indexes:** no composite follow indexes in `firestore.indexes.json` — acceptable, all follow queries are single-field / client-sorted (`follow_repository.dart:377,459-467,521-529,566`). Mutual computation caps at 100 followers/following (`mutual_followers_screen.dart:42-43`) → incomplete beyond 100.

## Verdict
A genuine, functional Firestore social graph with correct dual-side + counter atomicity on follow/unfollow/approve and solid loading/empty/error states — not fake. Not production-hard: **two verified security gaps** (`follow_requests` open to any-auth, free counter writes), a verified navigation bug (MutualFollowers "View all"), debug-only orphan aliases, dead `followingListProvider` + parallel following-state systems, and a non-autoDispose controller leaving a live subscription. Theme debt (DesignTokens/hex) across 3 screens.
