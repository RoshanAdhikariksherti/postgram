import 'package:cloud_firestore/cloud_firestore.dart';

/// Disappearing Message Timer Options
enum DisappearingMessageTimer {
  off(0),
  seconds30(30),
  minutes1(60),
  minutes5(5 * 60),
  hours1(60 * 60),
  hours24(24 * 60 * 60),
  days7(7 * 24 * 60 * 60),
  custom(-1),
  ;

  final int seconds;
  const DisappearingMessageTimer(this.seconds);

  // Get from seconds
  static DisappearingMessageTimer fromSeconds(int seconds) {
    for (final timer in values) {
      if (timer.seconds == seconds) {
        return timer;
      }
    }
    return DisappearingMessageTimer.custom;
  }

  // Display name
  String get displayName {
    switch (this) {
      case DisappearingMessageTimer.off:
        return 'Off';
      case DisappearingMessageTimer.seconds30:
        return '30 seconds';
      case DisappearingMessageTimer.minutes1:
        return '1 minute';
      case DisappearingMessageTimer.minutes5:
        return '5 minutes';
      case DisappearingMessageTimer.hours1:
        return '1 hour';
      case DisappearingMessageTimer.hours24:
        return '24 hours';
      case DisappearingMessageTimer.days7:
        return '7 days';
      case DisappearingMessageTimer.custom:
        return 'Custom';
    }
  }

  // Duration
  Duration get duration => Duration(seconds: seconds);
}

/// Disappearing Message Model
class DisappearingMessageModel {
  final String id;
  final String messageId;
  final String conversationId;
  final DateTime disappearsAt;
  final DateTime createdAt;
  final String createdBy;

  DisappearingMessageModel({
    required this.id,
    required this.messageId,
    required this.conversationId,
    required this.disappearsAt,
    required this.createdAt,
    required this.createdBy,
  });

  // Create from Firestore
  factory DisappearingMessageModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return DisappearingMessageModel(
      id: doc.id,
      messageId: data['messageId'] ?? '',
      conversationId: data['conversationId'] ?? '',
      disappearsAt:
          (data['disappearsAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdBy: data['createdBy'] ?? '',
    );
  }

  // Convert to Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'messageId': messageId,
      'conversationId': conversationId,
      'disappearsAt': Timestamp.fromDate(disappearsAt),
      'createdAt': Timestamp.fromDate(createdAt),
      'createdBy': createdBy,
    };
  }

  // Check if message has disappeared
  bool get hasDisappeared => DateTime.now().isAfter(disappearsAt);

  // Check if message is about to disappear (within 1 minute)
  bool get isAboutToDisappear {
    final now = DateTime.now();
    final oneMinute = const Duration(minutes: 1);
    return disappearsAt.isAfter(now) &&
        disappearsAt.difference(now) <= oneMinute;
  }

  // Get time remaining
  Duration get timeRemaining {
    final now = DateTime.now();
    if (disappearsAt.isBefore(now)) {
      return Duration.zero;
    }
    return disappearsAt.difference(now);
  }

  // Get formatted time remaining
  String get formattedTimeRemaining {
    final remaining = timeRemaining;
    if (remaining <= Duration.zero) {
      return 'Disappeared';
    }

    if (remaining.inHours > 0) {
      return '${remaining.inHours}h';
    } else if (remaining.inMinutes > 0) {
      return '${remaining.inMinutes}m';
    } else {
      return '${remaining.inSeconds}s';
    }
  }

  // Copy with new values
  DisappearingMessageModel copyWith({
    String? id,
    String? messageId,
    String? conversationId,
    DateTime? disappearsAt,
    DateTime? createdAt,
    String? createdBy,
  }) {
    return DisappearingMessageModel(
      id: id ?? this.id,
      messageId: messageId ?? this.messageId,
      conversationId: conversationId ?? this.conversationId,
      disappearsAt: disappearsAt ?? this.disappearsAt,
      createdAt: createdAt ?? this.createdAt,
      createdBy: createdBy ?? this.createdBy,
    );
  }

  @override
  String toString() {
    return 'DisappearingMessageModel(id: $id, messageId: $messageId, '
        'conversationId: $conversationId, disappearsAt: $disappearsAt)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DisappearingMessageModel &&
        other.id == id &&
        other.messageId == messageId;
  }

  @override
  int get hashCode => id.hashCode ^ messageId.hashCode;
}

/// Conversation Disappearing Settings
class ConversationDisappearingSettings {
  final String conversationId;
  final DisappearingMessageTimer timer;
  final DateTime? customExpiry;
  final bool isEnabled;
  final DateTime createdAt;
  final String createdBy;

  ConversationDisappearingSettings({
    required this.conversationId,
    required this.timer,
    this.customExpiry,
    required this.isEnabled,
    required this.createdAt,
    required this.createdBy,
  });

  // Default settings (disabled)
  factory ConversationDisappearingSettings.defaultSettings(
      String conversationId) {
    return ConversationDisappearingSettings(
      conversationId: conversationId,
      timer: DisappearingMessageTimer.off,
      isEnabled: false,
      createdAt: DateTime.now(),
      createdBy: '',
    );
  }

  // Create from Firestore
  factory ConversationDisappearingSettings.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ConversationDisappearingSettings(
      conversationId: doc.id,
      timer: DisappearingMessageTimer.fromSeconds(data['timerSeconds'] ?? 0),
      customExpiry: data['customExpiry'] != null
          ? (data['customExpiry'] as Timestamp).toDate()
          : null,
      isEnabled: data['isEnabled'] ?? false,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdBy: data['createdBy'] ?? '',
    );
  }

  // Convert to Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'timerSeconds': timer.seconds,
      'customExpiry':
          customExpiry != null ? Timestamp.fromDate(customExpiry!) : null,
      'isEnabled': isEnabled,
      'createdAt': Timestamp.fromDate(createdAt),
      'createdBy': createdBy,
    };
  }

  // Get display name
  String get displayName {
    if (!isEnabled) return 'Off';
    if (timer == DisappearingMessageTimer.custom && customExpiry != null) {
      final days = customExpiry!.difference(DateTime.now()).inDays;
      return 'Expires in $days days';
    }
    return timer.displayName;
  }

  // Check if conversation has disappearing messages enabled
  bool get hasDisappearingEnabled =>
      isEnabled && timer != DisappearingMessageTimer.off;

  // Copy with new values
  ConversationDisappearingSettings copyWith({
    String? conversationId,
    DisappearingMessageTimer? timer,
    DateTime? customExpiry,
    bool? isEnabled,
    DateTime? createdAt,
    String? createdBy,
  }) {
    return ConversationDisappearingSettings(
      conversationId: conversationId ?? this.conversationId,
      timer: timer ?? this.timer,
      customExpiry: customExpiry ?? this.customExpiry,
      isEnabled: isEnabled ?? this.isEnabled,
      createdAt: createdAt ?? this.createdAt,
      createdBy: createdBy ?? this.createdBy,
    );
  }
}
