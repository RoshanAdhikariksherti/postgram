import 'package:flutter/material.dart';

class LiveSummary {
  final String id;
  final DateTime endedAt;
  final LiveStats stats;
  final BroadcastInfo broadcastInfo;
  final String status;

  LiveSummary({
    required this.id,
    required this.endedAt,
    required this.stats,
    required this.broadcastInfo,
    this.status = 'ended',
  });
}

class LiveStats {
  final int totalViewers;
  final double totalViewersChange;
  final int peakViewers;
  final double peakViewersChange;
  final int comments;
  final double commentsChange;
  final int newFollowers;
  final double newFollowersChange;

  LiveStats({
    required this.totalViewers,
    this.totalViewersChange = 0,
    required this.peakViewers,
    this.peakViewersChange = 0,
    required this.comments,
    this.commentsChange = 0,
    required this.newFollowers,
    this.newFollowersChange = 0,
  });
}

class BroadcastInfo {
  final Duration duration;
  final String averageWatchTime;
  final int totalLikes;
  final double likesPerMinute;
  final int totalGifts;
  final int giftsConvertedToStars;
  final String tag;

  BroadcastInfo({
    required this.duration,
    required this.averageWatchTime,
    required this.totalLikes,
    required this.likesPerMinute,
    required this.totalGifts,
    required this.giftsConvertedToStars,
    this.tag = 'Today',
  });
}

// Sample live summary data matching the image

// Action items
class LiveAction {
  final String id;
  final IconData icon;
  final String title;
  final String subtitle;

  LiveAction({
    required this.id,
    required this.icon,
    required this.title,
    required this.subtitle,
  });
}

final List<LiveAction> liveActions = [
  LiveAction(
    id: 'save_replay',
    icon: Icons.download,
    title: 'Save Replay',
    subtitle: 'Save this live to your device',
  ),
  LiveAction(
    id: 'view_insights',
    icon: Icons.analytics,
    title: 'View Full Insights',
    subtitle: 'See detailed analytics',
  ),
  LiveAction(
    id: 'share_broadcast',
    icon: Icons.share,
    title: 'Share Broadcast',
    subtitle: 'Share to your feed or story',
  ),
];
