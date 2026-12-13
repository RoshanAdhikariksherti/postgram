import 'package:cloud_firestore/cloud_firestore.dart';

/// Model for storing post insights and analytics data
class PostInsightsModel {
  final String postId;
  final String authorUid;

  // View metrics
  final int totalViews;
  final int reach;
  final int impressions;

  // Engagement metrics
  final int likes;
  final int comments;
  final int reposts;
  final int shares;
  final int bookmarks;
  final int saves;
  final int reactions;

  // Performance metrics
  final double engagementRate; // Percentage
  final double reachRate; // Percentage
  final double followerGrowth;

  // Audience metrics
  final int newFollowers;
  final int unfollows;
  final int profileVisits;
  final int linkClicks;

  // Time-based metrics
  final Map<String, dynamic> dailyViews;
  final Map<String, dynamic> hourlyEngagement;

  // Demographic data
  final Map<String, dynamic> audienceDemographics;
  final Map<String, dynamic> topLocations;
  final Map<String, dynamic> trafficSources;

  // Content performance
  final String bestTimeToPost;
  final List<String> topHashtags;
  final List<String> topMentions;

  // Sentiment analysis
  final double positiveSentiment;
  final double neutralSentiment;
  final double negativeSentiment;

  // Timeline
  final DateTime createdAt;
  final DateTime lastUpdated;

  // Comparison data
  final double performanceVsAverage; // Percentage (positive means better)
  final String
      performanceCategory; // 'Excellent', 'Good', 'Average', 'Below Average'

  // Content type
  final String contentType; // 'image', 'video', 'text', 'link', etc.

  PostInsightsModel({
    required this.postId,
    required this.authorUid,
    this.totalViews = 0,
    this.reach = 0,
    this.impressions = 0,
    this.likes = 0,
    this.comments = 0,
    this.reposts = 0,
    this.shares = 0,
    this.bookmarks = 0,
    this.saves = 0,
    this.reactions = 0,
    this.engagementRate = 0.0,
    this.reachRate = 0.0,
    this.followerGrowth = 0.0,
    this.newFollowers = 0,
    this.unfollows = 0,
    this.profileVisits = 0,
    this.linkClicks = 0,
    this.dailyViews = const {},
    this.hourlyEngagement = const {},
    this.audienceDemographics = const {},
    this.topLocations = const {},
    this.trafficSources = const {},
    this.bestTimeToPost = '',
    this.topHashtags = const [],
    this.topMentions = const [],
    this.positiveSentiment = 0.0,
    this.neutralSentiment = 0.0,
    this.negativeSentiment = 0.0,
    required this.createdAt,
    DateTime? lastUpdated,
    this.performanceVsAverage = 0.0,
    this.performanceCategory = 'Average',
    this.contentType = 'text',
  }) : lastUpdated = lastUpdated ?? DateTime.now();

  // Create from Firestore document
  factory PostInsightsModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return PostInsightsModel(
      postId: data['postId'] ?? '',
      authorUid: data['authorUid'] ?? '',
      totalViews: data['totalViews'] ?? 0,
      reach: data['reach'] ?? 0,
      impressions: data['impressions'] ?? 0,
      likes: data['likes'] ?? 0,
      comments: data['comments'] ?? 0,
      reposts: data['reposts'] ?? 0,
      shares: data['shares'] ?? 0,
      bookmarks: data['bookmarks'] ?? 0,
      saves: data['saves'] ?? 0,
      reactions: data['reactions'] ?? 0,
      engagementRate: (data['engagementRate'] ?? 0.0).toDouble(),
      reachRate: (data['reachRate'] ?? 0.0).toDouble(),
      followerGrowth: (data['followerGrowth'] ?? 0.0).toDouble(),
      newFollowers: data['newFollowers'] ?? 0,
      unfollows: data['unfollows'] ?? 0,
      profileVisits: data['profileVisits'] ?? 0,
      linkClicks: data['linkClicks'] ?? 0,
      dailyViews: data['dailyViews'] ?? {},
      hourlyEngagement: data['hourlyEngagement'] ?? {},
      audienceDemographics: data['audienceDemographics'] ?? {},
      topLocations: data['topLocations'] ?? {},
      trafficSources: data['trafficSources'] ?? {},
      bestTimeToPost: data['bestTimeToPost'] ?? '',
      topHashtags: List<String>.from(data['topHashtags'] ?? []),
      topMentions: List<String>.from(data['topMentions'] ?? []),
      positiveSentiment: (data['positiveSentiment'] ?? 0.0).toDouble(),
      neutralSentiment: (data['neutralSentiment'] ?? 0.0).toDouble(),
      negativeSentiment: (data['negativeSentiment'] ?? 0.0).toDouble(),
      createdAt:
          DateTime.parse(data['createdAt'] ?? DateTime.now().toIso8601String()),
      lastUpdated: data['lastUpdated'] != null
          ? DateTime.parse(data['lastUpdated'])
          : null,
      performanceVsAverage: (data['performanceVsAverage'] ?? 0.0).toDouble(),
      performanceCategory: data['performanceCategory'] ?? 'Average',
      contentType: data['contentType'] ?? 'text',
    );
  }

  // Convert to Firestore document
  Map<String, dynamic> toFirestore() {
    return {
      'postId': postId,
      'authorUid': authorUid,
      'totalViews': totalViews,
      'reach': reach,
      'impressions': impressions,
      'likes': likes,
      'comments': comments,
      'reposts': reposts,
      'shares': shares,
      'bookmarks': bookmarks,
      'saves': saves,
      'reactions': reactions,
      'engagementRate': engagementRate,
      'reachRate': reachRate,
      'followerGrowth': followerGrowth,
      'newFollowers': newFollowers,
      'unfollows': unfollows,
      'profileVisits': profileVisits,
      'linkClicks': linkClicks,
      'dailyViews': dailyViews,
      'hourlyEngagement': hourlyEngagement,
      'audienceDemographics': audienceDemographics,
      'topLocations': topLocations,
      'trafficSources': trafficSources,
      'bestTimeToPost': bestTimeToPost,
      'topHashtags': topHashtags,
      'topMentions': topMentions,
      'positiveSentiment': positiveSentiment,
      'neutralSentiment': neutralSentiment,
      'negativeSentiment': negativeSentiment,
      'createdAt': createdAt.toIso8601String(),
      'lastUpdated': lastUpdated.toIso8601String(),
      'performanceVsAverage': performanceVsAverage,
      'performanceCategory': performanceCategory,
      'contentType': contentType,
    };
  }

  // Calculate total engagement
  int get totalEngagement =>
      likes + comments + reposts + shares + bookmarks + saves + reactions;

  // Get engagement by type
  Map<String, int> get engagementByType => {
        'likes': likes,
        'comments': comments,
        'reposts': reposts,
        'shares': shares,
        'bookmarks': bookmarks,
        'saves': saves,
        'reactions': reactions,
      };

  // Copy with new values
  PostInsightsModel copyWith({
    String? postId,
    String? authorUid,
    int? totalViews,
    int? reach,
    int? impressions,
    int? likes,
    int? comments,
    int? reposts,
    int? shares,
    int? bookmarks,
    int? saves,
    int? reactions,
    double? engagementRate,
    double? reachRate,
    double? followerGrowth,
    int? newFollowers,
    int? unfollows,
    int? profileVisits,
    int? linkClicks,
    Map<String, dynamic>? dailyViews,
    Map<String, dynamic>? hourlyEngagement,
    Map<String, dynamic>? audienceDemographics,
    Map<String, dynamic>? topLocations,
    Map<String, dynamic>? trafficSources,
    String? bestTimeToPost,
    List<String>? topHashtags,
    List<String>? topMentions,
    double? positiveSentiment,
    double? neutralSentiment,
    double? negativeSentiment,
    DateTime? createdAt,
    DateTime? lastUpdated,
    double? performanceVsAverage,
    String? performanceCategory,
    String? contentType,
  }) {
    return PostInsightsModel(
      postId: postId ?? this.postId,
      authorUid: authorUid ?? this.authorUid,
      totalViews: totalViews ?? this.totalViews,
      reach: reach ?? this.reach,
      impressions: impressions ?? this.impressions,
      likes: likes ?? this.likes,
      comments: comments ?? this.comments,
      reposts: reposts ?? this.reposts,
      shares: shares ?? this.shares,
      bookmarks: bookmarks ?? this.bookmarks,
      saves: saves ?? this.saves,
      reactions: reactions ?? this.reactions,
      engagementRate: engagementRate ?? this.engagementRate,
      reachRate: reachRate ?? this.reachRate,
      followerGrowth: followerGrowth ?? this.followerGrowth,
      newFollowers: newFollowers ?? this.newFollowers,
      unfollows: unfollows ?? this.unfollows,
      profileVisits: profileVisits ?? this.profileVisits,
      linkClicks: linkClicks ?? this.linkClicks,
      dailyViews: dailyViews ?? this.dailyViews,
      hourlyEngagement: hourlyEngagement ?? this.hourlyEngagement,
      audienceDemographics: audienceDemographics ?? this.audienceDemographics,
      topLocations: topLocations ?? this.topLocations,
      trafficSources: trafficSources ?? this.trafficSources,
      bestTimeToPost: bestTimeToPost ?? this.bestTimeToPost,
      topHashtags: topHashtags ?? this.topHashtags,
      topMentions: topMentions ?? this.topMentions,
      positiveSentiment: positiveSentiment ?? this.positiveSentiment,
      neutralSentiment: neutralSentiment ?? this.neutralSentiment,
      negativeSentiment: negativeSentiment ?? this.negativeSentiment,
      createdAt: createdAt ?? this.createdAt,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      performanceVsAverage: performanceVsAverage ?? this.performanceVsAverage,
      performanceCategory: performanceCategory ?? this.performanceCategory,
      contentType: contentType ?? this.contentType,
    );
  }
}

/// Time range for insights
enum InsightsTimeRange {
  last24Hours,
  last7Days,
  last30Days,
  last90Days,
  allTime,
  custom,
}

/// Helper to format numbers with suffixes (K, M, etc.)
class NumberFormatter {
  static String format(int number) {
    if (number >= 1000000) {
      return '${(number / 1000000).toStringAsFixed(1)}M';
    } else if (number >= 1000) {
      return '${(number / 1000).toStringAsFixed(1)}K';
    } else {
      return number.toString();
    }
  }

  static String formatWithDecimals(double number) {
    if (number >= 1000000) {
      return '${(number / 1000000).toStringAsFixed(1)}M';
    } else if (number >= 1000) {
      return '${(number / 1000).toStringAsFixed(1)}K';
    } else {
      return number.toStringAsFixed(1);
    }
  }

  static String formatPercentage(double percentage) {
    return '${percentage.toStringAsFixed(1)}%';
  }
}
