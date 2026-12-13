enum DiscoverFilter { top, photos, videos }

/// Lightweight models shared by the explore repository and discovery surfaces.
class TrendingTopic {
  const TrendingTopic({
    required this.hashtag,
    required this.description,
    required this.postCount,
  });

  final String hashtag;
  final String description;
  final int postCount;
}

class PopularAccount {
  const PopularAccount({
    required this.uid,
    required this.displayName,
    required this.username,
    this.photoUrl,
    this.isVerified = false,
    required this.followersCount,
  });

  final String uid;
  final String displayName;
  final String username;
  final String? photoUrl;
  final bool isVerified;
  final int followersCount;
}

class DiscoverPost {
  const DiscoverPost({
    required this.id,
    this.imageUrl,
    required this.likeCount,
    this.authorName = '',
    this.authorPhotoUrl,
    this.isVerified = false,
    this.caption = '',
    this.isVideo = false,
  });

  final String id;
  final String? imageUrl;
  final int likeCount;
  final String authorName;
  final String? authorPhotoUrl;
  final bool isVerified;
  final String caption;
  final bool isVideo;
}
