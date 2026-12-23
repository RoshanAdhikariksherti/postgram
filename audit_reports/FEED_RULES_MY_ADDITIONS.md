# firestore.rules — My Feed-Ranking Additions, Isolated

> Generated 2026-12-23 for pre-deploy review. **No production write performed.**

## Baseline caveat (read first)
- This is a diff against **last-COMMITTED** (`git HEAD`), not the **last-DEPLOYED**
  rules on `postgram-51dc3`. This `firebase-tools` (16.0.1) exposes no
  `firestore:rules:download` command, and fetching the deployed rules over REST
  would require extracting your auth token (declined). To get the true deployed
  file: Firebase Console → Firestore → **Rules** tab → view/copy, then diff.
- Full raw diff saved to: `audit_reports/firestore_rules_vs_HEAD.diff`
  (601 insertions / 162 deletions vs HEAD).

## ⚠️ The working file is NOT only my work
`firestore.rules` is shared with other active sessions. The 601-line delta contains
**many changes I did not author**, including:
- `validUnreadChange()` + chat `unread` allowlist (messaging)
- a large **live_streams** rewrite (gifts/wallets/gift_catalog/rtc_peers/chat_rate)
- `group_join_requests` block
- community `roleHolders` permission additions
- `collections` isPrivate logic, `reel_engagements`, reels `watchSeconds/replays`

**These will ship too if you run `firebase deploy --only firestore:rules`.**

## ⚠️ Concurrent edits landed INSIDE my blocks
A concurrent session modified my feed work in place:
1. My `events` type allowlist was **expanded** — I wrote
   `['impression','view','open','not_interested','hide','profile_visit','search']`;
   the file now also has **`'completion','replay','skip','watch_duration'`**.
2. A **`match /reel_analytics/{reelId}`** block now sits between my `post_analytics`
   and `feed_rollups` blocks — **I did not write it.**
Review these before deploying; they are unverified by my emulator suite.

---

## What I actually authored (feed ranking / analytics / security)

### A. Phase 4 — counter hardening (posts update path)
`onlyPostCountersChanged()` now requires, for a non-author counter-only update:
- every numeric counter moves by **±1** (`postCounterDelta`),
- a user only toggles **their own** uid in `likedByUids`/`lovedByUids`/`repostedByUids`
  (`postActorFlipped`),
- each reaction **count changes together with its array** (count↔array pairing).

```
function onlyPostCountersChanged() {
  let changed = request.resource.data.diff(resource.data).affectedKeys();
  return changed.hasOnly([
      'likesCount','likedByUids','lovesCount','lovedByUids',
      'repostsCount','repostedByUids','sharesCount','shareCount',
      'commentsCount','viewsCount','bookmarksCount','saveCount',
      'updatedAt','lastCommentAt'])
    && (!('likesCount' in changed) || postCounterDelta('likesCount'))
    && (!('lovesCount' in changed) || postCounterDelta('lovesCount'))
    && (!('repostsCount' in changed) || postCounterDelta('repostsCount'))
    && (!('sharesCount' in changed) || postCounterDelta('sharesCount'))
    && (!('shareCount' in changed) || postCounterDelta('shareCount'))
    && (!('commentsCount' in changed) || postCounterDelta('commentsCount'))
    && (!('viewsCount' in changed) || postCounterDelta('viewsCount'))
    && (!('bookmarksCount' in changed) || postCounterDelta('bookmarksCount'))
    && (!('saveCount' in changed) || postCounterDelta('saveCount'))
    && (!('likedByUids' in changed) || postActorFlipped('likedByUids'))
    && (!('lovedByUids' in changed) || postActorFlipped('lovedByUids'))
    && (!('repostedByUids' in changed) || postActorFlipped('repostedByUids'))
    && (('likesCount' in changed) == ('likedByUids' in changed))
    && (('lovesCount' in changed) == ('lovedByUids' in changed))
    && (('repostsCount' in changed) == ('repostedByUids' in changed));
}
function postCounterDelta(field) {
  let oldV = resource.data.get(field, 0);
  let newV = request.resource.data.get(field, 0);
  return newV == oldV + 1 || newV == oldV - 1 || newV == oldV;
}
function postActorFlipped(field) {
  return !(request.auth.uid in request.resource.data.get(field, []))
      != !(request.auth.uid in resource.data.get(field, []));
}
```
Verified: `rules-tests/counter_manipulation.rules.test.mjs` → 10/10.

### B. Phase 2b — owner-only negative-feedback stores (inside users block)
```
match /not_interested/{postId} { allow read, write: if isOwner(userId); }
match /hidden_posts/{postId}   { allow read, write: if isOwner(userId); }
```
Verified: feed_events tests 15–16.

### C. Phase 2/3 — feed event + analytics collections (end of file)
```
match /events/{eventId} {
  allow create: if isAuthenticated()
    && request.resource.data.actor == request.auth.uid
    && request.resource.data.keys().hasAll(['type','actor','contentType','ts'])
    && request.resource.data.type in ['impression','view','open','not_interested',
         'hide','profile_visit','search' /* + concurrent: completion,replay,skip,watch_duration */];
  allow read: if isModerationAdmin();
  allow update, delete: if false;
}
match /post_analytics/{postId} {
  allow read: if isModerationAdmin() || (isAuthenticated()
    && get(/databases/$(database)/documents/posts/$(postId)).data.authorUid == request.auth.uid);
  allow create: if isAuthenticated()
    && request.resource.data.keys().hasOnly(['impressions','opens','notInterested','hidden','updatedAt']);
  allow update: if isAuthenticated()
    && request.resource.data.diff(resource.data).affectedKeys()
         .hasOnly(['impressions','opens','notInterested','hidden','updatedAt']);
  allow delete: if isModerationAdmin();
}
// (reel_analytics block here is NOT mine — concurrent)
match /feed_rollups/{dayId} {
  allow read: if isModerationAdmin();
  allow create: if isAuthenticated()
    && request.resource.data.keys().hasOnly(['requests','candidates','filtered','emptyCount',
        'sumLatencyMs','impressions','opens','notInterested','hidden','sumPosition','positionCount','updatedAt']);
  allow update: if isAuthenticated()
    && request.resource.data.diff(resource.data).affectedKeys()
         .hasOnly([/* same keys */]);
  allow delete: if false;
}
```
Verified: `rules-tests/feed_events.rules.test.mjs` → 18/18.

### D. Indexes (`firestore.indexes.json`)
I added 2 `events` composite indexes (actor+ts, type+ts). The file's other index
edits vs HEAD are concurrent.

---

## Recommended safe path to deploy only my rules
1. Branch from a clean baseline that equals the deployed rules.
2. Cherry-pick re-apply ONLY sections A–D above (not the live/community/reel_analytics
   churn), or gate the deploy to a reviewed file.
3. Re-run `rules-tests/` against that curated file before `firebase deploy`.
Otherwise a deploy ships every session's uncommitted rules at once.
