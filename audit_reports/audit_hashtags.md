# audit_hashtags.md — Hashtags feature (READ-ONLY)

Backend real Firestore: `hashtag_repository.dart:49-88` queries `posts` with `.where('audience','public').where('hashtags', arrayContains: value)` for both `name` and `#name` (`:57-66`), dedups by id, sorts in memory. Top-level `hashtags/{id}` catalogue + `hashtags/{id}/followers/{userId}` (`firestore.rules:2713-2727`). No `Future.delayed`/dummy/TODO.

## Status table
| Screen | file | route | reachable | status |
|---|---|---|---|---|
| HashtagDetailScreen | hashtag_detail_screen.dart:46 | /hashtag/:name (`app_router.dart:552`) | Y (`text_parser.dart:41`; `post_text.dart:52`; `post_detail_screen.dart:446`; `reels_feed_screen.dart:1143`; `responsive_shell.dart:1095`) | COMPLETE (functional) |
| HashtagSuggestionsScreen | lib/screens/hashtag_suggestions_screen.dart:22 | /hashtags (`app_router.dart:982`) | Y (`profile_screen.dart:269`) | PARTIAL (picker return value orphaned) |
| TrendingHashtagsScreen | trending/screens/trending_hashtags_screen.dart:11 | /trending-hashtags (`app_router.dart:1814`) | **ORPHAN** — only router + dev gallery `crosscheck_showcase_screen.dart:377` | ORPHAN / dead-link |
| SearchHashtagsDarkScreen | search/screens/search_hashtags_dark_screen.dart:16 | /search-hashtags (`app_router.dart:1844`) | **ORPHAN + broken inbound** — sole link `search_results_media_screen.dart:152` pushes `/search-hashtags-dark` (NO route) | ORPHAN + dead route |

## Key verified findings (file:line)
- **VERIFIED — dead route `/search-hashtags-dark`.** `search_results_media_screen.dart:152` pushes a path with no `GoRoute`; only `/search-hashtags` (`app_router.dart:1844`) exists → GoRouter throws at runtime on tap. (Consistent with the search-module audit.)
- **VERIFIED — picker contract broken.** `HashtagSuggestionsScreen` returns selected tags via `context.pop(List<String>)` (`hashtag_suggestions_screen.dart:188`), but its only entry (`profile_screen.dart:269`) pushes without awaiting/consuming the result → "Add Selected" is a silent no-op from profile.
- **VERIFIED — two orphan screens.** `/trending-hashtags` and `/search-hashtags` registered but no production inbound nav (only the onboarding showcase references trending).
- **Pagination is limit-widening, not cursor.** `_loadMore` (`hashtag_detail_screen.dart:164`) is wired + called from `_onScroll` (`:112`, listener `:96`), but re-fetches with a larger `limit` and clears+re-adds (`:177-179`); the repository's `lastDocument` param (`hashtag_repository.dart:53`) is **never used** (no `.startAfter`). Works but re-downloads/re-sorts each page. NEEDS-RUNTIME-TEST (perf on large tags).
- **Duplicate hashtag UI** — four screens hand-roll list/card rendering (suggestions, trending, search-dark, `topic_detail_screen.dart`) over the same repo → divergence risk.
- **Error swallowing** — `getHashtag` catch returns bare `HashtagModel(name)` (`hashtag_repository.dart:44`); `getPostsForHashtag` catch → fallback → `const []` (`:81-87,118-120`).
- **Localization inconsistency** — suggestions error copy Nepali (`hashtag_suggestions_screen.dart:127-128`) vs English elsewhere. **Model asymmetry** — `HashtagModel.fromFirestore` reads `isFollowing` (`hashtag_model.dart:39`) but `toFirestore` never writes it (`:53-64`). Theme: detail uses `context.palette`; suggestions/trending/search-dark hardcode hex (`hashtag_suggestions_screen.dart:11-14,196,235`; `trending_hashtags_screen.dart:129,178,249,276,290,333,338`; `search_hashtags_dark_screen.dart:333,338`).

## Rules / indexes review
`match /hashtags/{id}` (`firestore.rules:2713-2731`): `read`/`create,update: isAuthenticated()` (`:2713-2715`) — **loose**: any-auth can create/update any catalogue doc, no ownership/content validation; `delete: false`. `match /followers/{userId}` (`:2721-2727`): `read: isAuthenticated()`, `create,delete: isOwner(userId)` — **NO `update`**. `followHashtag` uses `.set()` (`hashtag_repository.dart:138-143`) → a re-follow on an existing doc is an update → **denied** (fresh follows OK). NEEDS-RUNTIME-TEST.
Post-by-tag authorized: `posts allow list: isAuthenticated() && canViewPost(...)` (`firestore.rules:1017`), `canViewPost` true for public (`:510`) ✅.
Indexes (`firestore.indexes.json`): `posts (audience, hashtags CONTAINS)` (`:634-646`) + `(audience, hashtags CONTAINS, createdAt DESC)` (`:648-664`) + fallback `(audience, createdAt)` (`:592-604`) → primary array-contains query fully indexed, fallback rarely triggers. **No missing-index gap.**

## Verdict
The hashtags data layer is **real and functional**: `HashtagDetailScreen`/`HashtagSuggestionsScreen` wired to live Firestore with loading/empty/error, controller disposal, `mounted` guards; rules+indexes support tag→posts. Defects are in the **routing/orchestration layer**: 2 orphan screens, 1 broken inbound route (`/search-hashtags-dark`), unconsumed picker result, plus a `followers` `.set()`-vs-`update` rule gap, limit-widening pagination, silent error swallowing, hardcoded hex (3/4 screens), duplicated UI. Priority fixes: correct `/search-hashtags-dark`→`/search-hashtags`; add/remove trending+search-hashtags entries; consume the `/hashtags` picker; add `update` to the followers rule (or `set(merge:true)`/guard); adopt `context.palette`. Runtime items = NEEDS-RUNTIME-TEST.
