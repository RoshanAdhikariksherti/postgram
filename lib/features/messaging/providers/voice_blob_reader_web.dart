// On web the record plugin returns a blob: URL from stop(). XFile cannot read
// blob URLs, so fetch the bytes directly with the Fetch API instead.
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<Uint8List> readRecordingBytes(String path) async {
  final response = await web.window.fetch(path.toJS).toDart;
  final res = response.dartify() as web.Response;
  if (!res.ok) {
    throw StateError('Failed to read recorded audio (status ${res.status}).');
  }
  final arrayBuffer = await res.arrayBuffer().toDart;
  return Uint8List.view(arrayBuffer.toDart);
}
