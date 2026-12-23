import 'package:postgram/features/discovery/models/user_suggestion_model.dart';

/// One hydrated candidate fed into [rankSuggestions].
///
/// Kept as a plain data holder (no Firestore / auth dependency) so the
/// discovery ranking rules can be unit-tested deterministically.
class SuggestionCandidate {
  const SuggestionCandidate({
    required this.uid,
    required this.model,
    this.mutualCount = 0,
    this.interestOverlap = 0,
    this.sharedInterestId,
    this.followers = 0,
  });

  final String uid;
  final UserSuggestionModel model;

  /// How many of the viewer's followed accounts also follow this candidate.
  final int mutualCount;

  /// How many of the viewer's interests this candidate shares.
  final int interestOverlap;

  /// One shared interest id, used to render the "Also into X" label.
  final String? sharedInterestId;

  /// Follower count (fallback ranking signal).
  final int followers;
}

/// Pure, deterministic ranking used by the discovery / find-people feed.
///
/// 1. Drops every candidate whose uid is in [excludeUids] (the viewer themself,
///    already-followed accounts, pending follow requests, blocked accounts).
/// 2. Sorts by mutuals -> interest overlap -> follower count.
/// 3. Tags the dominant [SuggestionReason] and resolves the shared-interest
///    display name via [interestName].
/// 4. Returns at most [limit] models.
///
/// This is the single source of truth for "who is excluded" and "which reason
/// label is shown", so both `getSuggestedUsers` and the tests share it.
List<UserSuggestionModel> rankSuggestions({
  required Iterable<SuggestionCandidate> candidates,
  required Set<String> excludeUids,
  required int limit,
  String? Function(String interestId)? interestName,
}) {
  final pool =
      candidates.where((c) => !excludeUids.contains(c.uid)).toList()
        ..sort((a, b) {
          if (b.mutualCount != a.mutualCount) {
            return b.mutualCount.compareTo(a.mutualCount);
          }
          if (b.interestOverlap != a.interestOverlap) {
            return b.interestOverlap.compareTo(a.interestOverlap);
          }
          return b.followers.compareTo(a.followers);
        });

  final out = <UserSuggestionModel>[];
  for (final c in pool) {
    if (out.length >= limit) break;
    final SuggestionReason reason;
    if (c.mutualCount > 0) {
      reason = SuggestionReason.mutualFriends;
    } else if (c.interestOverlap > 0) {
      reason = SuggestionReason.sharedInterest;
    } else if (c.followers > 0) {
      reason = SuggestionReason.popular;
    } else {
      reason = SuggestionReason.none;
    }

    var model = c.model.copyWith(
      mutualCount: c.mutualCount,
      interestOverlap: c.interestOverlap,
      reason: reason,
    );
    if (reason == SuggestionReason.sharedInterest &&
        c.sharedInterestId != null &&
        interestName != null) {
      model = model.withInterestName(interestName(c.sharedInterestId!));
    }
    out.add(model);
  }
  return out;
}
