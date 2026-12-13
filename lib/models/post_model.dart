class User {
  final String username;
  final String avatar;
  final String category;
  final bool isVerified;

  User({
    required this.username,
    required this.avatar,
    required this.category,
    this.isVerified = false,
  });
}

class Post {
  final String id;
  final User user;
  final String timestamp;
  final String text;
  final String imageUrl;
  final bool isVideo;
  final int likes;
  final int comments;
  final int shares;
  final bool isRecommended;
  final String? followedBy;

  Post({
    required this.id,
    required this.user,
    required this.timestamp,
    required this.text,
    required this.imageUrl,
    this.isVideo = false,
    this.likes = 0,
    this.comments = 0,
    this.shares = 0,
    this.isRecommended = false,
    this.followedBy,
  });
}

// Sample data matching the image
