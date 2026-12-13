/// Model for user suggestions in the People You May Know feature
class UserSuggestion {
  final String name;
  final String username;
  final String avatar;
  final String bio;
  final String category;
  final bool isVerified;
  final int mutualConnections;
  final List<String> interests;

  UserSuggestion({
    required this.name,
    required this.username,
    required this.avatar,
    required this.bio,
    required this.category,
    this.isVerified = false,
    this.mutualConnections = 0,
    this.interests = const [],
  });
}

/// Sample user suggestions for the People You May Know screen

/// Interest categories for filtering suggestions
final List<String> suggestionCategories = [
  'Suggested for You',
  'Popular Creators',
  'People You May Know',
];
