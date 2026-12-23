# audit_discovery.md — Discovery module (READ-ONLY)

Find-people / suggestions / popular-accounts / contact-matches. Backed by `users` collection + `discovery_ranking` scorer.

## Status table
| Screen | Route | Reachable | Status |
|---|---|---|---|
| FindPeopleScreen | /find-people (`app_router:607`) | Y (choose_username:550,557; select_interests:214; profile:260; suggested_for_you:169,193) | **COMPLETE** |
| ContactMatchesScreen | /contact-matches (`:611`) | Y (find_people:134; permissions:94) | **COMPLETE** |
| PopularAccountsScreen | /popular-accounts (`:1836`) | Y (home_popular_accounts:163; profile:259) | **COMPLETE** |
| SuggestedForYouScreen | /suggested-for-you (`:1832`) | N (only dev showcase) | **ORPHAN** (duplicate of FindPeople) |
| DiscoveryRepository.getPopularAccountsPage | — | N | **DEAD** (duplicate) |

## Key verified findings (file:line)
- **All four screens read LIVE Firestore — no mock arrays.** FindPeople→`userSuggestionsProvider`/`searchUserSuggestionsProvider`→`DiscoveryRepository.getSuggestedUsers`/`searchUsers` on `users` (`discovery_provider.dart:23-27,125-130`, `discovery_repository.dart:45,271`, `find_people_screen.dart:106-108`). PopularAccounts→`popularAccountsFeedProvider`→`PopularAccountsRepository.getPopularAccountsPage` (`popular_accounts_screen.dart:163`, `popular_accounts_repository.dart:47-68`). For-You scorer pure/testable `discovery_ranking.dart:44-89`, invoked `discovery_repository.dart:223-228`.
- **Contact sync is a REAL plugin, not a stub** (verified): `flutter_contacts` (`contact_sync_repository.dart:4`), real permission request `:61-75`, real `FlutterContacts.getAll` `:78-80`, real Firestore phone match `:94-117`.
- **VERIFIED pagination works here (unlike feed):** PopularAccounts `_onScroll` calls `notifier.loadMore()` near bottom (`popular_accounts_screen.dart:73-84`), cursor `discovery_provider.dart:39,68,85-89`, `startAfterDocument` `popular_accounts_repository.dart:63-65`, `hasMore` `:104`. FindPeople/SuggestedForYou are bounded `limit:10` (`discovery_provider.dart:24-26`, `discovery_repository.dart:45`) — no infinite scroll by design.
- **SECURITY/RULES OK:** `users` read isAuthenticated (`firestore.rules:536`). Contact-sync client writes ARE covered: `users/{uid}/contact_matches/{matchedUid}` `:736-740` (`isOwner && matchedUid!=userId`), `users/{uid}/contact_sync/{stateId}` `:744-748` (`isOwner && stateId=='state'`) — matches repo writes `contact_sync_repository.dart:123-127,166-200`. No uncovered write found.
- **ORPHAN + DUPLICATE:** `suggested_for_you_screen.dart:88` consumes the SAME `userSuggestionsProvider` as FindPeopleScreen (`find_people_screen.dart:107`) but no production `context.push('/suggested-for-you')` — only rendered in dev `crosscheck_showcase_screen.dart:359-360,514-515`. Redundant.
- **DEAD duplicate:** `DiscoveryRepository.getPopularAccountsPage` (`discovery_repository.dart:332-384`) + its `PopularAccountsPage` class (`:402-416`) never called (provider uses `PopularAccountsRepository`). Two same-named `PopularAccountsPage` classes coexist (`discovery_repository.dart:402` vs `popular_accounts_repository.dart:7`) — latent import-ambiguity footgun.
- **Route inconsistency:** FindPeople/ContactMatches navigate to `/profile/{id}` (`find_people_screen.dart:253,278`; `contact_matches_screen.dart:273`) while PopularAccounts/SuggestedForYou navigate to `/user-profile` extra `{uid}` (`popular_accounts_screen.dart:319-321`; `suggested_for_you_screen.dart:372-374`) — two profile-route conventions from one module.
- **States:** all four have loading/error/empty (FindPeople `:197-215`; PopularAccounts `:261-283` + load-more footer `:284,300-308`; SuggestedForYou `:132-176`; ContactMatches `:132-236`).
- **Theme:** ContactMatches fully palette (`:123-272`); FindPeople mixes palette + 5 hex consts `:10-14`; PopularAccounts hex `:235,346-347,475`; SuggestedForYou hex `:87,247,305,353`.
- **Quality:** controllers/scroll disposed (`find_people_screen.dart:32-36`, `popular_accounts_screen.dart:67-71`), mounted guards throughout, no hardcoded uid (`discovery_provider.dart:53,160`), self-guard on follow `:166,187,201`. `ContactMatchesScreen` builds `ContactSyncRepository()` directly (`:17`) — DI inconsistency.
- **Indexes:** no `users` composite index needed — all discovery queries single-field/arrayContainsAny/documentId (`discovery_repository.dart:347-352`, `:278-279,131,186`); code comment documents index-safe design `:322-328`. NEEDS-RUNTIME-TEST: `Verified` `where('isVerified').orderBy(documentId)` (`:343-345`) and `follow_requests` collectionGroup (`:66`).
- **Barrels incomplete:** `screens/screens.dart:2-4` omits ContactMatches; `repositories/repositories.dart:1` omits popular_accounts/contact_sync/ranking; `widgets/widgets.dart:1` empty.

## Verdict
A real, production-grade feature — not a mock shell. Live Firestore on all screens, genuine `flutter_contacts` with permission handling and rule-covered writes, and correctly wired `loadMore` on PopularAccounts. Remaining issues are quality/architecture: SuggestedForYouScreen is an orphan duplicate of FindPeopleScreen; a dead duplicate `getPopularAccountsPage`/`PopularAccountsPage`; hardcoded hex in 3/4 screens; two profile-route conventions; no pagination on the bounded suggest lists (by design).
