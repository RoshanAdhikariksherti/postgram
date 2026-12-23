import 'package:postgram/shared/models/story_model.dart';

/// Active stories belonging to a single author, newest first.
class StoryGroup {
  const StoryGroup({required this.authorUid, required this.stories});

  final String authorUid;
  final List<StoryModel> stories;

  StoryModel get latest => stories.first;
}

/// Groups active stories by author and orders each author's stories newest first.
List<StoryGroup> groupStoriesByAuthor(List<StoryModel> stories) {
  final activeStories = stories.where((story) => !story.isExpired).toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  final storiesByAuthor = <String, List<StoryModel>>{};

  for (final story in activeStories) {
    storiesByAuthor
        .putIfAbsent(story.authorUid, () => <StoryModel>[])
        .add(story);
  }

  return storiesByAuthor.entries
      .map((entry) => StoryGroup(authorUid: entry.key, stories: entry.value))
      .toList(growable: false);
}

/// Places the signed-in author's group first without changing recency ordering
/// within the remaining groups.
List<StoryGroup> orderStoryGroups(
    List<StoryGroup> groups, String? currentUserId) {
  if (currentUserId == null || currentUserId.isEmpty) return groups;

  final ownGroup = groups.where((group) => group.authorUid == currentUserId);
  final otherGroups = groups.where(
    (group) => group.authorUid != currentUserId,
  );
  return [...ownGroup, ...otherGroups];
}

extension StoryGroupViewState on StoryGroup {
  bool hasUnviewedStories(String? viewerUid) {
    if (viewerUid == null || viewerUid.isEmpty) return true;
    return stories.any((story) => !story.viewerUids.contains(viewerUid));
  }

  /// Whether any story in this group was shared with the Close Friends audience
  /// — used to render the special close-friends ring color in the rail.
  bool get hasCloseFriendsStory =>
      stories.any((story) => story.audience == 'closeFriends');
}
