// On web, picked/recorded media lives behind blob: URLs that dart:io File
// cannot read. Fetch the bytes directly with the Fetch API instead.
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<Uint8List> readMediaBytes(String path) async {
  final response = await web.window.fetch(path.toJS).toDart;
  final res = response.dartify() as web.Response;
  if (!res.ok) {
    throw StateError('Failed to read media (status ${res.status}).');
  }
  final arrayBuffer = await res.arrayBuffer().toDart;
  return Uint8List.view(arrayBuffer.toDart);
}
