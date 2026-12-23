class GroupModel {
  final String id;
  final String name;
  final String? description;
  final String? photoUrl;
  final String ownerUid;
  final List<String> adminUids;
  final List<String> memberUids;
  final String? inviteLink;
  final String? lastMessage;
  final DateTime? lastMessageTime;
  final DateTime createdAt;
  final String category;
  final String privacy;
  final String visibility;
  final bool notifyNewMembers;
  final Map<String, dynamic> permissions;

  /// Join policy enforced by Firestore rules (`isGroupJoinable`):
  /// `'open'` lets any signed-in user self-join via the Join button,
  /// `'closed'` restricts joining to admin invitations / invite links only.
  final String joinPolicy;

  /// When true, even open joins require an admin to approve the member.
  final bool memberApproval;

  GroupModel({
    required this.id,
    required this.name,
    this.description,
    this.photoUrl,
    required this.ownerUid,
    required this.adminUids,
    required this.memberUids,
    this.inviteLink,
    this.lastMessage,
    this.lastMessageTime,
    required this.createdAt,
    this.category = 'General',
    this.privacy = 'Public',
    this.visibility = 'Visible',
    this.notifyNewMembers = true,
    this.permissions = const {},
    this.joinPolicy = 'open',
    this.memberApproval = false,
  });

  /// True when a non-member can tap "Join" themselves. Private groups and
  /// approval-gated groups are not open-joinable.
  bool get isOpenJoin => joinPolicy == 'open' && !memberApproval;

  /// True when a non-member should file a join request for admin approval
  /// instead of joining directly.
  bool get allowsJoinRequest => memberApproval;

  bool get isPrivate => privacy == 'Private';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'photoUrl': photoUrl,
      'ownerUid': ownerUid,
      'adminUids': adminUids,
      'memberUids': memberUids,
      'inviteLink': inviteLink,
      'lastMessage': lastMessage,
      'lastMessageTime': lastMessageTime?.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'category': category,
      'privacy': privacy,
      'visibility': visibility,
      'notifyNewMembers': notifyNewMembers,
      'permissions': permissions,
      'joinPolicy': joinPolicy,
      'memberApproval': memberApproval,
    };
  }

  factory GroupModel.fromMap(Map<String, dynamic> map, String docId) {
    return GroupModel(
      id: docId,
      name: map['name'] ?? '',
      description: map['description'],
      photoUrl: map['photoUrl'],
      ownerUid: map['ownerUid'] ?? '',
      adminUids: List<String>.from(map['adminUids'] ?? []),
      memberUids: List<String>.from(map['memberUids'] ?? []),
      inviteLink: map['inviteLink'],
      lastMessage: map['lastMessage'],
      lastMessageTime: map['lastMessageTime'] != null
          ? DateTime.tryParse(map['lastMessageTime'])
          : null,
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt']) ?? DateTime.now()
          : DateTime.now(),
      category: (map['category'] as String?) ?? 'General',
      privacy: (map['privacy'] as String?) ?? 'Public',
      visibility: (map['visibility'] as String?) ?? 'Visible',
      notifyNewMembers: (map['notifyNewMembers'] as bool?) ?? true,
      permissions: map['permissions'] is Map
          ? Map<String, dynamic>.from(map['permissions'] as Map)
          : const {},
      joinPolicy: (map['joinPolicy'] as String?) ??
          // Backfill legacy docs: Private groups were meant to be invite-only.
          ((map['privacy'] as String?) == 'Private' ? 'closed' : 'open'),
      memberApproval: (map['memberApproval'] as bool?) ?? false,
    );
  }
}
