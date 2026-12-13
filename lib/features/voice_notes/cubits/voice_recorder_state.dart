part of 'voice_recorder_cubit.dart';

/// Voice Recorder Status
enum VoiceRecorderStatus {
  idle, // No recording
  recording, // Currently recording
  paused, // Recording paused
  stopped, // Recording stopped (file ready)
  error, // Error occurred
}

/// Voice Recorder State
class VoiceRecorderState extends Equatable {
  final VoiceRecorderStatus status;
  final Duration duration;
  final double amplitude;
  final File? audioFile;
  final Duration maxDuration;
  final String? errorMessage;

  const VoiceRecorderState({
    required this.status,
    required this.duration,
    required this.amplitude,
    this.audioFile,
    this.maxDuration = const Duration(minutes: 15),
    this.errorMessage,
  });

  factory VoiceRecorderState.initial() {
    return const VoiceRecorderState(
      status: VoiceRecorderStatus.idle,
      duration: Duration.zero,
      amplitude: 0.0,
    );
  }

  VoiceRecorderState copyWith({
    VoiceRecorderStatus? status,
    Duration? duration,
    double? amplitude,
    File? audioFile,
    Duration? maxDuration,
    String? errorMessage,
  }) {
    return VoiceRecorderState(
      status: status ?? this.status,
      duration: duration ?? this.duration,
      amplitude: amplitude ?? this.amplitude,
      audioFile: audioFile ?? this.audioFile,
      maxDuration: maxDuration ?? this.maxDuration,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
        status,
        duration,
        amplitude,
        audioFile,
        maxDuration,
        errorMessage,
      ];

  // ===========================================================================
  // HELPERS
  // ===========================================================================

  /// Check if recording
  bool get isRecording => status == VoiceRecorderStatus.recording;

  /// Check if paused
  bool get isPaused => status == VoiceRecorderStatus.paused;

  /// Check if stopped
  bool get isStopped => status == VoiceRecorderStatus.stopped;

  /// Check if idle
  bool get isIdle => status == VoiceRecorderStatus.idle;

  /// Check if error
  bool get hasError => status == VoiceRecorderStatus.error;

  /// Check if has audio file
  bool get hasAudioFile => audioFile != null;

  /// Get formatted duration (MM:SS)
  String get formattedDuration {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  /// Get progress (0.0 - 1.0)
  double get progress {
    if (maxDuration.inMilliseconds <= 0) return 0.0;
    return (duration.inMilliseconds / maxDuration.inMilliseconds)
        .clamp(0.0, 1.0);
  }

  /// Check if max duration reached
  bool get isMaxDurationReached => duration >= maxDuration;
}
