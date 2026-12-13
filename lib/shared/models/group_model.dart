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
  });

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
    );
  }
}
