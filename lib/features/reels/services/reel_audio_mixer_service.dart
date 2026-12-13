import 'dart:io';

import 'package:ffmpeg_kit_flutter_new_min/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_min/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new_min/return_code.dart';
import 'package:path_provider/path_provider.dart';
import 'package:postgram/features/reels/models/reel_sound_model.dart';

/// Downloads a selected sound, mixes it with a reel's recorded audio, and
/// returns a local MP4 ready for preview and Cloudinary upload.
class ReelAudioMixerService {
  const ReelAudioMixerService._();

  static Future<File> mixTrackIntoVideo({
    required File videoFile,
    required String audioUrl,
    required String musicId,
  }) async {
    if (!await videoFile.exists() || await videoFile.length() == 0) {
      throw StateError('The recorded video is missing or empty.');
    }

    final workingDirectory = await getTemporaryDirectory();
    final reelDirectory = Directory(
      '${workingDirectory.path}${Platform.pathSeparator}postgram_reels',
    );
    await reelDirectory.create(recursive: true);

    final soundFile = await _downloadSound(audioUrl, musicId, reelDirectory);
    final output = File(
      '${reelDirectory.path}${Platform.pathSeparator}'
      'reel_mixed_${DateTime.now().microsecondsSinceEpoch}.mp4',
    );

    try {
      final probeSession = await FFprobeKit.getMediaInformation(videoFile.path);
      final sourceInfo = probeSession.getMediaInformation();
      if (sourceInfo == null) {
        throw StateError('Could not inspect the recorded video.');
      }
      final hasOriginalAudio = sourceInfo.getStreams().any(
        (stream) => stream.getType() == 'audio',
      );

      final arguments = <String>[
        '-y',
        '-i',
        videoFile.path,
        '-stream_loop',
        '-1',
        '-i',
        soundFile.path,
      ];

      if (hasOriginalAudio) {
        arguments.addAll([
          '-filter_complex',
          '[0:a:0]volume=0.55[original];'
              '[1:a:0]volume=0.9[music];'
              '[original][music]amix=inputs=2:duration=first:'
              'dropout_transition=2:normalize=1[aout]',
          '-map',
          '0:v:0',
          '-map',
          '[aout]',
        ]);
      } else {
        arguments.addAll(['-map', '0:v:0', '-map', '1:a:0']);
      }

      arguments.addAll([
        '-c:v',
        'copy',
        '-c:a',
        'aac',
        '-b:a',
        '192k',
        '-shortest',
        '-movflags',
        '+faststart',
        output.path,
      ]);

      final session = await FFmpegKit.executeWithArguments(arguments);
      final returnCode = await session.getReturnCode();
      if (!ReturnCode.isSuccess(returnCode) ||
          !await output.exists() ||
          await output.length() == 0) {
        final logs = await session.getAllLogsAsString();
        throw StateError('Could not add the selected sound. $logs');
      }
      return output;
    } catch (_) {
      if (await output.exists()) await output.delete();
      rethrow;
    } finally {
      if (await soundFile.exists()) await soundFile.delete();
    }
  }

  static Future<File> _downloadSound(
    String url,
    String musicId,
    Directory directory,
  ) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      throw StateError('This selected sound has no downloadable audio URL.');
    }

    final isOriginal = musicId.startsWith(ReelSound.originalPrefix);
    final pathExtension = uri.pathSegments.isEmpty
        ? ''
        : _knownExtension(uri.pathSegments.last);
    final extension = isOriginal
        ? '.mp4'
        : (pathExtension.isNotEmpty ? pathExtension : '.mp3');
    final target = File(
      '${directory.path}${Platform.pathSeparator}'
      'reel_sound_${DateTime.now().microsecondsSinceEpoch}$extension',
    );
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 25);

    try {
      final request = await client
          .getUrl(uri)
          .timeout(const Duration(seconds: 30));
      final response = await request.close().timeout(
        const Duration(minutes: 3),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'Sound download returned HTTP ${response.statusCode}.',
          uri: uri,
        );
      }
      final sink = target.openWrite();
      await response.pipe(sink).timeout(const Duration(minutes: 5));
      if (!await target.exists() || await target.length() == 0) {
        throw StateError('The selected sound download was empty.');
      }
      return target;
    } catch (_) {
      if (await target.exists()) await target.delete();
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  static String _knownExtension(String filename) {
    final match = RegExp(
      r'\.(mp3|m4a|aac|wav|mp4|mov|m4v|webm)$',
      caseSensitive: false,
    ).firstMatch(filename);
    return match?.group(0)?.toLowerCase() ?? '';
  }
}
