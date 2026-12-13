import 'dart:async';
import 'dart:io';
import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:postgram/features/voice_notes/services/voice_note_service.dart';

part 'voice_recorder_state.dart';

/// Cubit for managing voice recording state
class VoiceRecorderCubit extends Cubit<VoiceRecorderState> {
  final VoiceNoteService _service;

  VoiceRecorderCubit({
    VoiceNoteService? service,
  })  : _service = service ?? VoiceNoteService(),
        super(VoiceRecorderState.initial());

  // Dispose
  @override
  Future<void> close() {
    _service.dispose();
    return super.close();
  }

  // ===========================================================================
  // RECORDING ACTIONS
  // ===========================================================================

  /// Start recording
  Future<void> startRecording({
    String? conversationId,
  }) async {
    try {
      emit(state.copyWith(status: VoiceRecorderStatus.recording));

      await _service.startRecording(
        conversationId: conversationId,
        onAmplitudeUpdate: (amplitude) {
          emit(state.copyWith(amplitude: amplitude));
        },
      );

      // Listen to service state changes
      _service.stateStream.listen((serviceState) {
        switch (serviceState) {
          case VoiceNoteState.recording:
            emit(state.copyWith(status: VoiceRecorderStatus.recording));
            break;
          case VoiceNoteState.paused:
            emit(state.copyWith(status: VoiceRecorderStatus.paused));
            break;
          case VoiceNoteState.stopped:
            emit(state.copyWith(status: VoiceRecorderStatus.stopped));
            break;
          case VoiceNoteState.error:
            emit(state.copyWith(
              status: VoiceRecorderStatus.error,
              errorMessage: 'Recording error',
            ));
            break;
          case VoiceNoteState.idle:
            emit(state.copyWith(status: VoiceRecorderStatus.idle));
            break;
        }
      });

      // Listen to duration changes
      _service.durationStream.listen((duration) {
        emit(state.copyWith(duration: duration));
      });

      // Listen to amplitude changes
      _service.amplitudeStream.listen((amplitude) {
        emit(state.copyWith(amplitude: amplitude));
      });
    } catch (e) {
      emit(state.copyWith(
        status: VoiceRecorderStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Pause recording
  Future<void> pauseRecording() async {
    try {
      await _service.pauseRecording();
      emit(state.copyWith(status: VoiceRecorderStatus.paused));
    } catch (e) {
      emit(state.copyWith(
        status: VoiceRecorderStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Resume recording
  Future<void> resumeRecording() async {
    try {
      await _service.resumeRecording(
        onAmplitudeUpdate: (amplitude) {
          emit(state.copyWith(amplitude: amplitude));
        },
      );
      emit(state.copyWith(status: VoiceRecorderStatus.recording));
    } catch (e) {
      emit(state.copyWith(
        status: VoiceRecorderStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Stop recording and get the audio file
  Future<File?> stopRecording() async {
    try {
      final file = await _service.stopRecording();
      emit(state.copyWith(
        status: VoiceRecorderStatus.stopped,
        audioFile: file,
      ));
      return file;
    } catch (e) {
      emit(state.copyWith(
        status: VoiceRecorderStatus.error,
        errorMessage: e.toString(),
      ));
      return null;
    }
  }

  /// Cancel recording
  Future<void> cancelRecording() async {
    try {
      await _service.cancelRecording();
      emit(VoiceRecorderState.initial());
    } catch (e) {
      emit(state.copyWith(
        status: VoiceRecorderStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Reset recorder
  void reset() {
    emit(VoiceRecorderState.initial());
  }

  // ===========================================================================
  // SETTINGS
  // ===========================================================================

  /// Set max duration
  void setMaxDuration(Duration duration) {
    _service.setMaxDuration(duration);
    emit(state.copyWith(maxDuration: duration));
  }

  // ===========================================================================
  // GETTERS
  // ===========================================================================

  /// Get current status
  VoiceRecorderStatus get status => state.status;

  /// Get current duration
  Duration get duration => state.duration;

  /// Get current amplitude
  double get amplitude => state.amplitude;

  /// Get audio file
  File? get audioFile => state.audioFile;

  /// Get error message
  String? get errorMessage => state.errorMessage;

  /// Get max duration
  Duration get maxDuration => state.maxDuration;

  /// Check if recording
  bool get isRecording => state.status == VoiceRecorderStatus.recording;

  /// Check if paused
  bool get isPaused => state.status == VoiceRecorderStatus.paused;

  /// Check if stopped
  bool get isStopped => state.status == VoiceRecorderStatus.stopped;

  /// Check if error
  bool get hasError => state.status == VoiceRecorderStatus.error;
}
