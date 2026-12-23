import 'dart:io';

import 'package:ffmpeg_kit_flutter_new_min/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_min/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new_min/return_code.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:postgram/features/editor/models/edit_filter_model.dart';

/// Handles real FFmpeg-backed photo and video editing exports, cover frame
/// extraction, and cross-platform image fallback processing.
class MediaEditorService {
  const MediaEditorService._();

  static bool get _supportsFfmpegKit =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);

  static Future<Directory> _editorTempDir() async {
    final base = await getTemporaryDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}postgram_editor');
    await dir.create(recursive: true);
    return dir;
  }

  /// Ensures [source] (local path or http/https URL) is available as a local [File].
  static Future<File> _resolveLocalFile(
    String source, {
    required String defaultExtension,
  }) async {
    if (source.startsWith('http://') || source.startsWith('https://')) {
      final response = await http.get(Uri.parse(source));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError(
          'Failed to download media (${response.statusCode}).',
        );
      }
      final dir = await _editorTempDir();
      final out = File(
        '${dir.path}${Platform.pathSeparator}'
        'src_${DateTime.now().microsecondsSinceEpoch}.$defaultExtension',
      );
      await out.writeAsBytes(response.bodyBytes, flush: true);
      return out;
    }

    final file = File(source);
    if (!await file.exists() || await file.length() == 0) {
      throw StateError('Media file does not exist or is empty.');
    }
    return file;
  }

  /// Exports an edited photo to a local JPEG file using FFmpegKit (or `image`
  /// package fallback on platforms without FFmpegKit).
  static Future<File> exportEditedPhoto({
    required String imageUrl,
    required PhotoAdjustments adjustments,
    bool flipHorizontal = false,
  }) async {
    final isRemote =
        imageUrl.startsWith('http://') || imageUrl.startsWith('https://');
    final sourceFile = await _resolveLocalFile(
      imageUrl,
      defaultExtension: 'jpg',
    );
    final dir = await _editorTempDir();
    final outputFile = File(
      '${dir.path}${Platform.pathSeparator}'
      'photo_edited_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );

    try {
      if (_supportsFfmpegKit) {
        final filters = _buildPhotoFilterChain(
          adjustments,
          flipHorizontal: flipHorizontal,
        );
        final args = <String>[
          '-y',
          '-i',
          sourceFile.path,
          if (filters.isNotEmpty) ...['-vf', filters.join(',')],
          '-q:v',
          '2',
          outputFile.path,
        ];

        final session = await FFmpegKit.executeWithArguments(args);
        final rc = await session.getReturnCode();
        if (ReturnCode.isSuccess(rc) &&
            await outputFile.exists() &&
            await outputFile.length() > 0) {
          return outputFile;
        }
      }

      // Fallback using `package:image` (also used on Linux/Windows desktop).
      final bytes = await sourceFile.readAsBytes();
      var decoded = img.decodeImage(bytes);
      if (decoded == null) {
        throw StateError('Could not decode image.');
      }

      final rotationDeg = ((adjustments.rotation ?? 0) % 360).round();
      if (rotationDeg != 0) {
        decoded = img.copyRotate(decoded, angle: rotationDeg);
      }

      if (flipHorizontal) {
        decoded = img.flipHorizontal(decoded);
      }

      final crop = adjustments.cropRect;
      if (crop != null) {
        final cx = (crop.left.clamp(0.0, 0.99) * decoded.width).round();
        final cy = (crop.top.clamp(0.0, 0.99) * decoded.height).round();
        final cw = (crop.width.clamp(0.01, 1.0) * decoded.width)
            .round()
            .clamp(1, decoded.width - cx);
        final ch = (crop.height.clamp(0.01, 1.0) * decoded.height)
            .round()
            .clamp(1, decoded.height - cy);
        decoded = img.copyCrop(decoded, x: cx, y: cy, width: cw, height: ch);
      }

      if (adjustments.brightness != 0 ||
          adjustments.contrast != 0 ||
          adjustments.saturation != 0) {
        decoded = img.adjustColor(
          decoded,
          brightness: 1.0 + (adjustments.brightness / 100.0) * 0.5,
          contrast: 1.0 + (adjustments.contrast / 100.0) * 0.5,
          saturation: (1.0 + (adjustments.saturation / 100.0)).clamp(0.0, 2.5),
        );
      }

      if (adjustments.warmth != 0) {
        final w = (adjustments.warmth / 100.0) * 0.15;
        final rGain = 1.0 + w;
        final bGain = 1.0 - w;
        for (final pixel in decoded) {
          pixel
            ..r = (pixel.r * rGain).clamp(0, 255)
            ..b = (pixel.b * bGain).clamp(0, 255);
        }
      }

      final encoded = img.encodeJpg(decoded, quality: 92);
      await outputFile.writeAsBytes(encoded, flush: true);
      return outputFile;
    } finally {
      if (isRemote && await sourceFile.exists()) {
        await sourceFile.delete();
      }
    }
  }

  static List<String> _buildPhotoFilterChain(
    PhotoAdjustments adj, {
    bool flipHorizontal = false,
  }) {
    final filters = <String>[];

    final turns = (((adj.rotation ?? 0) / 90).round()) % 4;
    if (turns == 1 || turns == -3) {
      filters.add('transpose=1'); // 90 deg CW
    } else if (turns == 2 || turns == -2) {
      filters.add('hflip,vflip'); // 180 deg
    } else if (turns == 3 || turns == -1) {
      filters.add('transpose=2'); // 90 deg CCW
    }

    if (flipHorizontal) {
      filters.add('hflip');
    }

    final crop = adj.cropRect;
    if (crop != null) {
      final w = crop.width.clamp(0.05, 1.0).toStringAsFixed(4);
      final h = crop.height.clamp(0.05, 1.0).toStringAsFixed(4);
      final x = crop.left.clamp(0.0, 0.95).toStringAsFixed(4);
      final y = crop.top.clamp(0.0, 0.95).toStringAsFixed(4);
      filters.add('crop=iw*$w:ih*$h:iw*$x:ih*$y');
    }

    if (adj.brightness != 0 || adj.contrast != 0 || adj.saturation != 0) {
      final b = (adj.brightness / 200.0).clamp(-1.0, 1.0).toStringAsFixed(3);
      final c = (1.0 + adj.contrast / 100.0).clamp(0.1, 2.0).toStringAsFixed(3);
      final s =
          (1.0 + adj.saturation / 100.0).clamp(0.0, 3.0).toStringAsFixed(3);
      filters.add('eq=brightness=$b:contrast=$c:saturation=$s');
    }

    if (adj.warmth != 0) {
      final w = (adj.warmth / 400.0).clamp(-0.5, 0.5).toStringAsFixed(3);
      final negW = (-adj.warmth / 400.0).clamp(-0.5, 0.5).toStringAsFixed(3);
      filters.add('colorbalance=rs=$w:bs=$negW');
    }

    return filters;
  }

  /// Extracts a single JPEG cover frame from [videoPath] at [position] via FFmpeg.
  static Future<File> extractCoverFrame({
    required String videoPath,
    required Duration position,
  }) async {
    if (!_supportsFfmpegKit) {
      throw UnsupportedError('FFmpegKit is only available on Android/iOS/macOS.');
    }
    final source = File(videoPath);
    if (!await source.exists()) {
      throw StateError('Video file not found.');
    }

    final dir = await _editorTempDir();
    final outFile = File(
      '${dir.path}${Platform.pathSeparator}'
      'cover_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    final posSec = (position.inMilliseconds / 1000.0).toStringAsFixed(3);

    final session = await FFmpegKit.executeWithArguments([
      '-y',
      '-ss',
      posSec,
      '-i',
      source.path,
      '-frames:v',
      '1',
      '-q:v',
      '2',
      outFile.path,
    ]);
    final rc = await session.getReturnCode();
    if (!ReturnCode.isSuccess(rc) ||
        !await outFile.exists() ||
        await outFile.length() == 0) {
      final logs = await session.getAllLogsAsString();
      throw StateError('Failed to extract cover frame. $logs');
    }
    return outFile;
  }

  /// Exports an edited video via FFmpegKit with trim, speed, rotation,
  /// resolution scaling, color adjustments, and audio volume/mute.
  static Future<File> exportEditedVideo({
    required String videoPath,
    Duration? trimStart,
    Duration? trimEnd,
    double speed = 1.0,
    double volume = 1.0,
    bool isMuted = false,
    int rotationQuarterTurns = 0,
    bool flipHorizontal = false,
    String resolution = '1080P',
    double brightness = 0,
    double contrast = 0,
    double saturation = 0,
    double warmth = 0,
  }) async {
    if (!_supportsFfmpegKit) {
      throw UnsupportedError('FFmpegKit is only available on Android/iOS/macOS.');
    }

    final source = File(videoPath);
    if (!await source.exists() || await source.length() == 0) {
      throw StateError('Video file is missing or empty.');
    }

    final dir = await _editorTempDir();
    final outputFile = File(
      '${dir.path}${Platform.pathSeparator}'
      'video_edited_${DateTime.now().microsecondsSinceEpoch}.mp4',
    );

    final probeSession = await FFprobeKit.getMediaInformation(source.path);
    final info = probeSession.getMediaInformation();
    final hasAudio = info?.getStreams().any(
              (s) => s.getType() == 'audio',
            ) ??
        false;

    final args = <String>['-y'];

    if (trimStart != null && trimStart > Duration.zero) {
      args.addAll([
        '-ss',
        (trimStart.inMilliseconds / 1000.0).toStringAsFixed(3),
      ]);
    }
    args.addAll(['-i', source.path]);

    if (trimEnd != null && trimEnd > (trimStart ?? Duration.zero)) {
      final clipDuration = trimEnd - (trimStart ?? Duration.zero);
      args.addAll([
        '-t',
        (clipDuration.inMilliseconds / 1000.0).toStringAsFixed(3),
      ]);
    }

    // Video filters
    final vFilters = <String>[];
    final clampedSpeed = speed.clamp(0.25, 2.0);
    if ((clampedSpeed - 1.0).abs() > 0.01) {
      vFilters.add('setpts=${(1.0 / clampedSpeed).toStringAsFixed(4)}*PTS');
    }

    final turns = rotationQuarterTurns % 4;
    if (turns == 1) {
      vFilters.add('transpose=1');
    } else if (turns == 2) {
      vFilters.add('hflip,vflip');
    } else if (turns == 3) {
      vFilters.add('transpose=2');
    }

    if (flipHorizontal) {
      vFilters.add('hflip');
    }

    final targetHeight = _resolutionHeight(resolution);
    if (targetHeight != null) {
      vFilters.add("scale=-2:'min(ih,$targetHeight)'");
    }

    if (brightness != 0 || contrast != 0 || saturation != 0) {
      final b = (brightness / 200.0).clamp(-1.0, 1.0).toStringAsFixed(3);
      final c = (1.0 + contrast / 100.0).clamp(0.1, 2.0).toStringAsFixed(3);
      final s = (1.0 + saturation / 100.0).clamp(0.0, 3.0).toStringAsFixed(3);
      vFilters.add('eq=brightness=$b:contrast=$c:saturation=$s');
    }

    if (warmth != 0) {
      final w = (warmth / 400.0).clamp(-0.5, 0.5).toStringAsFixed(3);
      final negW = (-warmth / 400.0).clamp(-0.5, 0.5).toStringAsFixed(3);
      vFilters.add('colorbalance=rs=$w:bs=$negW');
    }

    if (vFilters.isNotEmpty) {
      args.addAll(['-vf', vFilters.join(',')]);
    }

    // Audio filters
    if (!hasAudio || isMuted || volume <= 0.0) {
      args.add('-an');
    } else {
      final aFilters = <String>[];
      if ((clampedSpeed - 1.0).abs() > 0.01) {
        aFilters.addAll(_buildAtempoChain(clampedSpeed));
      }
      if ((volume - 1.0).abs() > 0.01) {
        aFilters.add('volume=${volume.clamp(0.0, 2.0).toStringAsFixed(2)}');
      }
      if (aFilters.isNotEmpty) {
        args.addAll(['-af', aFilters.join(',')]);
      }
      args.addAll(['-c:a', 'aac', '-b:a', '192k']);
    }

    args.addAll([
      '-c:v',
      'libx264',
      '-preset',
      'veryfast',
      '-crf',
      '23',
      '-pix_fmt',
      'yuv420p',
      '-movflags',
      '+faststart',
      outputFile.path,
    ]);

    final session = await FFmpegKit.executeWithArguments(args);
    final rc = await session.getReturnCode();
    if (!ReturnCode.isSuccess(rc) ||
        !await outputFile.exists() ||
        await outputFile.length() == 0) {
      if (await outputFile.exists()) await outputFile.delete();
      final logs = await session.getAllLogsAsString();
      throw StateError('Video export failed. $logs');
    }
    return outputFile;
  }

  static int? _resolutionHeight(String resolution) {
    switch (resolution.toUpperCase()) {
      case '480P':
        return 480;
      case '720P':
        return 720;
      case '1080P':
        return 1080;
      case '4K':
        return 2160;
      default:
        return null;
    }
  }

  static List<String> _buildAtempoChain(double speed) {
    // FFmpeg `atempo` accepts [0.5, 2.0] per filter instance.
    if (speed < 0.5) {
      final half = (speed / 0.5).clamp(0.5, 2.0);
      return ['atempo=0.5', 'atempo=${half.toStringAsFixed(3)}'];
    }
    return ['atempo=${speed.clamp(0.5, 2.0).toStringAsFixed(3)}'];
  }
}
