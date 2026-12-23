# audit_feed.md — Feed module (READ-ONLY)

## Status table
| Screen | File | Route | Reachable | Status |
|---|---|---|---|---|
| LatestFeedScreen | latest_feed_screen.dart | /home | Y | **PARTIAL** (pagination dead, tabs doc-mismatch) |
| FilterFeedScreen | filter/filter_feed_screen.dart | /filter-feed | Y | **COMPLETE** |
| FollowingPostCard | widgets/following_post_card.dart | — | N | **ORPHAN** (never instantiated) |

## Key verified findings (file:line)
- Real Firestore reads via `feed_repository.dart:90/132/238` (getLatestPosts / getForYouPosts via FeedRanker / getFollowingPosts / getFilteredPosts). No sample/dummy/Future.delayed in module.
- **VERIFIED BUG — feed pagination never triggers:** `feed_provider.dart:128 loadMore()` is defined with a Firestore cursor (`:80`) but **no caller** exists anywhere in `lib` (grep confirmed: reels/profiles/discovery/trending/hashtags call *their own* loadMore; feed's `latestPostsProvider.notifier.loadMore()` is never invoked). `_onScroll` (`latest_feed_screen.dart:79-87`) only toggles a button. → only the first page (~20 posts) ever renders.
- **Tabs DOC-MISMATCH (verified):** docs claim "For you / Latest / Following / Groups". Actual pills (`latest_feed_screen.dart:825-862`) = For You, Following, Polls, #Trending, Channels, Gaming. "Latest" relabeled **#Trending**; **"Groups" has full backend (`getGroupPosts`, `groupPostsProvider`, index) but NO UI tab** → effectively missing. Polls/Channels are client-side toggles over the loaded page, not distinct queries. All tabs live in ONE screen (feedTabProvider), not separate routes.
- States present: loading skeletons `:607-615`, error `:616-626`, empty `:645-660`.
- Actions wired to real transactions: like/love/repost/save `feed_repository.dart:536/594/653/773`; follow via followUserProvider; share/delete/report/mute/snooze `latest_feed_screen.dart:266-451`.
- Rules/indexes OK: posts `firestore.rules:974-986` via `canViewPost`; composite indexes present (`firestore.indexes.json:591,472,489,719,633`).
- Design: mostly tokens; hardcoded `PostgramColors.primaryViolet` (`:686,705`), `Colors.grey` (`:810`), card literals (`feed_post_card.dart:408,436`).
- Effects: `PressScale` tabs (`:916`), `ReactionBurst` (`feed_post_card.dart:118,399`). No HeroMedia.
- Quality: ScrollController disposed `:73-77`, mounted guards, null-safe parsing (`feed_post_model.dart:502-542`).
- FilterFeedScreen (COMPLETE): real reads `filter_feed_screen.dart:16-31`, persists `saveFeedFilter` `:80-97`, drives `filtered_feed_provider.dart:54`. "Mockup #2" `:33` is a design-ref comment, not mock data.

## Verdict
Feed core is real (not UI-only) but **PARTIAL**: the headline infinite-scroll silently does nothing, and the advertised tab set doesn't match code (Groups tab missing). FilterFeedScreen is complete.
