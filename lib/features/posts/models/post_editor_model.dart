import 'package:flutter/material.dart';

/// ============================================================================
/// POST EDITOR MODELS
/// ============================================================================
///
/// Data models for post creation and editing.
///
/// ============================================================================

/// Model for post content with formatting
class PostContent {
  final String rawText;
  final List<TextSpan> formattedSpans;
  final List<String> hashtags;
  final List<String> mentions;

  const PostContent({
    this.rawText = '',
    this.formattedSpans = const [],
    this.hashtags = const [],
    this.mentions = const [],
  });

  /// Check if content is empty
  bool get isEmpty => rawText.trim().isEmpty;

  /// Character count
  int get characterCount => rawText.length;

  /// Has hashtags
  bool get hasHashtags => hashtags.isNotEmpty;

  /// Has mentions
  bool get hasMentions => mentions.isNotEmpty;

  /// Copy with new values
  PostContent copyWith({
    String? rawText,
    List<TextSpan>? formattedSpans,
    List<String>? hashtags,
    List<String>? mentions,
  }) {
    return PostContent(
      rawText: rawText ?? this.rawText,
      formattedSpans: formattedSpans ?? this.formattedSpans,
      hashtags: hashtags ?? this.hashtags,
      mentions: mentions ?? this.mentions,
    );
  }
}

/// Format type for text formatting
enum TextFormat {
  bold,
  italic,
  underline,
  bulletedList,
  numberedList,
  link,
  hashtag,
  mention,
}

/// Extension for TextFormat to get display properties
extension TextFormatExtension on TextFormat {
  /// Get the icon for this format
  IconData get icon {
    switch (this) {
      case TextFormat.bold:
        return Icons.format_bold_rounded;
      case TextFormat.italic:
        return Icons.format_italic_rounded;
      case TextFormat.underline:
        return Icons.format_underline_rounded;
      case TextFormat.bulletedList:
        return Icons.format_list_bulleted_rounded;
      case TextFormat.numberedList:
        return Icons.format_list_numbered_rounded;
      case TextFormat.link:
        return Icons.link_rounded;
      case TextFormat.hashtag:
        return Icons.tag_rounded;
      case TextFormat.mention:
        return Icons.alternate_email_rounded;
    }
  }

  /// Get the label for this format
  String get label {
    switch (this) {
      case TextFormat.bold:
        return 'Bold';
      case TextFormat.italic:
        return 'Italic';
      case TextFormat.underline:
        return 'Underline';
      case TextFormat.bulletedList:
        return 'Bulleted List';
      case TextFormat.numberedList:
        return 'Numbered List';
      case TextFormat.link:
        return 'Link';
      case TextFormat.hashtag:
        return 'Hashtag';
      case TextFormat.mention:
        return 'Mention';
    }
  }

  /// Get markdown symbol for this format
  String get markdownSymbol {
    switch (this) {
      case TextFormat.bold:
        return '**';
      case TextFormat.italic:
        return '*';
      case TextFormat.underline:
        return '__';
      case TextFormat.bulletedList:
        return '- ';
      case TextFormat.numberedList:
        return '1. ';
      case TextFormat.link:
        return '[]()';
      case TextFormat.hashtag:
        return '#';
      case TextFormat.mention:
        return '@';
    }
  }
}

/// Audience type for post visibility
enum PostAudience {
  anyone,
  friends,
  followers,
  custom,
  private,
}

/// Extension for PostAudience to get display properties
extension PostAudienceExtension on PostAudience {
  /// Get the display name
  String get displayName {
    switch (this) {
      case PostAudience.anyone:
        return 'Anyone';
      case PostAudience.friends:
        return 'Friends';
      case PostAudience.followers:
        return 'Followers';
      case PostAudience.custom:
        return 'Custom';
      case PostAudience.private:
        return 'Only Me';
    }
  }

  /// Get the icon
  IconData get icon {
    switch (this) {
      case PostAudience.anyone:
        return Icons.public_rounded;
      case PostAudience.friends:
        return Icons.group_rounded;
      case PostAudience.followers:
        return Icons.people_rounded;
      case PostAudience.custom:
        return Icons.settings_rounded;
      case PostAudience.private:
        return Icons.lock_rounded;
    }
  }

  /// Get the description
  String get description {
    switch (this) {
      case PostAudience.anyone:
        return 'Anyone can search for and view this post';
      case PostAudience.friends:
        return 'Only your friends can view this post';
      case PostAudience.followers:
        return 'Only your followers can view this post';
      case PostAudience.custom:
        return 'Custom audience settings';
      case PostAudience.private:
        return 'Only you can view this post';
    }
  }
}

/// Model for post draft
class PostDraft {
  final String? id;
  final String content;
  final List<String> hashtags;
  final List<String> mentions;
  final PostAudience audience;
  final List<String> mediaUrls;
  final DateTime? scheduledTime;
  final bool isPoll;
  final Map<String, dynamic>? pollData;

  const PostDraft({
    this.id,
    this.content = '',
    this.hashtags = const [],
    this.mentions = const [],
    this.audience = PostAudience.anyone,
    this.mediaUrls = const [],
    this.scheduledTime,
    this.isPoll = false,
    this.pollData,
  });

  /// Check if draft is empty
  bool get isEmpty => content.trim().isEmpty && mediaUrls.isEmpty;

  /// Character count
  int get characterCount => content.length;

  /// Has media
  bool get hasMedia => mediaUrls.isNotEmpty;

  /// Copy with new values
  PostDraft copyWith({
    String? id,
    String? content,
    List<String>? hashtags,
    List<String>? mentions,
    PostAudience? audience,
    List<String>? mediaUrls,
    DateTime? scheduledTime,
    bool? isPoll,
    Map<String, dynamic>? pollData,
  }) {
    return PostDraft(
      id: id ?? this.id,
      content: content ?? this.content,
      hashtags: hashtags ?? this.hashtags,
      mentions: mentions ?? this.mentions,
      audience: audience ?? this.audience,
      mediaUrls: mediaUrls ?? this.mediaUrls,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      isPoll: isPoll ?? this.isPoll,
      pollData: pollData ?? this.pollData,
    );
  }

  /// Convert to map for serialization
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'content': content,
      'hashtags': hashtags,
      'mentions': mentions,
      'audience': audience.name,
      'mediaUrls': mediaUrls,
      'scheduledTime': scheduledTime?.toIso8601String(),
      'isPoll': isPoll,
      'pollData': pollData,
    };
  }

  /// Create from map
  factory PostDraft.fromMap(Map<String, dynamic> map) {
    return PostDraft(
      id: map['id'] as String?,
      content: map['content'] as String? ?? '',
      hashtags: (map['hashtags'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      mentions: (map['mentions'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      audience:
          PostAudience.values.byName(map['audience'] as String? ?? 'anyone'),
      mediaUrls: (map['mediaUrls'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      scheduledTime: map['scheduledTime'] != null
          ? DateTime.parse(map['scheduledTime'] as String)
          : null,
      isPoll: map['isPoll'] as bool? ?? false,
      pollData: map['pollData'] as Map<String, dynamic>?,
    );
  }
}
