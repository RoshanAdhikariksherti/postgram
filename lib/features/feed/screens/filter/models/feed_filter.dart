import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// ============================================================================
/// FEED FILTER MODELS
/// ============================================================================
///
/// Data models for feed filtering functionality.
///
/// ============================================================================

/// Filter options for the feed
@immutable
class FeedFilter {
  final ContentType contentType;
  final DateRange dateRange;
  final List<String> selectedPeople;
  final List<String> selectedHashtags;
  final bool mediaOnly;
  final bool followingOnly;

  const FeedFilter({
    this.contentType = ContentType.all,
    this.dateRange = DateRange.anyTime,
    this.selectedPeople = const [],
    this.selectedHashtags = const [],
    this.mediaOnly = false,
    this.followingOnly = false,
  });

  /// Create a copy with optional fields changed
  FeedFilter copyWith({
    ContentType? contentType,
    DateRange? dateRange,
    List<String>? selectedPeople,
    List<String>? selectedHashtags,
    bool? mediaOnly,
    bool? followingOnly,
  }) {
    return FeedFilter(
      contentType: contentType ?? this.contentType,
      dateRange: dateRange ?? this.dateRange,
      selectedPeople: selectedPeople ?? this.selectedPeople,
      selectedHashtags: selectedHashtags ?? this.selectedHashtags,
      mediaOnly: mediaOnly ?? this.mediaOnly,
      followingOnly: followingOnly ?? this.followingOnly,
    );
  }

  /// Check if any filters are applied
  bool get hasFilters {
    return contentType != ContentType.all ||
        dateRange != DateRange.anyTime ||
        selectedPeople.isNotEmpty ||
        selectedHashtags.isNotEmpty ||
        mediaOnly ||
        followingOnly;
  }

  /// Convert to map for serialization
  Map<String, dynamic> toMap() {
    return {
      'contentType': contentType.name,
      'dateRange': dateRange.name,
      'selectedPeople': selectedPeople,
      'selectedHashtags': selectedHashtags,
      'mediaOnly': mediaOnly,
      'followingOnly': followingOnly,
    };
  }

  /// Create from map
  factory FeedFilter.fromMap(Map<String, dynamic> map) {
    return FeedFilter(
      contentType: ContentType.values.byName(map['contentType'] ?? 'all'),
      dateRange: DateRange.values.byName(map['dateRange'] ?? 'anyTime'),
      selectedPeople:
          (map['selectedPeople'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      selectedHashtags:
          (map['selectedHashtags'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      mediaOnly: map['mediaOnly'] as bool? ?? false,
      followingOnly: map['followingOnly'] as bool? ?? false,
    );
  }

  @override
  String toString() {
    return 'FeedFilter(contentType: $contentType, dateRange: $dateRange, '
        'selectedPeople: $selectedPeople, selectedHashtags: $selectedHashtags, '
        'mediaOnly: $mediaOnly, followingOnly: $followingOnly)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FeedFilter &&
        other.contentType == contentType &&
        other.dateRange == dateRange &&
        listEquals(other.selectedPeople, selectedPeople) &&
        listEquals(other.selectedHashtags, selectedHashtags) &&
        other.mediaOnly == mediaOnly &&
        other.followingOnly == followingOnly;
  }

  @override
  int get hashCode {
    return contentType.hashCode ^
        dateRange.hashCode ^
        selectedPeople.hashCode ^
        selectedHashtags.hashCode ^
        mediaOnly.hashCode ^
        followingOnly.hashCode;
  }
}

/// Content type enum for filtering
enum ContentType { all, text, photos, videos, polls, links }

/// Date range enum for filtering
enum DateRange { anyTime, today, thisWeek, thisMonth }

/// Extension for ContentType to get display name and icon
extension ContentTypeExtension on ContentType {
  /// Get display name for the content type
  String get displayName {
    switch (this) {
      case ContentType.all:
        return 'All';
      case ContentType.text:
        return 'Text';
      case ContentType.photos:
        return 'Photos';
      case ContentType.videos:
        return 'Videos';
      case ContentType.polls:
        return 'Polls';
      case ContentType.links:
        return 'Links';
    }
  }

  /// Get icon for the content type
  IconData get icon {
    switch (this) {
      case ContentType.all:
        return Icons.article_outlined;
      case ContentType.text:
        return Icons.text_snippet_outlined;
      case ContentType.photos:
        return Icons.photo_library_outlined;
      case ContentType.videos:
        return Icons.videocam_outlined;
      case ContentType.polls:
        return Icons.poll_outlined;
      case ContentType.links:
        return Icons.link_outlined;
    }
  }

  /// Get filled icon for the content type
  IconData get filledIcon {
    switch (this) {
      case ContentType.all:
        return Icons.article_rounded;
      case ContentType.text:
        return Icons.text_snippet_rounded;
      case ContentType.photos:
        return Icons.photo_library_rounded;
      case ContentType.videos:
        return Icons.videocam_rounded;
      case ContentType.polls:
        return Icons.poll_rounded;
      case ContentType.links:
        return Icons.link_rounded;
    }
  }
}

/// Extension for DateRange to get display name and icon
extension DateRangeExtension on DateRange {
  /// Get display name for the date range
  String get displayName {
    switch (this) {
      case DateRange.anyTime:
        return 'Any time';
      case DateRange.today:
        return 'Today';
      case DateRange.thisWeek:
        return 'This Week';
      case DateRange.thisMonth:
        return 'This Month';
    }
  }

  /// Get icon for the date range
  IconData get icon {
    switch (this) {
      case DateRange.anyTime:
        return Icons.calendar_today_outlined;
      case DateRange.today:
        return Icons.today_outlined;
      case DateRange.thisWeek:
        return Icons.calendar_view_week_outlined;
      case DateRange.thisMonth:
        return Icons.calendar_month_outlined;
    }
  }

  /// Get filled icon for the date range
  IconData get filledIcon {
    switch (this) {
      case DateRange.anyTime:
        return Icons.calendar_today_rounded;
      case DateRange.today:
        return Icons.today_rounded;
      case DateRange.thisWeek:
        return Icons.calendar_view_week_rounded;
      case DateRange.thisMonth:
        return Icons.calendar_month_rounded;
    }
  }

  /// Get start date for the range (relative to now)
  DateTime? getStartDate() {
    final now = DateTime.now();
    switch (this) {
      case DateRange.anyTime:
        return null; // No start date limit
      case DateRange.today:
        return DateTime(now.year, now.month, now.day);
      case DateRange.thisWeek:
        // Start of week (Monday)
        return now.subtract(Duration(days: now.weekday - 1));
      case DateRange.thisMonth:
        return DateTime(now.year, now.month, 1);
    }
  }

  /// Get end date for the range (always now)
  DateTime getEndDate() {
    return DateTime.now();
  }
}
