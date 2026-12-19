import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';

final creatorRepositoryProvider = Provider<CreatorRepository>((ref) {
  return CreatorRepository(
    FirebaseFirestore.instance,
    FirebaseAuth.instance,
  );
});

final creatorDashboardProvider =
    FutureProvider.autoDispose<CreatorDashboardMetrics>((ref) {
  return ref.watch(creatorRepositoryProvider).fetchDashboardMetrics();
});

final creatorPayoutSettingsProvider =
    StreamProvider.autoDispose<CreatorPayoutSettings>((ref) {
  return ref.watch(creatorRepositoryProvider).streamPayoutSettings();
});

class CreatorContentItem {
  const CreatorContentItem({
    required this.id,
    required this.title,
    required this.type,
    required this.views,
    required this.likes,
    required this.comments,
    required this.reposts,
    this.thumbnailUrl,
    this.createdAt,
  });

  final String id;
  final String title;
  final String type; // 'Post' | 'Reel'
  final int views;
  final int likes;
  final int comments;
  final int reposts;
  final String? thumbnailUrl;
  final DateTime? createdAt;

  int get totalEngagement => likes + comments + reposts;
}

class CreatorDashboardMetrics {
  const CreatorDashboardMetrics({
    required this.username,
    required this.displayName,
    this.photoUrl,
    required this.followersCount,
    required this.followingCount,
    required this.profileVisits,
    required this.totalPosts,
    required this.totalReels,
    required this.totalReach,
    required this.totalLikes,
    required this.totalComments,
    required this.totalReposts,
    required this.totalViews,
    required this.totalShares,
    required this.totalLoves,
    required this.totalPolls,
    required this.totalPollVotes,
    required this.totalLives,
    required this.liveTotalViewers,
    required this.livePeakViewers,
    required this.giftCount,
    required this.giftPoints,
    required this.archivedViews,
    required this.archivedLikes,
    required this.archivedLoves,
    required this.archivedComments,
    required this.archivedShares,
    required this.archivedPollVotes,
    required this.deletedPosts,
    required this.deletedReels,
    required this.deletedPolls,
    required this.deletedLives,
    required this.archivedGiftPoints,
    required this.archivedLiveViewers,
    required this.engagementRate,
    required this.weeklyReach,
    required this.reachByDay,
    required this.topContent,
    required this.estimatedEarnings,
  });

  final String username;
  final String displayName;
  final String? photoUrl;
  final int followersCount;
  final int followingCount;
  final int profileVisits;
  final int totalPosts;
  final int totalReels;
  final int totalReach;
  final int totalLikes;
  final int totalComments;
  final int totalReposts;
  final int totalViews;
  final int totalShares;
  final int totalLoves;
  final int totalPolls;
  final int totalPollVotes;
  final int totalLives;
  final int liveTotalViewers;
  final int livePeakViewers;
  final int giftCount;
  final int giftPoints;
  /// Historical counters archived from deleted posts/reels/polls
  /// (`users/{uid}/creator_stats/lifetime`). Already included in the totals.
  final int archivedViews;
  final int archivedLikes;
  final int archivedLoves;
  final int archivedComments;
  final int archivedShares;
  final int archivedPollVotes;
  final int deletedPosts;
  final int deletedReels;
  final int deletedPolls;
  final int deletedLives;
  final int archivedGiftPoints;
  final int archivedLiveViewers;
  final double engagementRate;
  final List<int> weeklyReach;
  /// Reach per day, oldest first (90 entries, last = today).
  final List<int> reachByDay;
  final List<CreatorContentItem> topContent;
  final double estimatedEarnings;

  static String formatCompact(num value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}K';
    }
    return value.toInt().toString();
  }
}

class CreatorPayoutSettings {
  const CreatorPayoutSettings({
    this.method = 'Bank Transfer',
    this.accountLabel = '',
    this.minimumThreshold = 50.0,
    this.autoPayout = true,
    this.currency = 'USD',
  });

  final String method;
  final String accountLabel;
  final double minimumThreshold;
  final bool autoPayout;
  final String currency;

  factory CreatorPayoutSettings.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const CreatorPayoutSettings();
    return CreatorPayoutSettings(
      method: (map['method'] ?? 'Bank Transfer').toString(),
      accountLabel: (map['accountLabel'] ?? '').toString(),
      minimumThreshold:
          (map['minimumThreshold'] as num?)?.toDouble() ?? 50.0,
      autoPayout: map['autoPayout'] as bool? ?? true,
      currency: (map['currency'] ?? 'USD').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'method': method,
        'accountLabel': accountLabel,
        'minimumThreshold': minimumThreshold,
        'autoPayout': autoPayout,
        'currency': currency,
        'updatedAt': FieldValue.serverTimestamp(),
      };
}

class CreatorRepository {
  CreatorRepository(this._firestore, this._auth);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  String? get _uid => _auth.currentUser?.uid;

  Future<CreatorDashboardMetrics> fetchDashboardMetrics() async {
    final uid = _uid;
    if (uid == null || uid.isEmpty) {
      return CreatorDashboardMetrics(
        username: 'guest',
        displayName: 'Creator',
        followersCount: 0,
        followingCount: 0,
        profileVisits: 0,
        totalPosts: 0,
        totalReels: 0,
        totalReach: 0,
        totalLikes: 0,
        totalComments: 0,
        totalReposts: 0,
        totalViews: 0,
        totalShares: 0,
        totalLoves: 0,
        totalPolls: 0,
        totalPollVotes: 0,
        totalLives: 0,
        liveTotalViewers: 0,
        livePeakViewers: 0,
        giftCount: 0,
        giftPoints: 0,
        archivedViews: 0,
        archivedLikes: 0,
        archivedLoves: 0,
        archivedComments: 0,
        archivedShares: 0,
        archivedPollVotes: 0,
        deletedPosts: 0,
        deletedReels: 0,
        deletedPolls: 0,
        deletedLives: 0,
        archivedGiftPoints: 0,
        archivedLiveViewers: 0,
        engagementRate: 0,
        weeklyReach: [0, 0, 0, 0, 0, 0, 0],
        reachByDay: List<int>.filled(90, 0),
        topContent: [],
        estimatedEarnings: 0,
      );
    }

    // Posts, reels, lives and polls are independent queries — run them in
    // parallel so the dashboard loads with one round-trip instead of four.
    final Future<QuerySnapshot<Map<String, dynamic>>> postsFuture =
        _firestore
            .collection(AppConstants.postsCollection)
            .where('authorUid', isEqualTo: uid)
            .limit(300)
            .get();
    final Future<QuerySnapshot<Map<String, dynamic>>> reelsFuture =
        _firestore
            .collection('reels')
            .where('authorUid', isEqualTo: uid)
            .limit(300)
            .get();
    final Future<QuerySnapshot<Map<String, dynamic>>> livesFuture =
        _firestore
            .collection('live_streams')
            .where('hostUid', isEqualTo: uid)
            .limit(100)
            .get();
    final Future<QuerySnapshot<Map<String, dynamic>>> pollsFuture =
        _firestore
            .collection('polls')
            .where('userId', isEqualTo: uid)
            .limit(200)
            .get();
    final Future<DocumentSnapshot<Map<String, dynamic>>> ledgerFuture =
        _firestore
            .collection(AppConstants.usersCollection)
            .doc(uid)
            .collection('creator_stats')
            .doc('lifetime')
            .get();
    // Each future was already started above, so awaiting them one-by-one
    // keeps the queries running in parallel while preserving their types.
    final postsSnap = await postsFuture;
    final reelsSnap = await reelsFuture;
    final livesSnap = await livesFuture;
    final pollsSnap = await pollsFuture;
    final ledgerDoc = await ledgerFuture;
    final userDoc = await _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .get();
    final userData = userDoc.data() ?? const <String, dynamic>{};

    final ledgerData = ledgerDoc.data() ?? const <String, dynamic>{};

    var totalLikes = 0;
    var totalComments = 0;
    var totalReposts = 0;
    var totalReach = 0;
    var totalViews = 0;
    var totalShares = 0;
    var totalLoves = 0;
    var liveTotalViewers = 0;
    var livePeakViewers = 0;
    var totalPollVotes = 0;
    var giftCount = 0;
    var giftPoints = 0;
    final weeklyReach = List<int>.filled(7, 0);
    final reachByDay = List<int>.filled(90, 0);
    final items = <CreatorContentItem>[];
    final now = DateTime.now();

    /// Posts store `likesCount` / `commentsCount` / `repostsCount` /
    /// `viewsCount` (with legacy `shareCount`), while reels store `likes` /
    /// `comments` / `shares` / `views` — so the keys differ per type.
    void processDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc, String type) {
      final d = doc.data();
      final num likes;
      final num comments;
      final num reposts;
      final num views;
      final num shares;
      if (type == 'Reel') {        likes = (d['likes'] ?? 0) as num;
        comments = (d['comments'] ?? 0) as num;
        reposts = (d['repostsCount'] ?? 0) as num;
        views = (d['views'] ?? d['viewsCount'] ?? 0) as num;
        shares = (d['shares'] ?? 0) as num;
      } else {
        likes = (d['likesCount'] ?? d['likeCount'] ?? 0) as num;
        comments = (d['commentsCount'] ?? d['commentCount'] ?? 0) as num;
        reposts = (d['repostsCount'] ?? d['repostCount'] ?? 0) as num;
        views = (d['viewsCount'] ?? d['viewCount'] ?? 0) as num;
        shares = (d['shareCount'] ?? d['repostsCount'] ?? 0) as num;
      }
      final loves = (d['reactions'] ?? d['lovesCount'] ?? 0) as num;

      final l = likes.toInt();
      final c = comments.toInt();
      final r = reposts.toInt();
      final sh = math.max(shares.toInt(), r);
      final v = math.max(views.toInt(), l + c + r);

      totalLikes += l;
      totalComments += c;
      totalReposts += r;
      totalShares += sh;
      totalViews += v;
      totalLoves += loves.toInt();
      totalReach += v;

      DateTime? createdAt;
      final rawCreated = d['createdAt'];
      if (rawCreated is Timestamp) {
        createdAt = rawCreated.toDate();
      } else if (rawCreated is String) {
        createdAt = DateTime.tryParse(rawCreated);
      }
      if (createdAt != null) {
        final daysAgo = now.difference(createdAt).inDays;
        if (daysAgo >= 0 && daysAgo < 7) {
          weeklyReach[6 - daysAgo] += v;
        }
        if (daysAgo >= 0 && daysAgo < 90) {
          reachByDay[89 - daysAgo] += v;
        }
      }

      final caption = (d['caption'] ?? d['text'] ?? d['title'] ?? '$type #${doc.id.substring(0, math.min(6, doc.id.length))}')
          .toString()
          .trim();
      final mediaUrls = d['mediaUrls'] is List ? d['mediaUrls'] as List : const [];
      final thumb = (d['thumbnailUrl'] ??
              (mediaUrls.isNotEmpty ? mediaUrls.first : null))
          ?.toString();

      items.add(
        CreatorContentItem(
          id: doc.id,
          title: caption.isEmpty ? 'Untitled $type' : caption,
          type: type,
          views: v,
          likes: l,
          comments: c,
          reposts: r,
          thumbnailUrl: thumb,
          createdAt: createdAt,
        ),
      );
    }

    for (final doc in postsSnap.docs) {
      processDoc(doc, 'Post');
    }
    for (final doc in reelsSnap.docs) {
      processDoc(doc, 'Reel');
    }

    items.sort((a, b) => b.totalEngagement.compareTo(a.totalEngagement));

    // Poll votes.
    for (final doc in pollsSnap.docs) {
      totalPollVotes +=
          ((doc.data()['totalVotes'] as num?)?.toInt() ?? 0);
    }

    // Live stream totals + per-stream gift aggregation (parallel reads).
    for (final doc in livesSnap.docs) {
      final d = doc.data();
      liveTotalViewers += (d['viewerCount'] as num?)?.toInt() ?? 0;
      livePeakViewers = math.max(
        livePeakViewers,
        (d['peakViewers'] as num?)?.toInt() ?? 0,
      );
    }
    if (livesSnap.docs.isNotEmpty) {
      final giftTotals = await Future.wait(
        livesSnap.docs.map((doc) async {
          final gifts = await doc.reference.collection('gifts').get();
          var points = 0;
          for (final gift in gifts.docs) {
            points += (gift.data()['points'] as num?)?.toInt() ?? 0;
          }
          return (gifts.docs.length, points);
        }),
      );
      for (final (count, points) in giftTotals) {
        giftCount += count;
        giftPoints += points;
      }
    }

    // Fold the lifetime ledger (stats of deleted content) into the totals.
    final archivedLikes = (ledgerData['lifetimeLikes'] as num?)?.toInt() ?? 0;
    final archivedLoves = (ledgerData['lifetimeLoves'] as num?)?.toInt() ?? 0;
    final archivedComments =
        (ledgerData['lifetimeComments'] as num?)?.toInt() ?? 0;
    final archivedShares = (ledgerData['lifetimeShares'] as num?)?.toInt() ?? 0;
    final archivedViews = (ledgerData['lifetimeViews'] as num?)?.toInt() ?? 0;
    final archivedPollVotes =
        (ledgerData['lifetimePollVotes'] as num?)?.toInt() ?? 0;
    final archivedGiftPoints =
        (ledgerData['lifetimeGiftPoints'] as num?)?.toInt() ?? 0;
    final archivedLiveViewers =
        (ledgerData['lifetimeLiveViewers'] as num?)?.toInt() ?? 0;
    final archivedGiftEvents =
        (ledgerData['lifetimeGiftEvents'] as num?)?.toInt() ?? 0;
    totalLikes += archivedLikes;
    totalLoves += archivedLoves;
    totalComments += archivedComments;
    totalShares += archivedShares;
    totalViews += archivedViews;
    totalReach += archivedViews;
    totalPollVotes += archivedPollVotes;
    giftPoints += archivedGiftPoints;
    giftCount += archivedGiftEvents;
    liveTotalViewers += archivedLiveViewers;
    final totalEngagementsWithArchive =
        totalLikes + totalComments + totalReposts;
    final engagementRate =
        totalReach > 0 ? (totalEngagementsWithArchive / totalReach) * 100.0 : 0.0;
    final followersCount = (userData['followersCount'] as num?)?.toInt() ?? 0;
    final followingCount = (userData['followingCount'] as num?)?.toInt() ?? 0;
    final profileVisits = (userData['profileVisitsCount'] as num?)?.toInt() ?? 0;
    final estimatedEarnings =
        ((totalReach / 1000.0) * 1.25) + (totalEngagementsWithArchive * 0.02);

    return CreatorDashboardMetrics(
      username: (userData['username'] ?? _auth.currentUser?.displayName ?? 'creator')
          .toString(),
      displayName: (userData['displayName'] ?? 'Creator').toString(),
      photoUrl: userData['photoUrl']?.toString(),
      followersCount: followersCount,
      followingCount: followingCount,
      profileVisits: profileVisits,
      totalPosts: postsSnap.docs.length,
      totalReels: reelsSnap.docs.length,
      totalReach: totalReach,
      totalLikes: totalLikes,
      totalComments: totalComments,
      totalReposts: totalReposts,
      totalViews: totalViews,
      totalShares: totalShares,
      totalLoves: totalLoves,
      totalPolls: pollsSnap.docs.length,
      totalPollVotes: totalPollVotes,
      totalLives: livesSnap.docs.length,
      liveTotalViewers: liveTotalViewers,
      livePeakViewers: livePeakViewers,
      giftCount: giftCount,
      giftPoints: giftPoints,
      archivedViews: archivedViews,
      archivedLikes: archivedLikes,
      archivedLoves: archivedLoves,
      archivedComments: archivedComments,
      archivedShares: archivedShares,
      archivedPollVotes: archivedPollVotes,
      deletedPosts: (ledgerData['deletedPosts'] as num?)?.toInt() ?? 0,
      deletedReels: (ledgerData['deletedReels'] as num?)?.toInt() ?? 0,
      deletedPolls: (ledgerData['deletedPolls'] as num?)?.toInt() ?? 0,
      deletedLives: (ledgerData['deletedLives'] as num?)?.toInt() ?? 0,
      archivedGiftPoints: archivedGiftPoints,
      archivedLiveViewers: archivedLiveViewers,
      engagementRate: engagementRate,
      weeklyReach: weeklyReach,
    reachByDay: reachByDay,
      topContent: items.take(15).toList(),
      estimatedEarnings: estimatedEarnings,
    );
  }

  Stream<CreatorPayoutSettings> streamPayoutSettings() {
    final uid = _uid;
    if (uid == null || uid.isEmpty) {
      return Stream.value(const CreatorPayoutSettings());
    }
    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection('creator_settings')
        .doc('payout')
        .snapshots()
        .map((doc) => CreatorPayoutSettings.fromMap(doc.data()));
  }

  Future<void> savePayoutSettings(CreatorPayoutSettings settings) async {
    final uid = _uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('Sign in to save payout settings.');
    }
    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection('creator_settings')
        .doc('payout')
        .set(settings.toMap(), SetOptions(merge: true));
  }
}
