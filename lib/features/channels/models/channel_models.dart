import 'package:cloud_firestore/cloud_firestore.dart';

/// Role of a user inside a channel.
///
/// Stored on `channels/{id}/members/{uid}` with the member profile so the
/// members screen can render everyone without extra reads.
enum ChannelRole {
  owner('owner', 'Owner'),
  admin('admin', 'Administrator'),
  moderator('moderator', 'Moderator'),
  member('member', 'Member');

  const ChannelRole(this.id, this.label);

  final String id;
  final String label;

  static ChannelRole parse(dynamic raw) {
    final value = raw?.toString().toLowerCase();
    for (final role in ChannelRole.values) {
      if (role.id == value) return role;
    }
    return ChannelRole.member;
  }

  /// Owners outrank administrators, administrators outrank moderators.
  int get rank => switch (this) {
    ChannelRole.owner => 3,
    ChannelRole.admin => 2,
    ChannelRole.moderator => 1,
    ChannelRole.member => 0,
  };

  bool atLeast(ChannelRole other) => rank >= other.rank;
}

/// How often a member wants to hear from the channel.
enum ChannelNotificationLevel {
  all('all', 'All posts'),
  important('important', 'Important only'),
  mentions('mentions', 'Mentions'),
  none('none', 'Muted');

  const ChannelNotificationLevel(this.id, this.label);

  final String id;
  final String label;

  static ChannelNotificationLevel parse(dynamic raw) {
    final value = raw?.toString().toLowerCase();
    for (final level in ChannelNotificationLevel.values) {
      if (level.id == value) return level;
    }
    return ChannelNotificationLevel.all;
  }
}

/// One `channels/{id}/members/{uid}` document.
class ChannelMember {
  const ChannelMember({
    required this.uid,
    this.displayName = '',
    this.username = '',
    this.photoUrl,
    this.role = ChannelRole.member,
    this.joinedAt,
    this.invitedBy,
    this.notifications = ChannelNotificationLevel.all,
    this.mutedUntil,
    this.mutedReason,
    this.moderatorNote,
  });

  final String uid;
  final String displayName;
  final String username;
  final String? photoUrl;
  final ChannelRole role;
  final DateTime? joinedAt;
  final String? invitedBy;
  final ChannelNotificationLevel notifications;
  final DateTime? mutedUntil;
  final String? mutedReason;
  final String? moderatorNote;

  String get handle {
    if (displayName.trim().isNotEmpty) return displayName.trim();
    if (username.trim().isNotEmpty) return username.trim();
    return uid;
  }

  bool get isMuted => mutedUntil != null && mutedUntil!.isAfter(DateTime.now());

  ChannelMember copyWith({
    String? displayName,
    String? username,
    String? photoUrl,
    ChannelRole? role,
    DateTime? joinedAt,
    String? invitedBy,
    ChannelNotificationLevel? notifications,
    DateTime? mutedUntil,
    String? mutedReason,
    String? moderatorNote,
  }) {
    return ChannelMember(
      uid: uid,
      displayName: displayName ?? this.displayName,
      username: username ?? this.username,
      photoUrl: photoUrl ?? this.photoUrl,
      role: role ?? this.role,
      joinedAt: joinedAt ?? this.joinedAt,
      invitedBy: invitedBy ?? this.invitedBy,
      notifications: notifications ?? this.notifications,
      mutedUntil: mutedUntil ?? this.mutedUntil,
      mutedReason: mutedReason ?? this.mutedReason,
      moderatorNote: moderatorNote ?? this.moderatorNote,
    );
  }

  /// Firestore document body, ready for writes.
  Map<String, dynamic> toMap() => {
    'uid': uid,
    'displayName': displayName,
    'username': username,
    if (photoUrl != null) 'photoUrl': photoUrl,
    'role': role.id,
    'joinedAt': joinedAt == null
        ? FieldValue.serverTimestamp()
        : Timestamp.fromDate(joinedAt!),
    if (invitedBy != null) 'invitedBy': invitedBy,
    'notifications': notifications.id,
    if (mutedUntil != null) 'mutedUntil': Timestamp.fromDate(mutedUntil!),
    if (mutedReason != null) 'mutedReason': mutedReason,
    if (moderatorNote != null) 'moderatorNote': moderatorNote,
  };

  factory ChannelMember.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    return ChannelMember(
      uid: (data['uid'] as String?) ?? doc.id,
      displayName: (data['displayName'] as String?) ?? '',
      username: (data['username'] as String?) ?? '',
      photoUrl: data['photoUrl'] as String?,
      role: ChannelRole.parse(data['role']),
      joinedAt: _date(data['joinedAt']),
      invitedBy: data['invitedBy'] as String?,
      notifications: ChannelNotificationLevel.parse(data['notifications']),
      mutedUntil: _date(data['mutedUntil']),
      mutedReason: data['mutedReason'] as String?,
      moderatorNote: data['moderatorNote'] as String?,
    );
  }
}

/// One `channels/{id}/bans/{uid}` document.
class ChannelBan {
  const ChannelBan({
    required this.uid,
    this.displayName = '',
    this.username = '',
    this.reason,
    this.bannedBy = '',
    this.createdAt,
    this.permanent = true,
    this.expiresAt,
  });

  final String uid;
  final String displayName;
  final String username;
  final String? reason;
  final String bannedBy;
  final DateTime? createdAt;
  final bool permanent;
  final DateTime? expiresAt;

  bool get isActive =>
      permanent || expiresAt == null || expiresAt!.isAfter(DateTime.now());

  String get handle {
    if (displayName.trim().isNotEmpty) return displayName.trim();
    if (username.trim().isNotEmpty) return username.trim();
    return uid;
  }

  Map<String, dynamic> toMap() => {
    'uid': uid,
    'displayName': displayName,
    'username': username,
    if (reason != null) 'reason': reason,
    'bannedBy': bannedBy,
    'createdAt': FieldValue.serverTimestamp(),
    'permanent': permanent,
    if (expiresAt != null) 'expiresAt': Timestamp.fromDate(expiresAt!),
  };

  factory ChannelBan.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    return ChannelBan(
      uid: (data['uid'] as String?) ?? doc.id,
      displayName: (data['displayName'] as String?) ?? '',
      username: (data['username'] as String?) ?? '',
      reason: data['reason'] as String?,
      bannedBy: (data['bannedBy'] as String?) ?? '',
      createdAt: _date(data['createdAt']),
      permanent: data['permanent'] != false,
      expiresAt: _date(data['expiresAt']),
    );
  }
}

/// One `channels/{id}/reports/{reportId}` document (moderation queue).
class ChannelReport {
  const ChannelReport({
    required this.id,
    required this.targetId,
    required this.reporterUid,
    this.targetType = 'post',
    this.targetContent = '',
    this.targetAuthor = '',
    this.reason = 'other',
    this.details = '',
    this.status = 'pending',
    this.priority = 'medium',
    this.createdAt,
    this.reviewedBy,
    this.reviewedAt,
  });

  final String id;

  /// Post document id (or comment id) inside the channel.
  final String targetId;
  final String reporterUid;
  final String targetType;
  final String targetContent;
  final String targetAuthor;
  final String reason;
  final String details;

  /// pending | approved | removed | escalated
  final String status;
  final String priority;
  final DateTime? createdAt;
  final String? reviewedBy;
  final DateTime? reviewedAt;

  bool get isPending => status == 'pending';

  Map<String, dynamic> toMap() => {
    'targetId': targetId,
    'targetType': targetType,
    'targetContent': targetContent,
    'targetAuthor': targetAuthor,
    'reporterUid': reporterUid,
    'reason': reason,
    'details': details,
    'status': status,
    'priority': priority,
    'createdAt': FieldValue.serverTimestamp(),
  };

  factory ChannelReport.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    return ChannelReport(
      id: doc.id,
      targetId: (data['targetId'] as String?) ?? '',
      reporterUid: (data['reporterUid'] as String?) ?? '',
      targetType: (data['targetType'] as String?) ?? 'post',
      targetContent: (data['targetContent'] as String?) ?? '',
      targetAuthor: (data['targetAuthor'] as String?) ?? '',
      reason: (data['reason'] as String?) ?? 'other',
      details: (data['details'] as String?) ?? '',
      status: (data['status'] as String?) ?? 'pending',
      priority: (data['priority'] as String?) ?? 'medium',
      createdAt: _date(data['createdAt']),
      reviewedBy: data['reviewedBy'] as String?,
      reviewedAt: _date(data['reviewedAt']),
    );
  }
}

DateTime? _date(dynamic raw) {
  if (raw is Timestamp) return raw.toDate();
  if (raw is String) return DateTime.tryParse(raw);
  return null;
}
