import 'package:postgram/shared/models/story_question_sticker.dart';

enum StoryMediaType { image, video }

class StoryModel {
  final String id;
  final String authorUid;
  final String authorUsername;
  final String authorDisplayName;
  final String? authorPhotoUrl;
  final String mediaUrl;
  final StoryMediaType mediaType;
  final String? caption;
  final String audience;
  final List<String> allowedViewerUids;
  final List<String> viewerUids;
  final StoryQuestionSticker? questionSticker;
  final DateTime createdAt;
  final DateTime expiresAt;

  /// When the story was moved into the archive (null while still active).
  final DateTime? archivedAt;

  /// Snapshot of the author's "save to archive" preference at publish time.
  /// When false, the story is deleted on expiry instead of archived.
  final bool saveToArchive;

  StoryModel({
    required this.id,
    required this.authorUid,
    required this.authorUsername,
    required this.authorDisplayName,
    this.authorPhotoUrl,
    required this.mediaUrl,
    this.mediaType = StoryMediaType.image,
    this.caption,
    this.audience = 'everyone',
    this.allowedViewerUids = const [],
    this.viewerUids = const [],
    this.questionSticker,
    required this.createdAt,
    required this.expiresAt,
    this.archivedAt,
    this.saveToArchive = true,
  });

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
      'mediaUrl': mediaUrl,
      'mediaType': mediaType.name,
      'caption': caption,
      'audience': audience,
      'allowedViewerUids': allowedViewerUids,
      'viewerUids': viewerUids,
      if (questionSticker != null) 'questionSticker': questionSticker!.toMap(),
      'createdAt': createdAt.toIso8601String(),
      'expiresAt': expiresAt.toIso8601String(),
      if (archivedAt != null) 'archivedAt': archivedAt!.toIso8601String(),
      'saveToArchive': saveToArchive,
    };
  }

  factory StoryModel.fromMap(Map<String, dynamic> map, String docId) {
    return StoryModel(
      id: docId,
      authorUid: map['authorUid'] ?? '',
      authorUsername: map['authorUsername'] ?? '',
      authorDisplayName: map['authorDisplayName'] ?? '',
      authorPhotoUrl: map['authorPhotoUrl'],
      mediaUrl: map['mediaUrl'] ?? '',
      mediaType: map['mediaType'] == 'video'
          ? StoryMediaType.video
          : StoryMediaType.image,
      caption: map['caption'],
      audience: map['audience'] ?? 'everyone',
      allowedViewerUids: List<String>.from(map['allowedViewerUids'] ?? []),
      viewerUids: List<String>.from(map['viewerUids'] ?? []),
      questionSticker: map['questionSticker'] is Map
          ? StoryQuestionSticker.fromMap(
              Map<String, dynamic>.from(map['questionSticker'] as Map),
            )
          : null,
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt']) ?? DateTime.now()
          : DateTime.now(),
      expiresAt: map['expiresAt'] != null
          ? DateTime.tryParse(map['expiresAt']) ??
                DateTime.now().add(const Duration(hours: 24))
          : DateTime.now().add(const Duration(hours: 24)),
      archivedAt: _parseDate(map['archivedAt']),
      saveToArchive: map['saveToArchive'] is bool
          ? map['saveToArchive'] as bool
          : true,
    );
  }

  /// Parses a date that may arrive as an ISO string, a Firestore Timestamp
  /// (written by the archive cron via serverTimestamp), or a DateTime.
  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    try {
      final dynamic converted = (value as dynamic).toDate();
      if (converted is DateTime) return converted;
    } catch (_) {
      // Not a Timestamp; fall back to string parsing.
    }
    return DateTime.tryParse(value.toString());
  }

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  bool get isArchived => archivedAt != null;
}
