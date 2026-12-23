import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Category for live streams
enum LiveStreamCategory { forYou, gaming, music, lifestyle, sports, education }

/// Status of a live stream
enum LiveStreamStatus { live, scheduled, ended, cancelled }

/// Model for a live stream
class LiveStreamModel {
  final String id;
  final String hostUid;
  final String hostUsername;
  final String hostDisplayName;
  final String? hostPhotoUrl;
  final String title;
  final String description;
  final LiveStreamCategory category;
  final String? thumbnailUrl;
  final String? streamUrl;
  final int viewerCount;
  final LiveStreamStatus status;
  final DateTime startedAt;
  final DateTime? endedAt;
  final DateTime? scheduledStart;
  final String? streamKey;
  final bool isPrivate;
  final bool allowGifts;
  final bool allowComments;
  final bool saveReplay;
  final int peakViewers;
  final String? roomId;
  final String visualEffectId;

  const LiveStreamModel({
    required this.id,
    required this.hostUid,
    required this.hostUsername,
    required this.hostDisplayName,
    this.hostPhotoUrl,
    required this.title,
    this.description = '',
    required this.category,
    this.thumbnailUrl,
    this.streamUrl,
    this.viewerCount = 0,
    this.status = LiveStreamStatus.live,
    required this.startedAt,
    this.endedAt,
    this.scheduledStart,
    this.streamKey,
    this.isPrivate = false,
    this.allowGifts = true,
    this.allowComments = true,
    this.saveReplay = true,
    this.peakViewers = 0,
    this.roomId,
    this.visualEffectId = 'original',
  });

  static DateTime? _asDateTime(Object? value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return DateTime.tryParse(value.toString());
  }

  /// Create from Firestore
  factory LiveStreamModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return LiveStreamModel(
      id: doc.id,
      hostUid: data['hostUid'] ?? '',
      hostUsername: data['hostUsername'] ?? '',
      hostDisplayName: data['hostDisplayName'] ?? '',
      hostPhotoUrl: data['hostPhotoUrl'],
      title: data['title'] ?? '',
      description: data['description'] ?? '',
      category: LiveStreamCategory.values.firstWhere(
        (e) => e.name == data['category'],
        orElse: () => LiveStreamCategory.forYou,
      ),
      thumbnailUrl: data['thumbnailUrl'],
      streamUrl: data['streamUrl'],
      viewerCount: data['viewerCount'] ?? 0,
      status: LiveStreamStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => LiveStreamStatus.live,
      ),
      startedAt: _asDateTime(data['startedAt']) ?? DateTime.now(),
      endedAt: _asDateTime(data['endedAt']),
      scheduledStart: _asDateTime(data['scheduledStart']),
      streamKey: data['streamKey'],
      isPrivate: data['isPrivate'] ?? false,
      allowGifts: data['allowGifts'] ?? true,
      allowComments: data['allowComments'] ?? true,
      saveReplay: data['saveReplay'] ?? true,
      peakViewers: data['peakViewers'] ?? 0,
      roomId: data['roomId'],
      visualEffectId: data['visualEffectId'] ?? 'original',
    );
  }

  // Convert to Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'hostUid': hostUid,
      'hostUsername': hostUsername,
      'hostDisplayName': hostDisplayName,
      'hostPhotoUrl': hostPhotoUrl,
      'title': title,
      'description': description,
      'category': category.name,
      'thumbnailUrl': thumbnailUrl,
      'streamUrl': streamUrl,
      'viewerCount': viewerCount,
      'status': status.name,
      'startedAt': startedAt.toIso8601String(),
      'endedAt': endedAt?.toIso8601String(),
      'scheduledStart': scheduledStart?.toIso8601String(),
      'streamKey': streamKey,
      'isPrivate': isPrivate,
      'allowGifts': allowGifts,
      'allowComments': allowComments,
      'saveReplay': saveReplay,
      'peakViewers': peakViewers,
      'roomId': roomId,
      'visualEffectId': visualEffectId,
    };
  }

  // Copy with new values
  LiveStreamModel copyWith({
    String? id,
    String? hostUid,
    String? hostUsername,
    String? hostDisplayName,
    String? hostPhotoUrl,
    String? title,
    String? description,
    LiveStreamCategory? category,
    String? thumbnailUrl,
    String? streamUrl,
    int? viewerCount,
    LiveStreamStatus? status,
    DateTime? startedAt,
    DateTime? endedAt,
    DateTime? scheduledStart,
    String? streamKey,
    bool? isPrivate,
    bool? allowGifts,
    bool? allowComments,
    bool? saveReplay,
    int? peakViewers,
    String? roomId,
    String? visualEffectId,
  }) {
    return LiveStreamModel(
      id: id ?? this.id,
      hostUid: hostUid ?? this.hostUid,
      hostUsername: hostUsername ?? this.hostUsername,
      hostDisplayName: hostDisplayName ?? this.hostDisplayName,
      hostPhotoUrl: hostPhotoUrl ?? this.hostPhotoUrl,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      streamUrl: streamUrl ?? this.streamUrl,
      viewerCount: viewerCount ?? this.viewerCount,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      scheduledStart: scheduledStart ?? this.scheduledStart,
      streamKey: streamKey ?? this.streamKey,
      isPrivate: isPrivate ?? this.isPrivate,
      allowGifts: allowGifts ?? this.allowGifts,
      allowComments: allowComments ?? this.allowComments,
      saveReplay: saveReplay ?? this.saveReplay,
      peakViewers: peakViewers ?? this.peakViewers,
      roomId: roomId ?? this.roomId,
      visualEffectId: visualEffectId ?? this.visualEffectId,
    );
  }

  // Get formatted viewer count
  String get formattedViewerCount {
    if (viewerCount >= 1000) {
      return '${(viewerCount / 1000).toStringAsFixed(1)}K';
    }
    return viewerCount.toString();
  }

  // Check if stream is live
  bool get isLive => status == LiveStreamStatus.live;

  // Check if stream is scheduled
  bool get isScheduled => status == LiveStreamStatus.scheduled;

  // Get category display name
  String get categoryDisplayName {
    switch (category) {
      case LiveStreamCategory.forYou:
        return 'For You';
      case LiveStreamCategory.gaming:
        return 'Gaming';
      case LiveStreamCategory.music:
        return 'Music';
      case LiveStreamCategory.lifestyle:
        return 'Lifestyle';
      case LiveStreamCategory.sports:
        return 'Sports';
      case LiveStreamCategory.education:
        return 'Education';
    }
  }

  // Get formatted start time for scheduled streams
  String get formattedStartTime {
    if (scheduledStart != null) {
      final start = scheduledStart!;
      final now = DateTime.now();
      final diff = start.difference(now);
      final hour24 = start.hour;
      final h12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
      final amPm = hour24 >= 12 ? 'PM' : 'AM';
      final clock =
          '$h12:${start.minute.toString().padLeft(2, '0')} $amPm';

      if (diff.isNegative) return 'Starting soon';
      if (diff.inDays == 0) return 'Today • $clock';
      if (diff.inDays == 1) return 'Tomorrow • $clock';
      return '${start.month}/${start.day} • $clock';
    }
    return '';
  }
}

/// Category filter for live streams
class LiveStreamCategoryFilter {
  final LiveStreamCategory category;
  final String displayName;
  final IconData icon;

  const LiveStreamCategoryFilter({
    required this.category,
    required this.displayName,
    required this.icon,
  });

  static const List<LiveStreamCategoryFilter> all = [
    LiveStreamCategoryFilter(
      category: LiveStreamCategory.forYou,
      displayName: 'For You',
      icon: Icons.star_rounded,
    ),
    LiveStreamCategoryFilter(
      category: LiveStreamCategory.gaming,
      displayName: 'Gaming',
      icon: Icons.games_rounded,
    ),
    LiveStreamCategoryFilter(
      category: LiveStreamCategory.music,
      displayName: 'Music',
      icon: Icons.music_note_rounded,
    ),
    LiveStreamCategoryFilter(
      category: LiveStreamCategory.lifestyle,
      displayName: 'Lifestyle',
      icon: Icons.coffee_rounded,
    ),
    LiveStreamCategoryFilter(
      category: LiveStreamCategory.sports,
      displayName: 'Sports',
      icon: Icons.sports_rounded,
    ),
    LiveStreamCategoryFilter(
      category: LiveStreamCategory.education,
      displayName: 'Education',
      icon: Icons.school_rounded,
    ),
  ];
}
