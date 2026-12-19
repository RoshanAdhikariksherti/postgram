import 'package:cloud_firestore/cloud_firestore.dart';

/// Lifetime creator stats ledger.
///
/// When a post, reel or poll is deleted its counters would normally vanish
/// with the document. This ledger stores the cumulative historical numbers
/// under `users/{uid}/creator_stats/lifetime` so Creator Studio keeps showing
/// them after deletion.
class CreatorStatsLedger {
  CreatorStatsLedger._();

  static const String statsCollection = 'creator_stats';
  static const String lifetimeDoc = 'lifetime';

  /// Ledger document reference for [uid].
  static DocumentReference<Map<String, dynamic>> ref(
    FirebaseFirestore firestore,
    String uid,
  ) {
    return firestore
        .collection('users')
        .doc(uid)
        .collection(statsCollection)
        .doc(lifetimeDoc);
  }

  /// Increments applied when a post (or poll's backing post) is deleted.
  /// Posts use `likesCount` / `commentsCount` / `repostsCount` / `viewsCount`
  /// (legacy `shareCount`) plus an optional `reactions` count.
  static Map<String, dynamic> postIncrements(Map<String, dynamic> data) {
    final likes = (data['likesCount'] ?? data['likeCount'] ?? 0) as num;
    final comments =
        (data['commentsCount'] ?? data['commentCount'] ?? 0) as num;
    final reposts = (data['repostsCount'] ?? data['repostCount'] ?? 0) as num;
    final shares = (data['shareCount'] ?? reposts) as num;
    final views = (data['viewsCount'] ?? data['viewCount'] ?? 0) as num;
    final loves = (data['reactions'] ?? data['lovesCount'] ?? 0) as num;
    return _combined(
      likes: likes.toInt(),
      comments: comments.toInt(),
      shares: shares.toInt(),
      reposts: reposts.toInt(),
      views: views.toInt(),
      loves: loves.toInt(),
      deletedPosts: 1,
    );
  }

  /// Increments applied when a reel is deleted. Reels use `likes` /
  /// `comments` / `shares` / `views`.
  static Map<String, dynamic> reelIncrements(Map<String, dynamic> data) {
    final likes = (data['likes'] ?? 0) as num;
    final comments = (data['comments'] ?? 0) as num;
    final shares = (data['shares'] ?? 0) as num;
    final views = (data['views'] ?? data['viewsCount'] ?? 0) as num;
    return _combined(
      likes: likes.toInt(),
      comments: comments.toInt(),
      shares: shares.toInt(),
      views: views.toInt(),
      deletedReels: 1,
    );
  }

  /// Increments applied when a poll is deleted ([totalVotes] votes archived).
  static Map<String, dynamic> pollIncrements(int totalVotes) => {
        'lifetimePollVotes': FieldValue.increment(totalVotes),
        'deletedPolls': FieldValue.increment(1),
        'updatedAt': FieldValue.serverTimestamp(),
      };

  /// Increments applied when a live stream is deleted. The stream's viewer
  /// totals and its gift events/points are archived so they keep showing in
  /// Creator Studio.
  static Map<String, dynamic> liveIncrements({
    int viewers = 0,
    int giftEvents = 0,
    int giftPoints = 0,
  }) =>
      {
        'lifetimeLiveViewers': FieldValue.increment(viewers),
        'lifetimeGiftEvents': FieldValue.increment(giftEvents),
        'lifetimeGiftPoints': FieldValue.increment(giftPoints),
        'deletedLives': FieldValue.increment(1),
        'updatedAt': FieldValue.serverTimestamp(),
      };

  static Map<String, dynamic> _combined({
    int likes = 0,
    int loves = 0,
    int comments = 0,
    int shares = 0,
    int reposts = 0,
    int views = 0,
    int deletedPosts = 0,
    int deletedReels = 0,
  }) {
    return <String, dynamic>{
      'lifetimeLikes': FieldValue.increment(likes),
      'lifetimeLoves': FieldValue.increment(loves),
      'lifetimeComments': FieldValue.increment(comments),
      'lifetimeShares': FieldValue.increment(shares),
      'lifetimeReposts': FieldValue.increment(reposts),
      'lifetimeViews': FieldValue.increment(views),
      'deletedPosts': FieldValue.increment(deletedPosts),
      'deletedReels': FieldValue.increment(deletedReels),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
