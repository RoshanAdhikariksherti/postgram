import 'package:cloud_firestore/cloud_firestore.dart';

enum MessageType { text, image, video, audio, document, location }

class MessageModel {
  final String id;
  final String conversationId;
  final String senderUid;
  final String senderUsername;
  final String senderDisplayName;
  final String? senderPhotoUrl;
  final String content;
  final MessageType type;
  final String? mediaUrl;
  final String? fileName;
  final int? fileSize;
  final double? latitude;
  final double? longitude;
  final String? replyToMessageId;
  final String? replyToText;
  final Map<String, String> reactions; // uid -> emoji
  final List<String> readByUids;
  final bool isEdited;
  final bool isDeleted;
  final bool isPinned;
  final DateTime? expiresAt;
  final String? voiceNoteId;
  final int? voiceNoteDurationSeconds;
  final String? storyId;
  final String? storyMediaUrl;
  final String? storyMediaType;
  final String? storyAuthorName;
  final DateTime createdAt;

  MessageModel({
    required this.id,
    required this.conversationId,
    required this.senderUid,
    required this.senderUsername,
    required this.senderDisplayName,
    this.senderPhotoUrl,
    required this.content,
    this.type = MessageType.text,
    this.mediaUrl,
    this.fileName,
    this.fileSize,
    this.latitude,
    this.longitude,
    this.replyToMessageId,
    this.replyToText,
    this.reactions = const {},
    this.readByUids = const [],
    this.isEdited = false,
    this.isDeleted = false,
    this.isPinned = false,
    this.expiresAt,
    this.voiceNoteId,
    this.voiceNoteDurationSeconds,
    this.storyId,
    this.storyMediaUrl,
    this.storyMediaType,
    this.storyAuthorName,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'conversationId': conversationId,
      'senderUid': senderUid,
      'senderUsername': senderUsername,
      'senderDisplayName': senderDisplayName,
      'senderPhotoUrl': senderPhotoUrl,
      'content': content,
      'type': type.name,
      'mediaUrl': mediaUrl,
      'fileName': fileName,
      'fileSize': fileSize,
      'latitude': latitude,
      'longitude': longitude,
      'replyToMessageId': replyToMessageId,
      'replyToText': replyToText,
      'reactions': reactions,
      'readByUids': readByUids,
      'isEdited': isEdited,
      'isDeleted': isDeleted,
      if (isPinned) 'isPinned': true,
      if (expiresAt != null) 'expiresAt': expiresAt!.toIso8601String(),
      if (voiceNoteId != null) 'voiceNoteId': voiceNoteId,
      if (voiceNoteDurationSeconds != null)
        'voiceNoteDurationSeconds': voiceNoteDurationSeconds,
      if (storyId != null) 'storyId': storyId,
      if (storyMediaUrl != null) 'storyMediaUrl': storyMediaUrl,
      if (storyMediaType != null) 'storyMediaType': storyMediaType,
      if (storyAuthorName != null) 'storyAuthorName': storyAuthorName,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory MessageModel.fromMap(Map<String, dynamic> map, String docId) {
    return MessageModel(
      id: docId,
      conversationId: map['conversationId'] ?? '',
      senderUid: map['senderUid'] ?? '',
      senderUsername: map['senderUsername'] ?? '',
      senderDisplayName: map['senderDisplayName'] ?? '',
      senderPhotoUrl: map['senderPhotoUrl'],
      content: map['content'] ?? '',
      type: MessageType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => MessageType.text,
      ),
      mediaUrl: map['mediaUrl'],
      fileName: map['fileName'],
      fileSize: map['fileSize'],
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      replyToMessageId: map['replyToMessageId'],
      replyToText: map['replyToText'],
      reactions: Map<String, String>.from(map['reactions'] ?? {}),
      readByUids: List<String>.from(map['readByUids'] ?? []),
      isEdited: map['isEdited'] ?? false,
      isDeleted: map['isDeleted'] ?? false,
      isPinned: map['isPinned'] ?? false,
      expiresAt: _readDate(map['expiresAt']),
      voiceNoteId: map['voiceNoteId'] as String?,
      voiceNoteDurationSeconds:
          (map['voiceNoteDurationSeconds'] as num?)?.toInt(),
      storyId: map['storyId'] as String?,
      storyMediaUrl: map['storyMediaUrl'] as String?,
      storyMediaType: map['storyMediaType'] as String?,
      storyAuthorName: map['storyAuthorName'] as String?,
      createdAt: map['createdAt'] != null
          ? _readDate(map['createdAt']) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  MessageModel copyWithId(String newId) {
    return MessageModel(
      id: newId,
      conversationId: conversationId,
      senderUid: senderUid,
      senderUsername: senderUsername,
      senderDisplayName: senderDisplayName,
      senderPhotoUrl: senderPhotoUrl,
      content: content,
      type: type,
      mediaUrl: mediaUrl,
      fileName: fileName,
      fileSize: fileSize,
      latitude: latitude,
      longitude: longitude,
      replyToMessageId: replyToMessageId,
      replyToText: replyToText,
      reactions: reactions,
      readByUids: readByUids,
      isEdited: isEdited,
      isDeleted: isDeleted,
      isPinned: isPinned,
      expiresAt: expiresAt,
      voiceNoteId: voiceNoteId,
      voiceNoteDurationSeconds: voiceNoteDurationSeconds,
      storyId: storyId,
      storyMediaUrl: storyMediaUrl,
      storyMediaType: storyMediaType,
      storyAuthorName: storyAuthorName,
      createdAt: createdAt,
    );
  }

  static DateTime? _readDate(Object? value) {
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
