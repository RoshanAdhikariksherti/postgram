/// ============================================================================
/// INTEREST MODEL
/// ============================================================================
///
/// Model for user interest topics.
///
/// ============================================================================

class InterestTopic {
  final String id;
  final String name;
  final String icon;
  final String? image;
  final String description;
  final bool isSelected;

  const InterestTopic({
    required this.id,
    required this.name,
    required this.icon,
    this.image,
    this.description = '',
    this.isSelected = false,
  });

  InterestTopic copyWith({
    String? id,
    String? name,
    String? icon,
    String? image,
    String? description,
    bool? isSelected,
  }) {
    return InterestTopic(
      id: id ?? this.id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      image: image ?? this.image,
      description: description ?? this.description,
      isSelected: isSelected ?? this.isSelected,
    );
  }

  /// List of default interest topics
  static const List<InterestTopic> defaultTopics = [
    InterestTopic(
      id: 'technology',
      name: 'Technology',
      icon: '📱',
    ),
    InterestTopic(
      id: 'gaming',
      name: 'Gaming',
      icon: '🎮',
    ),
    InterestTopic(
      id: 'music',
      name: 'Music',
      icon: '🎵',
    ),
    InterestTopic(
      id: 'sports',
      name: 'Sports',
      icon: '⚽',
    ),
    InterestTopic(
      id: 'travel',
      name: 'Travel',
      icon: '✈️',
    ),
    InterestTopic(
      id: 'photography',
      name: 'Photography',
      icon: '📸',
    ),
    InterestTopic(
      id: 'fashion',
      name: 'Fashion',
      icon: '👗',
    ),
    InterestTopic(
      id: 'movies',
      name: 'Movies',
      icon: '🎬',
    ),
    InterestTopic(
      id: 'art',
      name: 'Art',
      icon: '🎨',
    ),
    InterestTopic(
      id: 'fitness',
      name: 'Fitness',
      icon: '💪',
    ),
    InterestTopic(
      id: 'education',
      name: 'Education',
      icon: '📚',
    ),
    InterestTopic(
      id: 'business',
      name: 'Business',
      icon: '💼',
    ),
    InterestTopic(
      id: 'food',
      name: 'Food',
      icon: '🍕',
    ),
    InterestTopic(
      id: 'science',
      name: 'Science',
      icon: '🔬',
    ),
    InterestTopic(
      id: 'entertainment',
      name: 'Entertainment',
      icon: '😄',
    ),
  ];

  /// Convert to JSON
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'icon': icon,
        'image': image,
        'description': description,
        'isSelected': isSelected,
      };

  /// Create from JSON
  factory InterestTopic.fromJson(Map<String, dynamic> json) => InterestTopic(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        icon: json['icon'] as String? ?? '',
        image: json['image'] as String?,
        description: json['description'] as String? ?? '',
        isSelected: json['isSelected'] as bool? ?? false,
      );
}
