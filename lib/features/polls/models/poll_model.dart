/// ============================================================================
/// POLL MODEL
/// ============================================================================
///
/// Model for polls in Postgram.
///
/// ============================================================================

class PollModel {
  final String id;
  final String userId;
  final String username;
  final String? userAvatar;
  final String question;
  final List<PollOption> options;
  final Duration duration;
  final DateTime createdAt;
  final DateTime endsAt;
  final int totalVotes;
  final int totalComments;
  final bool isMultipleChoice;
  final PollVisibility visibility;

  const PollModel({
    required this.id,
    required this.userId,
    required this.username,
    this.userAvatar,
    required this.question,
    required this.options,
    this.duration = const Duration(hours: 24),
    required this.createdAt,
    required this.endsAt,
    this.totalVotes = 0,
    this.totalComments = 0,
    this.isMultipleChoice = false,
    this.visibility = PollVisibility.public,
  });

  PollModel copyWith({
    String? id,
    String? userId,
    String? username,
    String? userAvatar,
    String? question,
    List<PollOption>? options,
    Duration? duration,
    DateTime? createdAt,
    DateTime? endsAt,
    int? totalVotes,
    int? totalComments,
    bool? isMultipleChoice,
    PollVisibility? visibility,
  }) {
    return PollModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      username: username ?? this.username,
      userAvatar: userAvatar ?? this.userAvatar,
      question: question ?? this.question,
      options: options ?? this.options,
      duration: duration ?? this.duration,
      createdAt: createdAt ?? this.createdAt,
      endsAt: endsAt ?? this.endsAt,
      totalVotes: totalVotes ?? this.totalVotes,
      totalComments: totalComments ?? this.totalComments,
      isMultipleChoice: isMultipleChoice ?? this.isMultipleChoice,
      visibility: visibility ?? this.visibility,
    );
  }

  /// Get time remaining
  String get timeRemaining {
    final now = DateTime.now();
    final difference = endsAt.difference(now);

    if (difference.isNegative) {
      return 'Ended';
    }

    if (difference.inDays > 0) {
      return '${difference.inDays}d ${difference.inHours % 24}h';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ${difference.inMinutes % 60}m';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m';
    } else {
      return 'Ending soon';
    }
  }

  /// Check if poll is expired
  bool get isExpired => DateTime.now().isAfter(endsAt);

  /// Convert to JSON
  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'username': username,
        'userAvatar': userAvatar,
        'question': question,
        'options': options.map((o) => o.toJson()).toList(),
        'duration': duration.inHours,
        'createdAt': createdAt.toIso8601String(),
        'endsAt': endsAt.toIso8601String(),
        'totalVotes': totalVotes,
        'totalComments': totalComments,
        'isMultipleChoice': isMultipleChoice,
        'visibility': visibility.index,
      };

  /// Create from JSON
  factory PollModel.fromJson(Map<String, dynamic> json) => PollModel(
        id: json['id'] as String? ?? '',
        userId: json['userId'] as String? ?? '',
        username: json['username'] as String? ?? '',
        userAvatar: json['userAvatar'] as String?,
        question: json['question'] as String? ?? '',
        options: (json['options'] as List<dynamic>? ?? [])
            .map((o) => PollOption.fromJson(o as Map<String, dynamic>))
            .toList(),
        duration: Duration(hours: json['duration'] as int? ?? 24),
        createdAt: DateTime.parse(
            json['createdAt'] as String? ?? DateTime.now().toIso8601String()),
        endsAt: DateTime.parse(json['endsAt'] as String? ??
            DateTime.now().add(const Duration(hours: 24)).toIso8601String()),
        totalVotes: json['totalVotes'] as int? ?? 0,
        totalComments: json['totalComments'] as int? ?? 0,
        isMultipleChoice: json['isMultipleChoice'] as bool? ?? false,
        visibility: PollVisibility.values[json['visibility'] as int? ?? 0],
      );
}

/// Poll option model
class PollOption {
  final String id;
  final String text;
  final String? emoji;
  final int voteCount;
  final bool isSelected;

  const PollOption({
    required this.id,
    required this.text,
    this.emoji,
    this.voteCount = 0,
    this.isSelected = false,
  });

  PollOption copyWith({
    String? id,
    String? text,
    String? emoji,
    int? voteCount,
    bool? isSelected,
  }) {
    return PollOption(
      id: id ?? this.id,
      text: text ?? this.text,
      emoji: emoji ?? this.emoji,
      voteCount: voteCount ?? this.voteCount,
      isSelected: isSelected ?? this.isSelected,
    );
  }

  /// Get percentage of total votes
  double getPercentage(int totalVotes) {
    if (totalVotes == 0) return 0;
    return (voteCount / totalVotes) * 100;
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'emoji': emoji,
        'voteCount': voteCount,
        'isSelected': isSelected,
      };

  /// Create from JSON
  factory PollOption.fromJson(Map<String, dynamic> json) => PollOption(
        id: json['id'] as String? ?? '',
        text: json['text'] as String? ?? '',
        emoji: json['emoji'] as String?,
        voteCount: json['voteCount'] as int? ?? 0,
        isSelected: json['isSelected'] as bool? ?? false,
      );
}

/// Poll visibility enum
enum PollVisibility {
  public,
  followersOnly,
  mentionedOnly,
}

/// Default poll durations
class PollDuration {
  static const List<Duration> options = [
    Duration(minutes: 5),
    Duration(minutes: 15),
    Duration(minutes: 30),
    Duration(hours: 1),
    Duration(hours: 6),
    Duration(hours: 24),
    Duration(days: 3),
    Duration(days: 7),
  ];

  static String format(Duration duration) {
    if (duration.inDays > 0) {
      return '${duration.inDays} day${duration.inDays > 1 ? 's' : ''}';
    } else if (duration.inHours > 0) {
      return '${duration.inHours} hour${duration.inHours > 1 ? 's' : ''}';
    } else {
      return '${duration.inMinutes} minute${duration.inMinutes > 1 ? 's' : ''}';
    }
  }
}
