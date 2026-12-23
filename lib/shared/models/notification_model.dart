enum NotificationType { follow, like, comment, repost, mention, call, liveInvite, live, system }

class NotificationModel {
  final String id;
  final String targetUid;
  final String actorUid;
  final String actorUsername;
  final String actorDisplayName;
  final String? actorPhotoUrl;
  final NotificationType type;
  final String? postId;

  /// In-app route to open when the notification is tapped (e.g. `/reels/xxx`,
  /// `/messaging/chat/xxx`). Falls back to the details screen when null.
  final String? targetPath;
  final String? previewText;
  final bool isRead;
  final DateTime createdAt;

  const NotificationModel({
    required this.id,
    required this.targetUid,
    required this.actorUid,
    required this.actorUsername,
    required this.actorDisplayName,
    this.actorPhotoUrl,
    required this.type,
    this.postId,
    this.targetPath,
    this.previewText,
    this.isRead = false,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'targetUid': targetUid,
        'actorUid': actorUid,
        'actorUsername': actorUsername,
        'actorDisplayName': actorDisplayName,
        'actorPhotoUrl': actorPhotoUrl,
        'type': type.name,
        'postId': postId,
        'targetPath': targetPath,
        'previewText': previewText,
        'isRead': isRead,
        'createdAt': createdAt.toIso8601String(),
      };

  factory NotificationModel.fromMap(Map<String, dynamic> map, String id) {
    return NotificationModel(
      id: id,
      targetUid: map['targetUid'] as String? ?? '',
      actorUid: map['actorUid'] as String? ?? '',
      actorUsername: map['actorUsername'] as String? ?? '',
      actorDisplayName: map['actorDisplayName'] as String? ?? '',
      actorPhotoUrl: map['actorPhotoUrl'] as String?,
      type: NotificationType.values.firstWhere(
        (t) => t.name == map['type'],
        orElse: () => NotificationType.system,
      ),
      postId: map['postId'] as String?,
      targetPath: map['targetPath'] as String?,
      previewText: map['previewText'] as String?,
      isRead: map['isRead'] as bool? ?? false,
      createdAt: DateTime.tryParse(map['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
