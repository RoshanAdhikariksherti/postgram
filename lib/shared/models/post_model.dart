import 'package:cloud_firestore/cloud_firestore.dart';

/// A single choice of a poll that is embedded in a post.
class PollOption {
  final String text;
  final int votes;
  final List<String> voterUids;

  const PollOption({
    required this.text,
    this.votes = 0,
    this.voterUids = const [],
  });

  Map<String, dynamic> toMap() {
    return {'text': text, 'votes': votes, 'voterUids': voterUids};
  }

  factory PollOption.fromMap(Map<String, dynamic> map) {
    return PollOption(
      text: map['text'] ?? '',
      votes: (map['votes'] as num?)?.toInt() ?? 0,
      voterUids: List<String>.from(map['voterUids'] ?? []),
    );
  }
}

/// The canonical post document.
///
/// Every post is stored in the `posts` collection with these field names. The
/// reader is tolerant of the legacy field names (`userId`, `caption`,
/// `likeCount`, …) so documents written by older builds keep rendering.
class PostModel {
  final String id;
  final String authorUid;
  final String authorUsername;
  final String authorDisplayName;
  final String? authorPhotoUrl;
  final bool authorIsVerified;
  final String content;
  final String? spoilerText;
  final bool isSensitive;
  final List<String> mediaUrls;
  final String? videoUrl;
  final List<PollOption>? pollOptions;
  final String? pollId;
  final String? pollQuestion;
  /// Expiry of the attached poll, snapshotted at publish time so feeds can
  /// hide the post once the poll ends without reading the polls collection.
  final DateTime? pollEndsAt;
  final List<String> hashtags;
  final List<String> mentions;
  final List<String>? taggedUserIds;
  final List<String> taggedUsernames;
  final String? location;
  final bool isDraft;
  final DateTime? scheduledFor;
  final String? audience;
  /// Snapshot of the viewer uids explicitly allowed to see a restricted
  /// audience post (close friends / custom). Populated at publish time so the
  /// audience-constrained feed/profile queries (`allowedViewerUids arrayContains
  /// viewer`) can surface the post to the granted people.
  final List<String> allowedViewerUids;
  final String? originalPostId;
  final String? groupId;
  final PostModel? originalPost;
  final int likesCount;
  final int commentsCount;
  final int repostsCount;
  final int viewsCount;
  final int saveCount;
  final bool isPinned;
  final List<String> likedByUids;
  final List<String> repostedByUids;
  final DateTime createdAt;
  final DateTime? updatedAt;

  PostModel({
    required this.id,
    required this.authorUid,
    required this.authorUsername,
    required this.authorDisplayName,
    this.authorPhotoUrl,
    this.authorIsVerified = false,
    required this.content,
    this.spoilerText,
    this.isSensitive = false,
    this.mediaUrls = const [],
    this.videoUrl,
    this.pollOptions,
    this.pollId,
    this.pollQuestion,
    this.pollEndsAt,
    this.hashtags = const [],
    this.mentions = const [],
    this.taggedUserIds,
    this.taggedUsernames = const [],
    this.location,
    this.isDraft = false,
    this.scheduledFor,
    this.audience = 'public',
    this.allowedViewerUids = const [],
    this.originalPostId,
    this.groupId,
    this.originalPost,
    this.likesCount = 0,
    this.commentsCount = 0,
    this.repostsCount = 0,
    this.viewsCount = 0,
    this.saveCount = 0,
    this.isPinned = false,
    this.likedByUids = const [],
    this.repostedByUids = const [],
    required this.createdAt,
    this.updatedAt,
  });

  /// Whether the post carries an interactive poll.
  bool get hasPoll => (pollId?.isNotEmpty ?? false);

  /// Whether the post carries media (images or a video).
  bool get hasMedia => mediaUrls.isNotEmpty || (videoUrl?.isNotEmpty ?? false);

  /// A readable creator label for UI; the handle is only a fallback.
  String get displayNameOrUsername => authorDisplayName.trim().isNotEmpty
      ? authorDisplayName.trim()
      : authorUsername;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'authorUid': authorUid,
      'authorUsername': authorUsername,
      'authorDisplayName': authorDisplayName,
      'authorPhotoUrl': authorPhotoUrl,
      'authorIsVerified': authorIsVerified,
      'content': content,
      'spoilerText': spoilerText,
      'isSensitive': isSensitive,
      'mediaUrls': mediaUrls,
      'videoUrl': videoUrl,
      'pollOptions': pollOptions?.map((o) => o.toMap()).toList(),
      'pollId': pollId,
      'pollQuestion': pollQuestion,
      'pollEndsAt': pollEndsAt?.toUtc().toIso8601String(),
      'hashtags': hashtags,
      'mentions': mentions,
      'taggedUserIds': taggedUserIds,
      'taggedUsernames': taggedUsernames,
      'location': location,
      'isDraft': isDraft,
      'scheduledFor': scheduledFor?.toUtc().toIso8601String(),
      'audience': audience,
      'allowedViewerUids': allowedViewerUids,
      'originalPostId': originalPostId,
      'groupId': groupId,
      'likesCount': likesCount,
      'commentsCount': commentsCount,
      'repostsCount': repostsCount,
      'viewsCount': viewsCount,
      'saveCount': saveCount,
      'isPinned': isPinned,
      'likedByUids': likedByUids,
      'repostedByUids': repostedByUids,
      // UTC ISO strings keep the canonical feed field sortable across devices.
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': (updatedAt ?? createdAt).toUtc().toIso8601String(),
    };
  }

  factory PostModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return PostModel.fromMap(data, doc.id);
  }

  factory PostModel.fromMap(Map<String, dynamic> map, String docId) {
    String? optionalString(String key) {
      final value = map[key];
      return value is String ? value : null;
    }

    String stringValue(String key, {String? legacyKey, String fallback = ''}) {
      final value =
          optionalString(key) ??
          (legacyKey == null ? null : optionalString(legacyKey));
      return value ?? fallback;
    }

    int intValue(String key, {String? legacyKey}) {
      final value = map[key] ?? (legacyKey == null ? null : map[legacyKey]);
      if (value is num) return value.toInt();
      if (value is String) return int.tryParse(value) ?? 0;
      return 0;
    }

    bool boolValue(String key, {String? legacyKey}) {
      final value = map[key] ?? (legacyKey == null ? null : map[legacyKey]);
      return value is bool ? value : false;
    }

    List<String> stringList(String key, {String? legacyKey}) {
      final value = map[key] ?? (legacyKey == null ? null : map[legacyKey]);
      if (value is! List) return [];
      return value.map((e) => e.toString()).toList();
    }

    /// Accepts both ISO strings and Firestore timestamps.
    DateTime? dateValue(String key) {
      final value = map[key];
      if (value is Timestamp) return value.toDate();
      if (value is DateTime) return value;
      if (value is String) return DateTime.tryParse(value);
      return null;
    }

    List<String> mediaList() {
      final stored = stringList('mediaUrls');
      if (stored.isNotEmpty) return stored;
      final legacy = optionalString('imageUrl');
      if (legacy == null || legacy.isEmpty) return [];
      return <String>[legacy];
    }

    final authorUsername = stringValue('authorUsername', legacyKey: 'username');
    final storedDisplayName = stringValue(
      'authorDisplayName',
      legacyKey: 'displayName',
    );
    final authorDisplayName = storedDisplayName.trim().isEmpty
        ? authorUsername
        : storedDisplayName;
    final createdAt =
        dateValue('createdAt') ?? dateValue('updatedAt') ?? DateTime.now();

    return PostModel(
      id: docId,
      authorUid: stringValue('authorUid', legacyKey: 'userId'),
      authorUsername: authorUsername,
      authorDisplayName: authorDisplayName,
      authorPhotoUrl:
          optionalString('authorPhotoUrl') ?? optionalString('userAvatar'),
      authorIsVerified: boolValue('authorIsVerified'),
      content: stringValue('content', legacyKey: 'caption'),
      spoilerText: optionalString('spoilerText'),
      isSensitive: boolValue('isSensitive'),
      mediaUrls: mediaList(),
      videoUrl: optionalString('videoUrl'),
      pollOptions: map['pollOptions'] is List
          ? (map['pollOptions'] as List)
                .whereType<Map>()
                .map(
                  (option) =>
                      PollOption.fromMap(Map<String, dynamic>.from(option)),
                )
                .toList()
          : null,
      pollId: optionalString('pollId'),
      pollQuestion: optionalString('pollQuestion'),
      pollEndsAt: dateValue('pollEndsAt'),
      hashtags: stringList('hashtags'),
      mentions: stringList('mentions'),
      taggedUserIds: map['taggedUserIds'] is List
          ? stringList('taggedUserIds')
          : null,
      taggedUsernames: stringList('taggedUsernames'),
      location: optionalString('location'),
      isDraft: boolValue('isDraft'),
      scheduledFor: dateValue('scheduledFor'),
      audience:
          optionalString('audience') ??
          (map['isPublic'] == false ? 'private' : 'public'),
      allowedViewerUids: stringList('allowedViewerUids'),
      originalPostId: optionalString('originalPostId'),
      groupId: optionalString('groupId'),
      likesCount: intValue('likesCount', legacyKey: 'likeCount'),
      commentsCount: intValue('commentsCount', legacyKey: 'commentCount'),
      repostsCount: intValue('repostsCount', legacyKey: 'shareCount'),
      viewsCount: intValue('viewsCount', legacyKey: 'viewCount'),
      saveCount: intValue('saveCount', legacyKey: 'bookmarksCount'),
      isPinned: boolValue('isPinned'),
      likedByUids: stringList('likedByUids', legacyKey: 'likedBy'),
      repostedByUids: stringList('repostedByUids'),
      createdAt: createdAt,
      updatedAt: dateValue('updatedAt'),
    );
  }

  PostModel copyWith({
    String? id,
    String? content,
    String? spoilerText,
    bool? isSensitive,
    List<String>? mediaUrls,
    String? videoUrl,
    List<PollOption>? pollOptions,
    String? pollId,
    String? pollQuestion,
    DateTime? pollEndsAt,
    List<String>? hashtags,
    List<String>? mentions,
    List<String>? taggedUserIds,
    List<String>? taggedUsernames,
    String? location,
    bool? isDraft,
    DateTime? scheduledFor,
    String? audience,
    List<String>? allowedViewerUids,
    String? originalPostId,
    String? groupId,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? likesCount,
    int? commentsCount,
    int? repostsCount,
    int? viewsCount,
    int? saveCount,
    bool? isPinned,
    List<String>? likedByUids,
    List<String>? repostedByUids,
    PostModel? originalPost,
  }) {
    return PostModel(
      id: id ?? this.id,
      authorUid: authorUid,
      authorUsername: authorUsername,
      authorDisplayName: authorDisplayName,
      authorPhotoUrl: authorPhotoUrl,
      authorIsVerified: authorIsVerified,
      content: content ?? this.content,
      spoilerText: spoilerText ?? this.spoilerText,
      isSensitive: isSensitive ?? this.isSensitive,
      mediaUrls: mediaUrls ?? this.mediaUrls,
      videoUrl: videoUrl ?? this.videoUrl,
      pollOptions: pollOptions ?? this.pollOptions,
      pollId: pollId ?? this.pollId,
      pollQuestion: pollQuestion ?? this.pollQuestion,
      pollEndsAt: pollEndsAt ?? this.pollEndsAt,
      hashtags: hashtags ?? this.hashtags,
      mentions: mentions ?? this.mentions,
      taggedUserIds: taggedUserIds ?? this.taggedUserIds,
      taggedUsernames: taggedUsernames ?? this.taggedUsernames,
      location: location ?? this.location,
      isDraft: isDraft ?? this.isDraft,
      scheduledFor: scheduledFor ?? this.scheduledFor,
      audience: audience ?? this.audience,
      allowedViewerUids: allowedViewerUids ?? this.allowedViewerUids,
      originalPostId: originalPostId ?? this.originalPostId,
      groupId: groupId ?? this.groupId,
      originalPost: originalPost ?? this.originalPost,
      likesCount: likesCount ?? this.likesCount,
      commentsCount: commentsCount ?? this.commentsCount,
      repostsCount: repostsCount ?? this.repostsCount,
      viewsCount: viewsCount ?? this.viewsCount,
      saveCount: saveCount ?? this.saveCount,
      isPinned: isPinned ?? this.isPinned,
      likedByUids: likedByUids ?? this.likedByUids,
      repostedByUids: repostedByUids ?? this.repostedByUids,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
