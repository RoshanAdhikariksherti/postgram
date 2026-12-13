import 'dart:async';
import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:just_audio/just_audio.dart';
import 'package:postgram/features/voice_notes/models/voice_note_model.dart';
import 'package:postgram/features/voice_notes/services/voice_note_service.dart';

part 'voice_note_player_state.dart';

/// Cubit for managing voice note playback
class VoiceNotePlayerCubit extends Cubit<VoiceNotePlayerState> {
  final VoiceNoteService _service;
  final AudioPlayer _player;

  VoiceNotePlayerCubit({
    VoiceNoteService? service,
    AudioPlayer? player,
  })  : _service = service ?? VoiceNoteService(),
        _player = player ?? AudioPlayer(),
        super(VoiceNotePlayerState.initial());

  // Dispose
  @override
  Future<void> close() {
    _player.dispose();
    return super.close();
  }

  // ===========================================================================
  // PLAYBACK ACTIONS
  // ===========================================================================

  /// Load and play a voice note
  Future<void> playVoiceNote(VoiceNoteModel voiceNote) async {
    try {
      // Stop any current playback
      await stop();

      // Update state
      emit(state.copyWith(
        voiceNote: voiceNote,
        status: VoiceNotePlayerStatus.loading,
        position: Duration.zero,
        duration: voiceNote.durationMs > 0
            ? Duration(milliseconds: voiceNote.durationMs)
            : Duration(seconds: voiceNote.duration),
      ));

      // Load audio
      await _player.setUrl(voiceNote.audioUrl);

      // Set volume
      _player.setVolume(state.volume);

      // Setup listeners
      _player.positionStream.listen((position) {
        emit(state.copyWith(position: position));
      });

      _player.durationStream.listen((duration) {
        if (duration != null) {
          emit(state.copyWith(duration: duration));
        }
      });

      _player.playbackEventStream.listen((event) {
        if (event.processingState == ProcessingState.completed) {
          _onPlaybackCompleted();
        } else if (event.processingState == ProcessingState.ready) {
          emit(state.copyWith(status: VoiceNotePlayerStatus.ready));
        }
      });

      // Play
      await _player.play();
      emit(state.copyWith(status: VoiceNotePlayerStatus.playing));

      // Mark as played in background
      _markAsPlayedInBackground(voiceNote.id);
    } catch (e) {
      emit(state.copyWith(
        status: VoiceNotePlayerStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Play from current position
  Future<void> resume() async {
    try {
      if (state.status == VoiceNotePlayerStatus.paused) {
        await _player.play();
        emit(state.copyWith(status: VoiceNotePlayerStatus.playing));
      }
    } catch (e) {
      emit(state.copyWith(
        status: VoiceNotePlayerStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Pause playback
  Future<void> pause() async {
    try {
      if (state.status == VoiceNotePlayerStatus.playing) {
        await _player.pause();
        emit(state.copyWith(status: VoiceNotePlayerStatus.paused));
      }
    } catch (e) {
      emit(state.copyWith(
        status: VoiceNotePlayerStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Stop playback
  Future<void> stop() async {
    try {
      await _player.stop();
      emit(VoiceNotePlayerState.initial());
    } catch (e) {
      emit(state.copyWith(
        status: VoiceNotePlayerStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Seek to position
  Future<void> seek(Duration position) async {
    try {
      await _player.seek(position);
      emit(state.copyWith(position: position));
    } catch (e) {
      // Silently fail
    }
  }

  /// Toggle play/pause
  Future<void> togglePlayPause() async {
    if (state.status == VoiceNotePlayerStatus.playing) {
      await pause();
    } else if (state.status == VoiceNotePlayerStatus.paused ||
        state.status == VoiceNotePlayerStatus.ready) {
      await resume();
    }
  }

  /// Handle playback completion
  void _onPlaybackCompleted() {
    emit(state.copyWith(
      status: VoiceNotePlayerStatus.completed,
      position: state.duration,
    ));

    // Mark as played
    if (state.voiceNote != null) {
      _service.markAsPlayed(state.voiceNote!.id);
    }
  }

  /// Mark as played in background (after a delay to avoid multiple calls)
  void _markAsPlayedInBackground(String voiceNoteId) {
    Future.delayed(const Duration(seconds: 5), () {
      if (state.status == VoiceNotePlayerStatus.playing) {
        _service.markAsPlayed(voiceNoteId);
      }
    });
  }

  // ===========================================================================
  // SETTINGS
  // ===========================================================================

  /// Set volume
  void setVolume(double volume) {
    _player.setVolume(volume);
    emit(state.copyWith(volume: volume));
  }

  /// Set playback speed
  Future<void> setPlaybackSpeed(double speed) async {
    try {
      await _player.setSpeed(speed);
      emit(state.copyWith(playbackSpeed: speed));
    } catch (e) {
      // Silently fail
    }
  }

  // ===========================================================================
  // GETTERS
  // ===========================================================================

  /// Get current status
  VoiceNotePlayerStatus get status => state.status;

  /// Get current position
  Duration get position => state.position;

  /// Get duration
  Duration get duration => state.duration;

  /// Get voice note
  VoiceNoteModel? get voiceNote => state.voiceNote;

  /// Get error message
  String? get errorMessage => state.errorMessage;

  /// Get volume
  double get volume => state.volume;

  /// Get playback speed
  double get playbackSpeed => state.playbackSpeed;

  /// Check if playing
  bool get isPlaying => state.status == VoiceNotePlayerStatus.playing;

  /// Check if paused
  bool get isPaused => state.status == VoiceNotePlayerStatus.paused;

  /// Check if stopped
  bool get isStopped => state.status == VoiceNotePlayerStatus.stopped;

  /// Check if loading
  bool get isLoading => state.status == VoiceNotePlayerStatus.loading;

  /// Check if error
  bool get hasError => state.status == VoiceNotePlayerStatus.error;

  /// Check if completed
  bool get isCompleted => state.status == VoiceNotePlayerStatus.completed;

  /// Get formatted position (MM:SS)
  String get formattedPosition {
    final minutes = position.inMinutes;
    final seconds = position.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  /// Get formatted duration (MM:SS)
  String get formattedDuration {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  /// Get progress (0.0 - 1.0)
  double get progress {
    if (duration.inMilliseconds <= 0) return 0.0;
    return (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
  }

  /// Check if has voice note
  bool get hasVoiceNote => state.voiceNote != null;
}
