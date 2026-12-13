import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';

import 'audio_recording_file.dart'
    if (dart.library.js_interop) 'audio_recording_file_web.dart' as files;

class AudioRecorderService {
  final AudioRecorder _recorder;
  final bool _isWeb;
  String? _currentPath;
  bool _isRecording = false;

  AudioRecorderService({AudioRecorder? recorder, bool? isWeb})
      : _recorder = recorder ?? AudioRecorder(),
        _isWeb = isWeb ?? kIsWeb;

  bool get isRecording => _isRecording;

  Future<String?> startRecording() async {
    try {
      if (_isRecording) return null;

      _currentPath = _isWeb
          ? 'voice_message_${DateTime.now().millisecondsSinceEpoch}.wav'
          : await files.createVoiceRecordingPath();
      final config = _isWeb
          ? const RecordConfig(encoder: AudioEncoder.wav, numChannels: 1)
          : const RecordConfig(encoder: AudioEncoder.aacLc);
      await _recorder.start(config, path: _currentPath!);
      _isRecording = true;
      return _currentPath;
    } catch (e) {
      rethrow;
    }
  }

  Future<String?> stopRecording() async {
    try {
      if (!_isRecording) return null;

      final path = await _recorder.stop();
      _isRecording = false;
      return path;
    } catch (e) {
      _isRecording = false;
      rethrow;
    }
  }

  Future<void> cancelRecording() async {
    await _recorder.cancel();
    _isRecording = false;
    await files.deleteVoiceRecording(_currentPath);
    _currentPath = null;
  }

  Future<void> dispose() async {
    await cancelRecording();
    await _recorder.dispose();
  }
}

final audioRecorderProvider = Provider<AudioRecorderService>((ref) {
  final recorder = AudioRecorderService();

  ref.onDispose(() {
    recorder.dispose();
  });

  return recorder;
});
