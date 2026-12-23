// Native / non-web fallback: read media straight from the file path.
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart' show XFile;

Future<Uint8List> readMediaBytes(String path) => XFile(path).readAsBytes();
