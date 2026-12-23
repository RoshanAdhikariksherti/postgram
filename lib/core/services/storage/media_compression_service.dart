import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:ffmpeg_kit_flutter_new_min/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_min/return_code.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// Standard file size limits across the application.
class MediaSizeLimits {
  MediaSizeLimits._();

  static const int chatMaxImageBytes = 5 * 1024 * 1024; // 5 MB
  static const int chatMaxDocumentBytes = 20 * 1024 * 1024; // 20 MB
  static const int chatMaxVideoBytes = 80 * 1024 * 1024; // 80 MB
  static const int chatMaxAudioBytes = 25 * 1024 * 1024; // 25 MB

  // Project-wide caps for non-chat uploads. Every upload path enforces one of
  // these AFTER compression, so oversized media never reaches cloud storage.
  static const int avatarMaxImageBytes = 8 * 1024 * 1024; // 8 MB
  static const int postMaxImageBytes = 10 * 1024 * 1024; // 10 MB
  static const int postMaxVideoBytes = 200 * 1024 * 1024; // 200 MB
  static const int storyMaxVideoBytes = 100 * 1024 * 1024; // 100 MB
  static const int reelMaxVideoBytes = 200 * 1024 * 1024; // 200 MB
  static const int libraryMaxAudioBytes = 50 * 1024 * 1024; // 50 MB

  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

/// Thrown when a media file still exceeds the allowed limit after compression.
class MediaSizeLimitException implements Exception {
  final String mediaLabel;
  final int maxBytes;
  final int actualBytes;

  const MediaSizeLimitException({
    required this.mediaLabel,
    required this.maxBytes,
    required this.actualBytes,
  });

  String get message =>
      'Please choose a $mediaLabel of ${MediaSizeLimits.formatBytes(maxBytes)} '
      'or less (selected ${MediaSizeLimits.formatBytes(actualBytes)}).';

  @override
  String toString() => message;
}

/// Pick-time guard so oversized files are rejected with a friendly message
/// BEFORE any compression or upload attempt.
class MediaSizeGuard {
  MediaSizeGuard._();

  /// Returns null when [actualBytes] is within [maxBytes]; otherwise returns a
  /// ready-to-show message like "Please choose an Image of 8.0 MB or less
  /// (selected 9.0 MB)."
  static String? check(
    int? actualBytes, {
    required int maxBytes,
    required String mediaLabel,
  }) {
    if (actualBytes == null || actualBytes <= 0 || actualBytes <= maxBytes) {
      return null;
    }
    return 'Please choose a $mediaLabel of '
        '${MediaSizeLimits.formatBytes(maxBytes)} or less '
        '(selected ${MediaSizeLimits.formatBytes(actualBytes)}).';
  }

  /// File-based variant accepting `dart:io` [File] or `XFile` (via `.path`).
  static String? checkFile(
    Object? file, {
    required int maxBytes,
    required String mediaLabel,
  }) {
    if (file == null) return null;
    if (file is File) {
      try {
        return check(
          file.lengthSync(),
          maxBytes: maxBytes,
          mediaLabel: mediaLabel,
        );
      } catch (_) {
        return null;
      }
    }
    try {
      final length = (file as dynamic).lengthSync() as int;
      return check(length, maxBytes: maxBytes, mediaLabel: mediaLabel);
    } catch (_) {
      try {
        final path = (file as dynamic).path as String?;
        if (path != null && path.isNotEmpty) {
          final ioFile = File(path);
          if (ioFile.existsSync()) {
            return check(
              ioFile.lengthSync(),
              maxBytes: maxBytes,
              mediaLabel: mediaLabel,
            );
          }
        }
      } catch (_) {}
      return null;
    }
  }
}

/// Result of compressing an image, GIF, video, or document before display/upload.
class CompressedMediaResult {
  final Uint8List bytes;
  final String fileName;
  final String contentType;
  final int originalSize;
  final int compressedSize;
  final bool wasCompressed;
  final String? tempFilePath;

  const CompressedMediaResult({
    required this.bytes,
    required this.fileName,
    required this.contentType,
    required this.originalSize,
    required this.compressedSize,
    required this.wasCompressed,
    this.tempFilePath,
  });

  double get savedPercent => originalSize <= 0
      ? 0
      : ((originalSize - compressedSize) / originalSize) * 100;
}

/// Centralized media compression service used project-wide before loading
/// media into UI previews or uploading to cloud storage.
class MediaCompressionService {
  const MediaCompressionService();

  static final _alreadyCompressedDocExtensions = <String>{
    'zip',
    '7z',
    'rar',
    'gz',
    'bz2',
    'xz',
    'tar',
  };

  /// Compresses an image (or animated GIF) before display and upload.
  Future<CompressedMediaResult> compressImageBytes(
    Uint8List bytes, {
    required String fileName,
    String contentType = 'image/jpeg',
    int? maxBytes,
    int maxDimension = 1920,
    int initialQuality = 80,
  }) async {
    if (bytes.isEmpty) {
      throw StateError('The selected image file is empty.');
    }

    if (_isGif(bytes, fileName, contentType)) {
      return compressGifBytes(
        bytes,
        fileName: fileName,
        maxBytes: maxBytes,
      );
    }

    final originalSize = bytes.length;
    Uint8List bestBytes = bytes;
    String outName = _ensureImageExtension(fileName);
    String outContentType = 'image/jpeg';

    final qualitySteps = <int>[initialQuality, 68, 55, 42, 30];
    final dimSteps = <int>[
      maxDimension,
      maxDimension > 1280 ? 1280 : maxDimension,
      960,
      720,
    ];

    for (var i = 0; i < qualitySteps.length; i++) {
      final quality = qualitySteps[i];
      final dim = dimSteps[i < dimSteps.length ? i : dimSteps.length - 1];

      final candidate = await _compressSingleImagePass(
        bytes,
        maxDimension: dim,
        quality: quality,
      );

      if (candidate != null && candidate.isNotEmpty) {
        if (candidate.length < bestBytes.length || i > 0) {
          bestBytes = candidate;
        }
      }

      if (maxBytes == null || bestBytes.length <= maxBytes) {
        break;
      }
    }

    if (maxBytes != null && bestBytes.length > maxBytes) {
      throw MediaSizeLimitException(
        mediaLabel: 'Image',
        maxBytes: maxBytes,
        actualBytes: bestBytes.length,
      );
    }

    final wasCompressed = bestBytes.length < originalSize;
    if (!wasCompressed) {
      outContentType = contentType;
      outName = fileName;
    }

    return CompressedMediaResult(
      bytes: bestBytes,
      fileName: outName,
      contentType: outContentType,
      originalSize: originalSize,
      compressedSize: bestBytes.length,
      wasCompressed: wasCompressed,
    );
  }

  /// Compresses an image [File] and writes a temp compressed file if needed.
  Future<CompressedMediaResult> compressImageFile(
    File file, {
    String? fileName,
    String contentType = 'image/jpeg',
    int? maxBytes,
    int maxDimension = 1920,
    int initialQuality = 80,
    bool writeTempFile = false,
  }) async {
    final bytes = await file.readAsBytes();
    final resolvedName = fileName ?? file.uri.pathSegments.last;
    final result = await compressImageBytes(
      bytes,
      fileName: resolvedName,
      contentType: contentType,
      maxBytes: maxBytes,
      maxDimension: maxDimension,
      initialQuality: initialQuality,
    );

    if (!writeTempFile) return result;
    final tempPath = await _writeToTempFile(result.bytes, result.fileName);
    return CompressedMediaResult(
      bytes: result.bytes,
      fileName: result.fileName,
      contentType: result.contentType,
      originalSize: result.originalSize,
      compressedSize: result.compressedSize,
      wasCompressed: result.wasCompressed,
      tempFilePath: tempPath,
    );
  }

  /// Compresses an animated GIF using FFmpeg palette optimization, with
  /// fallback to pure-Dart resizing when FFmpeg is unavailable.
  Future<CompressedMediaResult> compressGifBytes(
    Uint8List bytes, {
    required String fileName,
    int? maxBytes,
  }) async {
    if (bytes.isEmpty) {
      throw StateError('The selected GIF file is empty.');
    }
    final originalSize = bytes.length;
    Uint8List bestBytes = bytes;

    try {
      final tempDir = await getTemporaryDirectory();
      final ts = DateTime.now().microsecondsSinceEpoch;
      final inFile = File('${tempDir.path}${Platform.pathSeparator}in_$ts.gif');
      final outFile =
          File('${tempDir.path}${Platform.pathSeparator}out_$ts.gif');
      await inFile.writeAsBytes(bytes, flush: true);

      try {
        final session = await FFmpegKit.executeWithArguments([
          '-y',
          '-i',
          inFile.path,
          '-vf',
          "fps=12,scale='min(480,iw)':-1:flags=lanczos,split[s0][s1];[s0]palettegen=max_colors=128[p];[s1][p]paletteuse=dither=bayer",
          outFile.path,
        ]);
        final rc = await session.getReturnCode();
        if (ReturnCode.isSuccess(rc) && await outFile.exists()) {
          final compressed = await outFile.readAsBytes();
          if (compressed.isNotEmpty && compressed.length < bestBytes.length) {
            bestBytes = compressed;
          }
        }
      } finally {
        await _safeDelete(inFile);
        await _safeDelete(outFile);
      }
    } catch (_) {
      // FFmpeg unavailable on desktop/test: try pure-Dart GIF resize if needed.
      if (maxBytes != null && bestBytes.length > maxBytes) {
        final resized = _tryPureDartGifResize(bytes, maxWidth: 480);
        if (resized != null && resized.length < bestBytes.length) {
          bestBytes = resized;
        }
      }
    }

    if (maxBytes != null && bestBytes.length > maxBytes) {
      throw MediaSizeLimitException(
        mediaLabel: 'GIF',
        maxBytes: maxBytes,
        actualBytes: bestBytes.length,
      );
    }

    return CompressedMediaResult(
      bytes: bestBytes,
      fileName: fileName,
      contentType: 'image/gif',
      originalSize: originalSize,
      compressedSize: bestBytes.length,
      wasCompressed: bestBytes.length < originalSize,
    );
  }

  /// Compresses a video [File] via FFmpegKit (H.264/AAC), with a stronger
  /// second pass if [maxBytes] is exceeded. Gracefully falls back on platforms
  /// without FFmpeg.
  Future<CompressedMediaResult> compressVideoFile(
    File file, {
    String? fileName,
    String contentType = 'video/mp4',
    int? maxBytes,
  }) async {
    final originalBytes = await file.readAsBytes();
    if (originalBytes.isEmpty) {
      throw StateError('The selected video file is empty.');
    }
    final originalSize = originalBytes.length;
    final resolvedName = _ensureMp4Extension(
      fileName ?? file.uri.pathSegments.last,
    );

    String? bestTempPath;
    Uint8List bestBytes = originalBytes;

    try {
      final tempDir = await getTemporaryDirectory();
      final ts = DateTime.now().microsecondsSinceEpoch;
      final pass1Path =
          '${tempDir.path}${Platform.pathSeparator}v1_$ts.mp4';

      final rc1 = await _runVideoTranscode(
        inputPath: file.path,
        outputPath: pass1Path,
        maxWidth: 1280,
        crf: 28,
        audioBitrate: '128k',
      );

      if (ReturnCode.isSuccess(rc1)) {
        final out1 = File(pass1Path);
        if (await out1.exists()) {
          final bytes1 = await out1.readAsBytes();
          if (bytes1.isNotEmpty && bytes1.length < bestBytes.length) {
            bestBytes = bytes1;
            bestTempPath = pass1Path;
          } else {
            await _safeDelete(out1);
          }
        }
      }

      // Second stronger pass if chat/upload maxBytes limit is still exceeded.
      if (maxBytes != null && bestBytes.length > maxBytes) {
        final pass2Path =
            '${tempDir.path}${Platform.pathSeparator}v2_$ts.mp4';
        final rc2 = await _runVideoTranscode(
          inputPath: file.path,
          outputPath: pass2Path,
          maxWidth: 720,
          crf: 33,
          audioBitrate: '96k',
        );
        if (ReturnCode.isSuccess(rc2)) {
          final out2 = File(pass2Path);
          if (await out2.exists()) {
            final bytes2 = await out2.readAsBytes();
            if (bytes2.isNotEmpty && bytes2.length < bestBytes.length) {
              if (bestTempPath != null) {
                await _safeDelete(File(bestTempPath));
              }
              bestBytes = bytes2;
              bestTempPath = pass2Path;
            } else {
              await _safeDelete(out2);
            }
          }
        }
      }
    } catch (_) {
      // FFmpeg unavailable (e.g. Windows/Linux/unit tests): fall back cleanly.
    }

    if (maxBytes != null && bestBytes.length > maxBytes) {
      throw MediaSizeLimitException(
        mediaLabel: 'Video',
        maxBytes: maxBytes,
        actualBytes: bestBytes.length,
      );
    }

    return CompressedMediaResult(
      bytes: bestBytes,
      fileName: resolvedName,
      contentType: contentType,
      originalSize: originalSize,
      compressedSize: bestBytes.length,
      wasCompressed: bestBytes.length < originalSize,
      tempFilePath: bestTempPath ?? file.path,
    );
  }

  /// Compresses raw video bytes by staging a temporary input file for FFmpeg.
  Future<CompressedMediaResult> compressVideoBytes(
    Uint8List bytes, {
    required String fileName,
    String contentType = 'video/mp4',
    int? maxBytes,
  }) async {
    if (bytes.isEmpty) {
      throw StateError('The selected video file is empty.');
    }
    try {
      final tempDir = await getTemporaryDirectory();
      final ts = DateTime.now().microsecondsSinceEpoch;
      final inFile = File(
        '${tempDir.path}${Platform.pathSeparator}vin_$ts.mp4',
      );
      await inFile.writeAsBytes(bytes, flush: true);
      try {
        return await compressVideoFile(
          inFile,
          fileName: fileName,
          contentType: contentType,
          maxBytes: maxBytes,
        );
      } finally {
        await _safeDelete(inFile);
      }
    } catch (e) {
      if (e is MediaSizeLimitException) rethrow;
      if (maxBytes != null && bytes.length > maxBytes) {
        throw MediaSizeLimitException(
          mediaLabel: 'Video',
          maxBytes: maxBytes,
          actualBytes: bytes.length,
        );
      }
      return CompressedMediaResult(
        bytes: bytes,
        fileName: fileName,
        contentType: contentType,
        originalSize: bytes.length,
        compressedSize: bytes.length,
        wasCompressed: false,
      );
    }
  }

  /// Compresses a document/file using ZIP when it meaningfully reduces size
  /// (>= 8% reduction), and enforces [maxBytes].
  Future<CompressedMediaResult> compressDocumentBytes(
    Uint8List bytes, {
    required String fileName,
    String contentType = 'application/octet-stream',
    int? maxBytes,
  }) async {
    if (bytes.isEmpty) {
      throw StateError('The selected document is empty.');
    }
    final originalSize = bytes.length;
    final baseName = fileName.split(RegExp(r'[/\\]')).last;
    final ext = baseName.contains('.')
        ? baseName.split('.').last.toLowerCase()
        : '';

    Uint8List finalBytes = bytes;
    String finalName = baseName;
    String finalContentType = contentType;
    bool wasCompressed = false;

    if (!_alreadyCompressedDocExtensions.contains(ext)) {
      final archive = Archive()
        ..addFile(ArchiveFile(baseName, bytes.length, bytes));
      final encoded = ZipEncoder().encode(archive);
      final zipBytes = Uint8List.fromList(encoded);
      // Use compressed archive when it meaningfully reduces payload size.
      if (zipBytes.length < (originalSize * 0.92).floor()) {
        finalBytes = zipBytes;
        finalName = '$baseName.zip';
        finalContentType = 'application/zip';
        wasCompressed = true;
      }
    }

    if (maxBytes != null && finalBytes.length > maxBytes) {
      throw MediaSizeLimitException(
        mediaLabel: 'Document',
        maxBytes: maxBytes,
        actualBytes: finalBytes.length,
      );
    }

    return CompressedMediaResult(
      bytes: finalBytes,
      fileName: finalName,
      contentType: finalContentType,
      originalSize: originalSize,
      compressedSize: finalBytes.length,
      wasCompressed: wasCompressed,
    );
  }

  Future<CompressedMediaResult> compressDocumentFile(
    File file, {
    String? fileName,
    String contentType = 'application/octet-stream',
    int? maxBytes,
  }) async {
    final bytes = await file.readAsBytes();
    return compressDocumentBytes(
      bytes,
      fileName: fileName ?? file.uri.pathSegments.last,
      contentType: contentType,
      maxBytes: maxBytes,
    );
  }

  // ── Internal Helpers ──────────────────────────────────────────────────────

  Future<Uint8List?> _compressSingleImagePass(
    Uint8List bytes, {
    required int maxDimension,
    required int quality,
  }) async {
    try {
      final nativeBytes = await FlutterImageCompress.compressWithList(
        bytes,
        minWidth: maxDimension,
        minHeight: maxDimension,
        quality: quality,
        format: CompressFormat.jpeg,
      );
      if (nativeBytes.isNotEmpty) return nativeBytes;
    } catch (_) {
      // MissingPluginException on Windows/Linux/tests -> fall back to pure Dart.
    }
    return _compressImagePureDart(
      bytes,
      maxDimension: maxDimension,
      quality: quality,
    );
  }

  Uint8List? _compressImagePureDart(
    Uint8List bytes, {
    required int maxDimension,
    required int quality,
  }) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;

    var processed = decoded;
    if (decoded.width > maxDimension || decoded.height > maxDimension) {
      processed = decoded.width >= decoded.height
          ? img.copyResize(decoded, width: maxDimension)
          : img.copyResize(decoded, height: maxDimension);
    }

    return Uint8List.fromList(img.encodeJpg(processed, quality: quality));
  }

  Uint8List? _tryPureDartGifResize(Uint8List bytes, {required int maxWidth}) {
    try {
      final decoded = img.decodeGif(bytes);
      if (decoded == null) return null;
      if (decoded.width <= maxWidth) return null;
      final resized = img.copyResize(decoded, width: maxWidth);
      return Uint8List.fromList(img.encodeGif(resized));
    } catch (_) {
      return null;
    }
  }

  Future<ReturnCode?> _runVideoTranscode({
    required String inputPath,
    required String outputPath,
    required int maxWidth,
    required int crf,
    required String audioBitrate,
  }) async {
    final session = await FFmpegKit.executeWithArguments([
      '-y',
      '-i',
      inputPath,
      '-vf',
      "scale='min($maxWidth,iw)':-2",
      '-c:v',
      'libx264',
      '-preset',
      'veryfast',
      '-crf',
      '$crf',
      '-c:a',
      'aac',
      '-b:a',
      audioBitrate,
      '-movflags',
      '+faststart',
      outputPath,
    ]);
    return session.getReturnCode();
  }

  bool _isGif(Uint8List bytes, String fileName, String contentType) {
    if (contentType.toLowerCase() == 'image/gif' ||
        fileName.toLowerCase().endsWith('.gif')) {
      return true;
    }
    if (bytes.length >= 6) {
      final header = String.fromCharCodes(bytes.sublist(0, 6));
      if (header == 'GIF87a' || header == 'GIF89a') return true;
    }
    return false;
  }

  String _ensureImageExtension(String name) {
    final clean = name.split(RegExp(r'[/\\]')).last;
    final dot = clean.lastIndexOf('.');
    if (dot <= 0) return '$clean.jpg';
    return '${clean.substring(0, dot)}.jpg';
  }

  String _ensureMp4Extension(String name) {
    final clean = name.split(RegExp(r'[/\\]')).last;
    final dot = clean.lastIndexOf('.');
    if (dot <= 0) return '$clean.mp4';
    return '${clean.substring(0, dot)}.mp4';
  }

  Future<void> _safeDelete(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  Future<String> _writeToTempFile(Uint8List bytes, String fileName) async {
    final tempDir = await getTemporaryDirectory();
    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final file = File(
      '${tempDir.path}${Platform.pathSeparator}cmp_${DateTime.now().microsecondsSinceEpoch}_$safeName',
    );
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
}
