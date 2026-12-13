// The record plugin ignores the requested path on web and returns a blob URL
// after stopping. Avoid dart:io in the web compilation path.
Future<String> createVoiceRecordingPath() async {
  return 'voice_message_${DateTime.now().millisecondsSinceEpoch}.wav';
}

Future<void> deleteVoiceRecording(String? path) async {}
