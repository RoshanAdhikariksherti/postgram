import 'package:cloud_firestore/cloud_firestore.dart';

/// Voice Note Model - Represents an audio message
class VoiceNoteModel {
  final String id;
  final String messageId;
  final String conversationId;
  final String senderId;
  final String senderName;
  final String? senderPhotoUrl;
  final String audioUrl;
  final int duration; // in seconds
  final int durationMs; // in milliseconds
  final double size; // in bytes
  final String? waveform;
  final DateTime sentAt;
  final bool isPlayed;
  final DateTime? playedAt;
  final String? waveformData; // JSON string of waveform peaks

  VoiceNoteModel({
    required this.id,
    required this.messageId,
    required this.conversationId,
    required this.senderId,
    required this.senderName,
    this.senderPhotoUrl,
    required this.audioUrl,
    required this.duration,
    this.durationMs = 0,
    this.size = 0,
    this.waveform,
    required this.sentAt,
    this.isPlayed = false,
    this.playedAt,
    this.waveformData,
  });

  // Factory from Firestore
  factory VoiceNoteModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return VoiceNoteModel(
      id: doc.id,
      messageId: data['messageId'] ?? '',
      conversationId: data['conversationId'] ?? '',
      senderId: data['senderId'] ?? '',
      senderName: data['senderName'] ?? 'Unknown',
      senderPhotoUrl: data['senderPhotoUrl'],
      audioUrl: data['audioUrl'] ?? '',
      duration: data['duration'] ?? 0,
      durationMs: data['durationMs'] ?? 0,
      size: (data['size'] ?? 0).toDouble(),
      waveform: data['waveform'],
      sentAt: (data['sentAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isPlayed: data['isPlayed'] ?? false,
      playedAt: (data['playedAt'] as Timestamp?)?.toDate(),
      waveformData: data['waveformData'],
    );
  }

  // To Firestore map
  Map<String, dynamic> toFirestore() {
    return {
      'messageId': messageId,
      'conversationId': conversationId,
      'senderId': senderId,
      'senderName': senderName,
      'senderPhotoUrl': senderPhotoUrl,
      'audioUrl': audioUrl,
      'duration': duration,
      'durationMs': durationMs,
      'size': size,
      'waveform': waveform,
      'sentAt': Timestamp.fromDate(sentAt),
      'isPlayed': isPlayed,
      'playedAt': playedAt != null ? Timestamp.fromDate(playedAt!) : null,
      'waveformData': waveformData,
    };
  }

  // Copy with method
  VoiceNoteModel copyWith({
    String? id,
    String? messageId,
    String? conversationId,
    String? senderId,
    String? senderName,
    String? senderPhotoUrl,
    String? audioUrl,
    int? duration,
    int? durationMs,
    double? size,
    String? waveform,
    DateTime? sentAt,
    bool? isPlayed,
    DateTime? playedAt,
    String? waveformData,
  }) {
    return VoiceNoteModel(
      id: id ?? this.id,
      messageId: messageId ?? this.messageId,
      conversationId: conversationId ?? this.conversationId,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      senderPhotoUrl: senderPhotoUrl ?? this.senderPhotoUrl,
      audioUrl: audioUrl ?? this.audioUrl,
      duration: duration ?? this.duration,
      durationMs: durationMs ?? this.durationMs,
      size: size ?? this.size,
      waveform: waveform ?? this.waveform,
      sentAt: sentAt ?? this.sentAt,
      isPlayed: isPlayed ?? this.isPlayed,
      playedAt: playedAt ?? this.playedAt,
      waveformData: waveformData ?? this.waveformData,
    );
  }

  String get formattedDuration {
    final hours = duration ~/ 3600;
    final minutes = (duration ~/ 60) % 60;
    final seconds = duration % 60;
    final time = '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
    return hours > 0 ? '${hours.toString().padLeft(2, '0')}:$time' : time;
  }

  String get formattedSize {
    if (size < 1024) return '${size.toStringAsFixed(0)} B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  // Format sent at date
  String get formattedSentAt {
    final now = DateTime.now();
    final difference = now.difference(sentAt);

    if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }

  // Check if waveform data is available
  bool get hasWaveform => waveformData != null && waveformData!.isNotEmpty;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is VoiceNoteModel && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'VoiceNoteModel(id: $id, duration: $duration, size: $size)';
}

/// Voice Note Status - For tracking playback state
class VoiceNoteStatus {
  final String voiceNoteId;
  final VoiceNotePlaybackState state;
  final Duration position;
  final Duration duration;
  final bool isPlaying;
  final double volume;
  final double playbackSpeed;

  VoiceNoteStatus({
    required this.voiceNoteId,
    required this.state,
    required this.position,
    required this.duration,
    required this.isPlaying,
    this.volume = 1.0,
    this.playbackSpeed = 1.0,
  });

  VoiceNoteStatus copyWith({
    String? voiceNoteId,
    VoiceNotePlaybackState? state,
    Duration? position,
    Duration? duration,
    bool? isPlaying,
    double? volume,
    double? playbackSpeed,
  }) {
    return VoiceNoteStatus(
      voiceNoteId: voiceNoteId ?? this.voiceNoteId,
      state: state ?? this.state,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      isPlaying: isPlaying ?? this.isPlaying,
      volume: volume ?? this.volume,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
    );
  }
}

/// Voice Note Playback State
enum VoiceNotePlaybackState {
  idle,
  loading,
  playing,
  paused,
  completed,
  error,
}

/// Voice Note Recording State
class VoiceNoteRecordingState {
  final bool isRecording;
  final bool isPaused;
  final Duration duration;
  final double amplitude; // For waveform visualization
  final List<double> waveform; // Raw waveform data
  final String? error;

  VoiceNoteRecordingState({
    this.isRecording = false,
    this.isPaused = false,
    this.duration = Duration.zero,
    this.amplitude = 0.0,
    this.waveform = const [],
    this.error,
  });

  VoiceNoteRecordingState copyWith({
    bool? isRecording,
    bool? isPaused,
    Duration? duration,
    double? amplitude,
    List<double>? waveform,
    String? error,
  }) {
    return VoiceNoteRecordingState(
      isRecording: isRecording ?? this.isRecording,
      isPaused: isPaused ?? this.isPaused,
      duration: duration ?? this.duration,
      amplitude: amplitude ?? this.amplitude,
      waveform: waveform ?? this.waveform,
      error: error ?? this.error,
    );
  }
}
