import 'package:postgram/shared/models/post_model.dart';

/// A poll that is being composed and will be attached to a post.
class PostPollDraft {
  final String question;
  final List<String> options;
  final int durationHours;
  final String visibility;

  const PostPollDraft({
    required this.question,
    required this.options,
    this.durationHours = 24,
    this.visibility = 'public',
  });

  /// The cleaned-up options that are valid for publishing.
  List<String> get cleanedOptions {
    final cleaned = options
        .map((option) => option.trim())
        .where((option) => option.isNotEmpty)
        .toList();
    return cleaned;
  }

  bool get isValid =>
      question.trim().isNotEmpty && cleanedOptions.length >= 2;

  Map<String, dynamic> toMap() => {
        'question': question.trim(),
        'options': cleanedOptions,
        'durationHours': durationHours,
        'visibility': visibility,
      };

  factory PostPollDraft.fromMap(Map<String, dynamic> map) {
    final rawOptions = map['options'];
    return PostPollDraft(
      question: (map['question'] as String?) ?? '',
      options: rawOptions is List
          ? rawOptions.map((option) => option.toString()).toList()
          : [],
      durationHours: (map['durationHours'] as num?)?.toInt() ?? 24,
      visibility: (map['visibility'] as String?) ?? 'public',
    );
  }

  /// Converts the draft into the option list stored on the post document so
  /// the feed can render the poll without an extra read.
  List<PollOption> toPollOptions() => [
        for (var i = 0; i < cleanedOptions.length; i++)
          PollOption(text: cleanedOptions[i]),
      ];
}

/// The complete state of the post composer.
///
/// The snapshot is what gets persisted for drafts and scheduled posts, so any
/// value that survives a restart has to live in this class.
class PostComposerSnapshot {
  final String content;
  final List<String> mediaUrls;
  final String? videoUrl;
  final List<String> hashtags;
  final List<String> mentions;
  final List<String> taggedUserIds;
  final String? location;
  final String audience;
  final DateTime? scheduledFor;
  final bool isSensitive;
  final String? spoilerText;
  final PostPollDraft? poll;

  const PostComposerSnapshot({
    this.content = '',
    this.mediaUrls = const [],
    this.videoUrl,
    this.hashtags = const [],
    this.mentions = const [],
    this.taggedUserIds = const [],
    this.location,
    this.audience = 'public',
    this.scheduledFor,
    this.isSensitive = false,
    this.spoilerText,
    this.poll,
  });

  bool get isEmpty =>
      content.trim().isEmpty &&
      mediaUrls.isEmpty &&
      (videoUrl == null || videoUrl!.isEmpty);

  PostComposerSnapshot copyWith({
    String? content,
    List<String>? mediaUrls,
    String? videoUrl,
    List<String>? hashtags,
    List<String>? mentions,
    List<String>? taggedUserIds,
    String? location,
    String? audience,
    DateTime? scheduledFor,
    bool? isSensitive,
    String? spoilerText,
    PostPollDraft? poll,
  }) {
    return PostComposerSnapshot(
      content: content ?? this.content,
      mediaUrls: mediaUrls ?? this.mediaUrls,
      videoUrl: videoUrl ?? this.videoUrl,
      hashtags: hashtags ?? this.hashtags,
      mentions: mentions ?? this.mentions,
      taggedUserIds: taggedUserIds ?? this.taggedUserIds,
      location: location ?? this.location,
      audience: audience ?? this.audience,
      scheduledFor: scheduledFor ?? this.scheduledFor,
      isSensitive: isSensitive ?? this.isSensitive,
      spoilerText: spoilerText ?? this.spoilerText,
      poll: poll ?? this.poll,
    );
  }

  Map<String, dynamic> toMap() => {
        'content': content,
        'mediaUrls': mediaUrls,
        'videoUrl': videoUrl,
        'hashtags': hashtags,
        'mentions': mentions,
        'taggedUserIds': taggedUserIds,
        'location': location,
        'audience': audience,
        'scheduledFor': scheduledFor?.toUtc().toIso8601String(),
        'isSensitive': isSensitive,
        'spoilerText': spoilerText,
        'poll': poll?.toMap(),
      };

  factory PostComposerSnapshot.fromMap(Map<String, dynamic> map) {
    DateTime? scheduled;
    final rawScheduled = map['scheduledFor'];
    if (rawScheduled is String) {
      scheduled = DateTime.tryParse(rawScheduled);
    } else if (rawScheduled != null) {
      scheduled = DateTime.tryParse(rawScheduled.toString());
    }
    final rawPoll = map['poll'];
    return PostComposerSnapshot(
      content: (map['content'] as String?) ?? '',
      mediaUrls: map['mediaUrls'] is List
          ? (map['mediaUrls'] as List).map((e) => e.toString()).toList()
          : [],
      videoUrl: map['videoUrl'] as String?,
      hashtags: map['hashtags'] is List
          ? (map['hashtags'] as List).map((e) => e.toString()).toList()
          : [],
      mentions: map['mentions'] is List
          ? (map['mentions'] as List).map((e) => e.toString()).toList()
          : [],
      taggedUserIds: map['taggedUserIds'] is List
          ? (map['taggedUserIds'] as List).map((e) => e.toString()).toList()
          : [],
      location: map['location'] as String?,
      audience: (map['audience'] as String?) ?? 'public',
      scheduledFor: scheduled,
      isSensitive: (map['isSensitive'] as bool?) ?? false,
      spoilerText: map['spoilerText'] as String?,
      poll: rawPoll is Map
          ? PostPollDraft.fromMap(Map<String, dynamic>.from(rawPoll))
          : null,
    );
  }
}

/// A post that will be published automatically once its time is reached.
class ScheduledPost {
  final String id;
  final String ownerUid;
  final DateTime scheduledFor;
  final PostComposerSnapshot payload;
  final DateTime createdAt;
  final String status;
  final String ownerUsername;
  final String ownerDisplayName;
  final String? ownerPhotoUrl;

  const ScheduledPost({
    required this.id,
    required this.ownerUid,
    required this.scheduledFor,
    required this.payload,
    required this.createdAt,
    this.status = 'pending',
    this.ownerUsername = '',
    this.ownerDisplayName = '',
    this.ownerPhotoUrl,
  });

  bool get isDue => !scheduledFor.isAfter(DateTime.now());

  bool get isArchived => status == 'archived';

  Map<String, dynamic> toMap() => {
        'ownerUid': ownerUid,
        'scheduledFor': scheduledFor.toUtc().toIso8601String(),
        'payload': payload.toMap(),
        'createdAt': createdAt.toUtc().toIso8601String(),
        'status': status,
        'ownerUsername': ownerUsername,
        'ownerDisplayName': ownerDisplayName,
        'ownerPhotoUrl': ownerPhotoUrl,
      };

  factory ScheduledPost.fromMap(Map<String, dynamic> map, String id) {
    final rawCreated = map['createdAt'];
    final rawScheduled = map['scheduledFor'];
    final rawPayload = map['payload'];
    return ScheduledPost(
      id: id,
      ownerUid: (map['ownerUid'] as String?) ?? '',
      scheduledFor: DateTime.tryParse(rawScheduled?.toString() ?? '') ??
          DateTime.now(),
      payload: rawPayload is Map
          ? PostComposerSnapshot.fromMap(Map<String, dynamic>.from(rawPayload))
          : const PostComposerSnapshot(),
      createdAt: DateTime.tryParse(rawCreated?.toString() ?? '') ??
          DateTime.now(),
      status: (map['status'] as String?) ?? 'pending',
      ownerUsername: (map['ownerUsername'] as String?) ?? '',
      ownerDisplayName: (map['ownerDisplayName'] as String?) ?? '',
      ownerPhotoUrl: map['ownerPhotoUrl'] as String?,
    );
  }
}
