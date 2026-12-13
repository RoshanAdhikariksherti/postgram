import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/features/messaging/providers/audio_recorder_provider.dart';
import 'package:record/record.dart';

void main() {
  test('web voice recording selects a supported WAV encoder', () async {
    final recorder = _FakeAudioRecorder();
    final service = AudioRecorderService(recorder: recorder, isWeb: true);

    final path = await service.startRecording();

    expect(path, endsWith('.wav'));
    expect(recorder.config?.encoder, AudioEncoder.wav);
    expect(recorder.config?.numChannels, 1);
    expect(service.isRecording, isTrue);

    await service.dispose();

    expect(recorder.cancelCalls, 1);
    expect(recorder.disposeCalls, 1);
  });
}

class _FakeAudioRecorder implements AudioRecorder {
  RecordConfig? config;
  String? path;
  int cancelCalls = 0;
  int disposeCalls = 0;

  @override
  Future<void> start(RecordConfig config, {required String path}) async {
    this.config = config;
    this.path = path;
  }

  @override
  Future<String?> stop() async => path;

  @override
  Future<void> cancel() async {
    cancelCalls++;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
