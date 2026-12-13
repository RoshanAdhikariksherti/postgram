class ProfileStats {
  final int followers;
  final int following;
  final int posts;

  ProfileStats({
    required this.followers,
    required this.following,
    required this.posts,
  });
}

class Profile {
  final String id;
  final String username;
  final String displayName;
  final String avatar;
  final String? bio;
  final String? location;
  final bool isVerified;
  final ProfileStats stats;
  final bool isFollowing;

  Profile({
    required this.id,
    required this.username,
    required this.displayName,
    required this.avatar,
    this.bio,
    this.location,
    this.isVerified = false,
    required this.stats,
    this.isFollowing = false,
  });
}

// John Doe's profile data
final Profile johnDoeProfile = Profile(
  id: 'john_doe',
  username: '@john_doe',
  displayName: 'John Doe',
  avatar: 'assets/images/john_doe_avatar.jpg',
  bio: 'Exploring the world and sharing the journey. life.',
  location: 'Denver, CO',
  isVerified: true,
  stats: ProfileStats(
    followers: 1284,
    following: 312,
    posts: 96,
  ),
  isFollowing: true,
);
