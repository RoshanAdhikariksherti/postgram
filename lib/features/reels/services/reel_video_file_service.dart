import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Copies picked or camera-recorded media into app-owned temporary storage.
/// Picker paths can be short-lived platform cache paths, so preview and upload
/// use this stable local copy instead.
class ReelVideoFileService {
  const ReelVideoFileService._();

  /// Prepares a picked video for publishing. On web there is no local file
  /// system, so the picker's blob URL is passed through unchanged (bytes are
  /// read with the Fetch API at upload time).
  static Future<XFile> prepareForPublish(XFile source) async {
    if (kIsWeb) return source;
    final copy = await makeLocalCopy(source);
    return XFile(
      copy.path,
      name: source.name,
      mimeType: source.mimeType,
      length: await copy.length(),
    );
  }

  static Future<File> makeLocalCopy(XFile source) async {
    final temporaryDirectory = await getTemporaryDirectory();
    final reelDirectory = Directory(
      '${temporaryDirectory.path}${Platform.pathSeparator}postgram_reels',
    );
    await reelDirectory.create(recursive: true);

    final extension = _extensionFor(source);
    final destination = File(
      '${reelDirectory.path}${Platform.pathSeparator}'
      'reel_${DateTime.now().microsecondsSinceEpoch}$extension',
    );

    try {
      await source.saveTo(destination.path);
      if (!await destination.exists() || await destination.length() == 0) {
        throw const FileSystemException('The selected video is empty.');
      }
      return destination;
    } catch (_) {
      if (await destination.exists()) await destination.delete();
      rethrow;
    }
  }

  static String _extensionFor(XFile source) {
    final name = source.name.isNotEmpty ? source.name : source.path;
    final match = RegExp(r'\.[a-zA-Z0-9]{2,8}$').firstMatch(name);
    if (match != null) return match.group(0)!.toLowerCase();
    return switch (source.mimeType?.toLowerCase()) {
      'video/quicktime' => '.mov',
      'video/webm' => '.webm',
      'video/x-m4v' => '.m4v',
      _ => '.mp4',
    };
  }
}
