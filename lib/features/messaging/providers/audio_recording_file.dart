import 'dart:io';

Future<String> createVoiceRecordingPath() async {
  final directory = await Directory.systemTemp.createTemp('postgram_voice_');
  return '${directory.path}/voice_message_${DateTime.now().millisecondsSinceEpoch}.m4a';
}

Future<void> deleteVoiceRecording(String? path) async {
  if (path == null) return;
  final file = File(path);
  if (await file.exists()) {
    await file.delete();
  }
}
