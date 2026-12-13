class CommunityModel {
  final String id;
  final String name;
  final String description;
  final String? bannerUrl;
  final String ownerUid;
  final List<String> moderatorUids;
  final List<String> memberUids;
  final List<String> topics;
  final bool isPrivate;
  final DateTime createdAt;

  CommunityModel({
    required this.id,
    required this.name,
    required this.description,
    this.bannerUrl,
    required this.ownerUid,
    required this.moderatorUids,
    required this.memberUids,
    required this.topics,
    this.isPrivate = false,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'bannerUrl': bannerUrl,
      'ownerUid': ownerUid,
      'moderatorUids': moderatorUids,
      'memberUids': memberUids,
      'topics': topics,
      'isPrivate': isPrivate,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory CommunityModel.fromMap(Map<String, dynamic> map, String docId) {
    return CommunityModel(
      id: docId,
      name: map['name'] ?? '',
      description: map['description'] ?? '',
      bannerUrl: map['bannerUrl'],
      ownerUid: map['ownerUid'] ?? '',
      moderatorUids: List<String>.from(map['moderatorUids'] ?? []),
      memberUids: List<String>.from(map['memberUids'] ?? []),
      topics: List<String>.from(map['topics'] ?? []),
      isPrivate: map['isPrivate'] ?? false,
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt']) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
