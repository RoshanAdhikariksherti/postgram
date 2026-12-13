import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:postgram/features/voice_notes/models/voice_note_model.dart';
import 'package:postgram/features/voice_notes/repositories/voice_note_repository.dart';
import 'package:record/record.dart';

/// Voice Note Service - Handles all business logic for voice notes
class VoiceNoteService {
  final VoiceNoteRepository _repository;
  final AudioRecorder _recorder;

  VoiceNoteService({
    VoiceNoteRepository? repository,
    AudioRecorder? recorder,
  })  : _repository = repository ?? VoiceNoteRepository(),
        _recorder = recorder ?? AudioRecorder();

  // Stream controllers
  final StreamController<VoiceNoteState> _stateController =
      StreamController<VoiceNoteState>.broadcast();
  final StreamController<Duration> _durationController =
      StreamController<Duration>.broadcast();
  final StreamController<double> _amplitudeController =
      StreamController<double>.broadcast();

  // State
  VoiceNoteState _currentState = VoiceNoteState.idle;
  Duration _currentDuration = Duration.zero;
  Duration _maxDuration = const Duration(minutes: 15);
  Timer? _timer;
  Timer? _amplitudeTimer;

  // Recording stream subscription
  StreamSubscription<Duration>? _recordingSubscription;
  StreamSubscription<Amplitude>? _amplitudeSubscription;

  // Getters
  Stream<VoiceNoteState> get stateStream => _stateController.stream;
  Stream<Duration> get durationStream => _durationController.stream;
  Stream<double> get amplitudeStream => _amplitudeController.stream;

  VoiceNoteState get currentState => _currentState;
  Duration get currentDuration => _currentDuration;

  // ===========================================================================
  // RECORDING CONTROLS
  // ===========================================================================

  /// Start recording
  Future<void> startRecording({
    String? conversationId,
    Function(double amplitude)? onAmplitudeUpdate,
  }) async {
    try {
      // Check if already recording
      if (_currentState == VoiceNoteState.recording) {
        throw Exception('Already recording');
      }

      // Request microphone permission
      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) {
        throw Exception('Microphone permission denied');
      }

      // Create temp file
      final tempDir = Directory.systemTemp;
      final tempFile = File(
          '${tempDir.path}/voice_note_${DateTime.now().millisecondsSinceEpoch}.m4a');

      // Start recording
      await _recorder.start(const RecordConfig(), path: tempFile.path);

      // Update state
      _currentState = VoiceNoteState.recording;
      _currentDuration = Duration.zero;
      _stateController.add(_currentState);

      // Start timer
      _startTimer();

      // Start amplitude monitoring
      _startAmplitudeMonitoring(onAmplitudeUpdate);

      // Handle max duration
      _scheduleMaxDurationStop();
    } catch (e) {
      _currentState = VoiceNoteState.error;
      _stateController.addError(e);
      rethrow;
    }
  }

  /// Pause recording
  Future<void> pauseRecording() async {
    try {
      if (_currentState != VoiceNoteState.recording) {
        throw Exception('Not recording');
      }

      await _recorder.pause();
      _currentState = VoiceNoteState.paused;
      _stateController.add(_currentState);
      _stopTimer();
      _stopAmplitudeMonitoring();
    } catch (e) {
      _currentState = VoiceNoteState.error;
      _stateController.addError(e);
      rethrow;
    }
  }

  /// Resume recording
  Future<void> resumeRecording({
    Function(double amplitude)? onAmplitudeUpdate,
  }) async {
    try {
      if (_currentState != VoiceNoteState.paused) {
        throw Exception('Not paused');
      }

      await _recorder.resume();
      _currentState = VoiceNoteState.recording;
      _stateController.add(_currentState);
      _startTimer();
      _startAmplitudeMonitoring(onAmplitudeUpdate);
    } catch (e) {
      _currentState = VoiceNoteState.error;
      _stateController.addError(e);
      rethrow;
    }
  }

  /// Stop recording and save
  Future<File> stopRecording() async {
    try {
      if (_currentState != VoiceNoteState.recording &&
          _currentState != VoiceNoteState.paused) {
        throw Exception('Not recording or paused');
      }

      // Stop recording
      final path = await _recorder.stop();

      if (path == null) {
        throw Exception('No recording found');
      }

      final audioFile = File(path);

      // Stop timers
      _stopTimer();
      _stopAmplitudeMonitoring();
      _cancelMaxDurationStop();

      // Update state
      _currentState = VoiceNoteState.stopped;
      _stateController.add(_currentState);

      return audioFile;
    } catch (e) {
      _currentState = VoiceNoteState.error;
      _stateController.addError(e);
      rethrow;
    }
  }

  /// Cancel recording
  Future<void> cancelRecording() async {
    try {
      if (_currentState != VoiceNoteState.recording &&
          _currentState != VoiceNoteState.paused) {
        throw Exception('Not recording or paused');
      }

      // Stop and delete recording
      final path = await _recorder.stop();

      if (path != null) {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      }

      // Stop timers
      _stopTimer();
      _stopAmplitudeMonitoring();
      _cancelMaxDurationStop();

      // Reset state
      _currentDuration = Duration.zero;
      _currentState = VoiceNoteState.idle;
      _stateController.add(_currentState);
      _durationController.add(Duration.zero);
    } catch (e) {
      _currentState = VoiceNoteState.error;
      _stateController.addError(e);
      rethrow;
    }
  }

  // ===========================================================================
  // TIMERS
  // ===========================================================================

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _currentDuration += const Duration(seconds: 1);
      _durationController.add(_currentDuration);

      // Check max duration
      if (_currentDuration >= _maxDuration) {
        stopRecording();
      }
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _scheduleMaxDurationStop() {
    _cancelMaxDurationStop();
    _amplitudeTimer = Timer(_maxDuration - _currentDuration, () async {
      if (_currentState == VoiceNoteState.recording) {
        await stopRecording();
      }
    });
  }

  void _cancelMaxDurationStop() {
    _amplitudeTimer?.cancel();
    _amplitudeTimer = null;
  }

  // ===========================================================================
  // AMPLITUDE MONITORING
  // ===========================================================================

  void _startAmplitudeMonitoring(Function(double)? onAmplitudeUpdate) {
    _amplitudeSubscription = _recorder
        .onAmplitudeChanged(const Duration(milliseconds: 300))
        .listen((event) {
      // Normalize amplitude to 0-1 range
      final amplitude = event.current.abs();
      final normalized = amplitude / 32768.0; // 16-bit PCM max value
      final clamped = normalized.clamp(0.0, 1.0);

      _amplitudeController.add(clamped);
      if (onAmplitudeUpdate != null) {
        onAmplitudeUpdate(clamped);
      }
    });
  }

  void _stopAmplitudeMonitoring() {
    _amplitudeSubscription?.cancel();
    _amplitudeSubscription = null;
  }

  // ===========================================================================
  // VOICE NOTE OPERATIONS
  // ===========================================================================

  /// Record and send voice note
  Future<String> recordAndSendVoiceNote({
    required String conversationId,
    Function(double amplitude)? onAmplitudeUpdate,
    Function(double progress)? onUploadProgress,
  }) async {
    try {
      // Start recording
      await startRecording(
        conversationId: conversationId,
        onAmplitudeUpdate: onAmplitudeUpdate,
      );

      return ''; // Return empty for now, will be updated when stopped
    } catch (e) {
      rethrow;
    }
  }

  /// Send a pre-recorded voice note
  Future<String> sendVoiceNote({
    required File audioFile,
    required String conversationId,
    String? waveformData,
    Function(double progress)? onUploadProgress,
  }) async {
    try {
      // Upload and create voice note
      final messageId = await _repository.uploadAndCreateVoiceNote(
        audioFile: audioFile,
        conversationId: conversationId,
        waveformData: waveformData,
        onUploadProgress: onUploadProgress,
      );

      return messageId;
    } catch (e) {
      throw Exception('Failed to send voice note: $e');
    }
  }

  /// Get voice note by ID
  Future<VoiceNoteModel?> getVoiceNote(String voiceNoteId) async {
    try {
      return await _repository.getVoiceNote(voiceNoteId);
    } catch (e) {
      return null;
    }
  }

  /// Get voice note by message ID
  Future<VoiceNoteModel?> getVoiceNoteByMessageId(String messageId) async {
    try {
      return await _repository.getVoiceNoteByMessageId(messageId);
    } catch (e) {
      return null;
    }
  }

  /// Mark voice note as played
  Future<void> markAsPlayed(String voiceNoteId) async {
    try {
      await _repository.markAsPlayed(voiceNoteId);
    } catch (e) {
      // Silently fail
    }
  }

  /// Delete voice note
  Future<void> deleteVoiceNote(String voiceNoteId) async {
    try {
      await _repository.deleteVoiceNote(voiceNoteId);
    } catch (e) {
      throw Exception('Failed to delete voice note: $e');
    }
  }

  /// Get voice notes for a conversation
  Future<List<VoiceNoteModel>> getVoiceNotes(
    String conversationId, {
    int limit = 50,
    DocumentSnapshot? lastDocument,
  }) async {
    try {
      return await _repository.getVoiceNotes(
        conversationId,
        limit: limit,
        lastDocument: lastDocument,
      );
    } catch (e) {
      return [];
    }
  }

  /// Get unplayed voice notes count
  Future<int> getUnplayedCount(String conversationId) async {
    try {
      return await _repository.getUnplayedCount(conversationId);
    } catch (e) {
      return 0;
    }
  }

  // ===========================================================================
  // WAVEFORM
  // ===========================================================================

  /// Generate normalized 32-bar waveform data from an audio file.
  Future<String> generateWaveform(File audioFile) async {
    try {
      if (!await audioFile.exists()) return '';
      final bytes = await audioFile.readAsBytes();
      if (bytes.isEmpty) return '';

      const bars = 32;
      final step = (bytes.length / bars).floor().clamp(1, bytes.length);
      final samples = <String>[];
      for (var i = 0; i < bars; i++) {
        final start = i * step;
        if (start >= bytes.length) {
          samples.add('0.20');
          continue;
        }
        final end = (start + step).clamp(start + 1, bytes.length);
        var sum = 0;
        for (var j = start; j < end; j++) {
          sum += (bytes[j] - 128).abs();
        }
        final avg = sum / (end - start) / 128.0;
        final normalized = (0.15 + (avg * 0.85)).clamp(0.15, 1.0);
        samples.add(normalized.toStringAsFixed(2));
      }
      return samples.join(',');
    } catch (_) {
      return '';
    }
  }

  /// Update waveform for a voice note
  Future<void> updateWaveform(String voiceNoteId, String waveformData) async {
    try {
      await _repository.updateWaveform(voiceNoteId, waveformData);
    } catch (e) {
      // Silently fail
    }
  }

  // ===========================================================================
  // STATISTICS
  // ===========================================================================

  /// Get voice note statistics
  Future<Map<String, dynamic>> getVoiceNoteStats(String userId) async {
    try {
      return await _repository.getVoiceNoteStats(userId);
    } catch (e) {
      return {
        'totalSent': 0,
        'totalReceived': 0,
        'totalDurationSent': 0,
        'totalDurationReceived': 0,
        'avgDurationSent': 0,
        'avgDurationReceived': 0,
      };
    }
  }

  // ===========================================================================
  // CLEANUP
  // ===========================================================================

  /// Dispose all resources
  void dispose() {
    _stopTimer();
    _stopAmplitudeMonitoring();
    _cancelMaxDurationStop();
    _recordingSubscription?.cancel();
    _amplitudeSubscription?.cancel();
    _stateController.close();
    _durationController.close();
    _amplitudeController.close();
    _recorder.dispose();
  }

  // ===========================================================================
  // SETTINGS
  // ===========================================================================

  /// Set max recording duration
  void setMaxDuration(Duration duration) {
    _maxDuration = duration;
  }

  /// Get max recording duration
  Duration get maxDuration => _maxDuration;
}

/// Voice Note State
enum VoiceNoteState {
  idle, // No recording
  recording, // Currently recording
  paused, // Recording paused
  stopped, // Recording stopped (ready to send)
  error, // Error occurred
}
