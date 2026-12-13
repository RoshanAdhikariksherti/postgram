part of 'voice_note_player_cubit.dart';

/// Voice Note Player Status
enum VoiceNotePlayerStatus {
  idle, // No voice note loaded
  loading, // Loading voice note
  ready, // Voice note loaded, ready to play
  playing, // Currently playing
  paused, // Playback paused
  stopped, // Playback stopped
  completed, // Playback completed
  error, // Error occurred
}

/// Voice Note Player State
class VoiceNotePlayerState extends Equatable {
  final VoiceNotePlayerStatus status;
  final VoiceNoteModel? voiceNote;
  final Duration position;
  final Duration duration;
  final double volume;
  final double playbackSpeed;
  final String? errorMessage;

  const VoiceNotePlayerState({
    required this.status,
    this.voiceNote,
    required this.position,
    required this.duration,
    this.volume = 1.0,
    this.playbackSpeed = 1.0,
    this.errorMessage,
  });

  factory VoiceNotePlayerState.initial() {
    return const VoiceNotePlayerState(
      status: VoiceNotePlayerStatus.idle,
      position: Duration.zero,
      duration: Duration.zero,
    );
  }

  VoiceNotePlayerState copyWith({
    VoiceNotePlayerStatus? status,
    VoiceNoteModel? voiceNote,
    Duration? position,
    Duration? duration,
    double? volume,
    double? playbackSpeed,
    String? errorMessage,
  }) {
    return VoiceNotePlayerState(
      status: status ?? this.status,
      voiceNote: voiceNote ?? this.voiceNote,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      volume: volume ?? this.volume,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
        status,
        voiceNote,
        position,
        duration,
        volume,
        playbackSpeed,
        errorMessage,
      ];

  // ===========================================================================
  // HELPERS
  // ===========================================================================

  /// Check if playing
  bool get isPlaying => status == VoiceNotePlayerStatus.playing;

  /// Check if paused
  bool get isPaused => status == VoiceNotePlayerStatus.paused;

  /// Check if stopped
  bool get isStopped => status == VoiceNotePlayerStatus.stopped;

  /// Check if loading
  bool get isLoading => status == VoiceNotePlayerStatus.loading;

  /// Check if ready
  bool get isReady => status == VoiceNotePlayerStatus.ready;

  /// Check if idle
  bool get isIdle => status == VoiceNotePlayerStatus.idle;

  /// Check if error
  bool get hasError => status == VoiceNotePlayerStatus.error;

  /// Check if completed
  bool get isCompleted => status == VoiceNotePlayerStatus.completed;

  /// Check if has voice note
  bool get hasVoiceNote => voiceNote != null;

  /// Get playback progress as a value between 0 and 1
  double get progress => timePlayedPercentage;

  /// Get formatted current position (MM:SS)
  String get formattedPosition {
    final minutes = position.inMinutes;
    final seconds = position.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  /// Get formatted total duration (MM:SS)
  String get formattedDuration {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  /// Get remaining time
  Duration get remainingTime => duration - position;

  /// Get formatted remaining time (MM:SS)
  String get formattedRemainingTime {
    final minutes = remainingTime.inMinutes;
    final seconds = remainingTime.inSeconds % 60;
    return '-${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  /// Get time played percentage
  double get timePlayedPercentage {
    if (duration.inMilliseconds <= 0) return 0.0;
    return (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
  }
}
