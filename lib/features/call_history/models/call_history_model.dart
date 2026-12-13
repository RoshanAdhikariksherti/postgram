import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Call Type
enum CallType {
  voice,
  video,
  groupVoice,
  groupVideo,
}

/// Call Direction
enum CallDirection {
  incoming,
  outgoing,
  missed,
}

/// Call Status
enum CallStatus {
  started,
  answered,
  ended,
  missed,
  declined,
}

/// Call History Model
class CallHistoryModel {
  final String id;
  final String conversationId;
  final String callerId;
  final String receiverId;
  final List<String> participants;
  final CallType callType;
  final CallDirection direction;
  final CallStatus status;
  final DateTime startedAt;
  final DateTime? endedAt;
  final Duration duration;
  final bool isGroupCall;
  final String? callSessionId;
  final String? recordingUrl;
  final bool hasRecording;

  CallHistoryModel({
    required this.id,
    required this.conversationId,
    required this.callerId,
    required this.receiverId,
    this.participants = const [],
    required this.callType,
    required this.direction,
    required this.status,
    required this.startedAt,
    this.endedAt,
    this.duration = Duration.zero,
    this.isGroupCall = false,
    this.callSessionId,
    this.recordingUrl,
    this.hasRecording = false,
  });

  // Create from Firestore
  factory CallHistoryModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return CallHistoryModel(
      id: doc.id,
      conversationId: data['conversationId'] ?? '',
      callerId: data['callerId'] ?? '',
      receiverId: data['receiverId'] ?? '',
      participants: List<String>.from(data['participants'] ?? []),
      callType: CallType.values.firstWhere(
        (e) => e.name == data['callType'],
        orElse: () => CallType.voice,
      ),
      direction: CallDirection.values.firstWhere(
        (e) => e.name == data['direction'],
        orElse: () => CallDirection.outgoing,
      ),
      status: CallStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => CallStatus.ended,
      ),
      startedAt: (data['startedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      endedAt: (data['endedAt'] as Timestamp?)?.toDate(),
      duration: Duration(
        seconds: data['durationSeconds'] ?? 0,
      ),
      isGroupCall: data['isGroupCall'] ?? false,
      callSessionId: data['callSessionId'],
      recordingUrl: data['recordingUrl'],
      hasRecording: data['hasRecording'] ?? false,
    );
  }

  // Convert to Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'conversationId': conversationId,
      'callerId': callerId,
      'receiverId': receiverId,
      'participants': participants,
      'callType': callType.name,
      'direction': direction.name,
      'status': status.name,
      'startedAt': Timestamp.fromDate(startedAt),
      'endedAt': endedAt != null ? Timestamp.fromDate(endedAt!) : null,
      'durationSeconds': duration.inSeconds,
      'isGroupCall': isGroupCall,
      'callSessionId': callSessionId,
      'recordingUrl': recordingUrl,
      'hasRecording': hasRecording,
    };
  }

  // Copy with new values
  CallHistoryModel copyWith({
    String? id,
    String? conversationId,
    String? callerId,
    String? receiverId,
    List<String>? participants,
    CallType? callType,
    CallDirection? direction,
    CallStatus? status,
    DateTime? startedAt,
    DateTime? endedAt,
    Duration? duration,
    bool? isGroupCall,
    String? callSessionId,
    String? recordingUrl,
    bool? hasRecording,
  }) {
    return CallHistoryModel(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      callerId: callerId ?? this.callerId,
      receiverId: receiverId ?? this.receiverId,
      participants: participants ?? this.participants,
      callType: callType ?? this.callType,
      direction: direction ?? this.direction,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      duration: duration ?? this.duration,
      isGroupCall: isGroupCall ?? this.isGroupCall,
      callSessionId: callSessionId ?? this.callSessionId,
      recordingUrl: recordingUrl ?? this.recordingUrl,
      hasRecording: hasRecording ?? this.hasRecording,
    );
  }

  // Get formatted start time
  String get formattedStartTime {
    final now = DateTime.now();
    final diff = now.difference(startedAt);

    if (diff.inDays > 0) {
      return '${startedAt.day}/${startedAt.month}/${startedAt.year}';
    } else if (diff.inHours > 0) {
      return '${startedAt.hour}:${startedAt.minute.toString().padLeft(2, '0')} AM';
    } else {
      return '${startedAt.hour}:${startedAt.minute.toString().padLeft(2, '0')} AM';
    }
  }

  // Get formatted duration
  String get formattedDuration {
    if (duration.inHours > 0) {
      return '${duration.inHours}h ${duration.inMinutes % 60}m';
    } else if (duration.inMinutes > 0) {
      return '${duration.inMinutes}m';
    } else {
      return '${duration.inSeconds}s';
    }
  }

  // Check if call is missed
  bool get isMissed =>
      status == CallStatus.missed || direction == CallDirection.missed;

  // Check if call is answered
  bool get isAnswered => status == CallStatus.answered;

  // Check if call is ended
  bool get isEnded => status == CallStatus.ended;

  // Get call icon based on type
  IconData get icon {
    switch (callType) {
      case CallType.voice:
        return Icons.call;
      case CallType.video:
        return Icons.videocam;
      case CallType.groupVoice:
        return Icons.group;
      case CallType.groupVideo:
        return Icons.video_call;
    }
  }

  // Get call color based on status
  Color get statusColor {
    switch (status) {
      case CallStatus.missed:
      case CallStatus.declined:
        return const Color(0xFFFF0000); // Red
      case CallStatus.answered:
        return const Color(0xFF00FF00); // Green
      default:
        return const Color(0xFFFFFFFF); // White
    }
  }

  @override
  String toString() {
    return 'CallHistoryModel(id: $id, conversationId: $conversationId, '
        'callType: $callType, direction: $direction, status: $status)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CallHistoryModel && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

/// Call History Filter
enum CallHistoryFilter {
  all,
  incoming,
  outgoing,
  missed,
  voice,
  video,
  group,
}

/// Call Statistics
class CallStatistics {
  final int totalCalls;
  final int incomingCalls;
  final int outgoingCalls;
  final int missedCalls;
  final int voiceCalls;
  final int videoCalls;
  final int groupCalls;
  final Duration totalDuration;
  final DateTime firstCallAt;
  final DateTime lastCallAt;

  CallStatistics({
    required this.totalCalls,
    required this.incomingCalls,
    required this.outgoingCalls,
    required this.missedCalls,
    required this.voiceCalls,
    required this.videoCalls,
    required this.groupCalls,
    required this.totalDuration,
    required this.firstCallAt,
    required this.lastCallAt,
  });

  // Create from list of call histories
  factory CallStatistics.fromCallHistory(List<CallHistoryModel> calls) {
    if (calls.isEmpty) {
      return CallStatistics.empty();
    }

    int incoming = 0;
    int outgoing = 0;
    int missed = 0;
    int voice = 0;
    int video = 0;
    int group = 0;
    Duration totalDuration = Duration.zero;

    for (final call in calls) {
      if (call.direction == CallDirection.incoming) {
        incoming++;
      } else if (call.direction == CallDirection.outgoing) {
        outgoing++;
      } else if (call.direction == CallDirection.missed) {
        missed++;
      }

      if (call.callType == CallType.voice ||
          call.callType == CallType.groupVoice) {
        voice += call.isGroupCall ? 0 : 1;
        group += call.isGroupCall ? 1 : 0;
      } else if (call.callType == CallType.video ||
          call.callType == CallType.groupVideo) {
        video += call.isGroupCall ? 0 : 1;
        group += call.isGroupCall ? 1 : 0;
      }

      totalDuration += call.duration;
    }

    final sortedCalls = calls.toList()
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

    return CallStatistics(
      totalCalls: calls.length,
      incomingCalls: incoming,
      outgoingCalls: outgoing,
      missedCalls: missed,
      voiceCalls: voice,
      videoCalls: video,
      groupCalls: group,
      totalDuration: totalDuration,
      firstCallAt: sortedCalls.first.startedAt,
      lastCallAt: sortedCalls.last.startedAt,
    );
  }

  // Empty statistics
  factory CallStatistics.empty() {
    return CallStatistics(
      totalCalls: 0,
      incomingCalls: 0,
      outgoingCalls: 0,
      missedCalls: 0,
      voiceCalls: 0,
      videoCalls: 0,
      groupCalls: 0,
      totalDuration: Duration.zero,
      firstCallAt: DateTime.now(),
      lastCallAt: DateTime.now(),
    );
  }

  // Get formatted total duration
  String get formattedTotalDuration {
    if (totalDuration.inHours > 0) {
      return '${totalDuration.inHours}h ${totalDuration.inMinutes % 60}m';
    } else if (totalDuration.inMinutes > 0) {
      return '${totalDuration.inMinutes}m';
    } else {
      return '${totalDuration.inSeconds}s';
    }
  }

  // Get average call duration
  Duration get averageCallDuration {
    if (totalCalls == 0) return Duration.zero;
    return Duration(milliseconds: totalDuration.inMilliseconds ~/ totalCalls);
  }
}
