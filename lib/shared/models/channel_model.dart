const List<String> channelCategoryOptions = [
  'Travel',
  'Lifestyle',
  'Food',
  'Technology',
  'Art',
  'Gaming',
  'Music',
  'Sports',
  'Education',
  'Blog',
  'Vlog',
];

String normalizeChannelCategory(String? category) {
  final value = category?.trim().toLowerCase() ?? '';
  if (value.contains('travel')) return 'Travel';
  if (value.contains('lifestyle')) return 'Lifestyle';
  if (value.contains('food') || value.contains('cook')) return 'Food';
  if (value.contains('technology') || value.contains('tech')) {
    return 'Technology';
  }
  if (value.contains('art') || value.contains('design')) return 'Art';
  if (value.contains('gaming') || value.contains('game')) return 'Gaming';
  if (value.contains('music')) return 'Music';
  if (value.contains('sport') || value.contains('fitness')) return 'Sports';
  if (value.contains('education') || value.contains('learn')) return 'Education';
  if (value.contains('vlog') || value.contains('video')) return 'Vlog';
  if (value.contains('blog') || value.contains('writing')) return 'Blog';
  return channelCategoryOptions.contains(category) ? category! : 'Travel';
}

class ChannelModel {
  final String id;
  final String name;
  final String channelUsername;
  final String? description;
  final String? photoUrl;
  final String ownerUid;
  final List<String> adminUids;
  final int subscribersCount;
  final bool isPrivate;
  final DateTime createdAt;
  final String? category;
  final String? website;

  ChannelModel({
    required this.id,
    required this.name,
    required this.channelUsername,
    this.description,
    this.photoUrl,
    required this.ownerUid,
    required this.adminUids,
    this.subscribersCount = 0,
    this.isPrivate = false,
    required this.createdAt,
    this.category,
    this.website,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'channelUsername': channelUsername,
      'description': description,
      'photoUrl': photoUrl,
      'ownerUid': ownerUid,
      'adminUids': adminUids,
      'subscribersCount': subscribersCount,
      'isPrivate': isPrivate,
      'createdAt': createdAt.toIso8601String(),
      if (category != null) 'category': category,
      if (website != null) 'website': website,
    };
  }

  factory ChannelModel.fromMap(Map<String, dynamic> map, String docId) {
    return ChannelModel(
      id: docId,
      name: map['name'] ?? '',
      channelUsername: map['channelUsername'] ?? '',
      description: map['description'],
      photoUrl: map['photoUrl'],
      ownerUid: map['ownerUid'] ?? '',
      adminUids: List<String>.from(map['adminUids'] ?? []),
      subscribersCount: map['subscribersCount'] ?? 0,
      isPrivate: map['isPrivate'] ?? false,
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt']) ?? DateTime.now()
          : DateTime.now(),
      category: map['category'],
      website: map['website'],
    );
  }
}
