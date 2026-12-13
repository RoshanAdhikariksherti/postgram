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
      return const CreatorDashboardMetrics(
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
        engagementRate: 0,
        weeklyReach: [0, 0, 0, 0, 0, 0, 0],
    reachByDay: [0, 0, 0, 0, 0, 0, 0],
        topContent: [],
        estimatedEarnings: 0,
      );
    }

    final userDoc = await _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .get();
    final userData = userDoc.data() ?? const <String, dynamic>{};

    final postsSnap = await _firestore
        .collection(AppConstants.postsCollection)
        .where('authorUid', isEqualTo: uid)
        .limit(100)
        .get();

    final reelsSnap = await _firestore
        .collection('reels')
        .where('authorUid', isEqualTo: uid)
        .limit(100)
        .get();

    var totalLikes = 0;
    var totalComments = 0;
    var totalReposts = 0;
    var totalReach = 0;
    final weeklyReach = List<int>.filled(7, 0);
  final reachByDay = List<int>.filled(90, 0);
    final items = <CreatorContentItem>[];
    final now = DateTime.now();

    void processDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc, String type) {
      final d = doc.data();
      final likes = (d['likesCount'] ?? d['likeCount'] ?? 0) as num;
      final comments = (d['commentsCount'] ?? d['commentCount'] ?? 0) as num;
      final reposts = (d['repostsCount'] ?? d['repostCount'] ?? 0) as num;
      final views =
          (d['viewsCount'] ?? d['viewCount'] ?? ((likes + comments + reposts) * 8 + 12)) as num;

      final l = likes.toInt();
      final c = comments.toInt();
      final r = reposts.toInt();
      final v = math.max(views.toInt(), l + c + r);

      totalLikes += l;
      totalComments += c;
      totalReposts += r;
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

    final totalEngagements = totalLikes + totalComments + totalReposts;
    final engagementRate =
        totalReach > 0 ? (totalEngagements / totalReach) * 100.0 : 0.0;
    final followersCount = (userData['followersCount'] as num?)?.toInt() ?? 0;
    final followingCount = (userData['followingCount'] as num?)?.toInt() ?? 0;
    final profileVisits = (userData['profileVisitsCount'] as num?)?.toInt() ??
        (followersCount + totalEngagements);
    final estimatedEarnings =
        ((totalReach / 1000.0) * 1.25) + (totalEngagements * 0.02);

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
