import 'dart:io';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/reels/services/reel_video_file_service.dart';

const Color _ink = Color(0xFF181233);
const Color _muted = Color(0xFF8C86A3);
const Color _line = Color(0xFFEAE4F6);
const Color _page = Color(0xFFF7F5FC);

/// Reel creation entry point: pick a video, preview it, then open the composer.
class VideoCreationScreen extends StatefulWidget {
  const VideoCreationScreen({super.key});

  @override
  State<VideoCreationScreen> createState() => _VideoCreationScreenState();
}

class _VideoCreationScreenState extends State<VideoCreationScreen> {
  final ImagePicker _picker = ImagePicker();
  File? _video;
  VideoPlayerController? _controller;
  String? _error;
  bool _picking = false;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _pickVideo(ImageSource source) async {
    if (_picking) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final XFile? picked = await _picker.pickVideo(source: source);
      if (picked == null) return;
      if (rejectOversizedMedia(
        context,
        picked,
        maxBytes: MediaSizeLimits.postMaxVideoBytes,
        mediaLabel: 'video',
      )) {
        return;
      }
      final file = await ReelVideoFileService.makeLocalCopy(picked);
      final controller = VideoPlayerController.file(file);
      try {
        await controller.initialize();
        await controller.setLooping(true);
      } catch (_) {
        await controller.dispose();
        if (await file.exists()) await file.delete();
        rethrow;
      }
      if (!mounted) {
        await controller.dispose();
        return;
      }
      await _controller?.dispose();
      setState(() {
        _video = file;
        _controller = controller;
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(
        () => _error = error.code.contains('denied')
            ? 'Photo access denied — allow it in settings to pick a video.'
            : 'Could not open this video. Try an MP4 or MOV video.',
      );
    } catch (error) {
      if (!mounted) return;
      debugPrint('Reel video preview initialization failed: $error');
      setState(
        () => _error = 'Could not preview that video. Try an MP4 or MOV video.',
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _next() {
    final video = _video;
    if (video == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Pick a video first')));
      return;
    }
    context.push(
      '/reels/publish',
      extra: <String, Object?>{'videoPath': video.path},
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _page,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: _ink, size: 24),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: const AppBarTitleWithLogo(
          child: Text(
            'Create Reel',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _video == null ? null : _next,
            child: Text(
              'Next',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: _video == null ? _muted : context.palette.brand,
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _line),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          AspectRatio(
            aspectRatio: 9 / 16,
            child: Container(
              decoration: BoxDecoration(
                color: _video == null ? Colors.white : Colors.black,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: _video == null ? _line : Colors.transparent,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: _video == null ? _placeholder() : _preview(),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: const TextStyle(fontSize: 12, color: Color(0xFFD1435B)),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: _picking
                        ? null
                        : () => _pickVideo(ImageSource.gallery),
                    icon: _picking
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.video_library_outlined, size: 18),
                    label: Text(
                      _video == null ? 'Choose video' : 'Choose another',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.palette.brand,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: _picking
                        ? null
                        : () => _pickVideo(ImageSource.camera),
                    icon: const Icon(Icons.videocam_outlined, size: 19),
                    label: const Text('Record video'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.palette.brand,
                      side: BorderSide(color: context.palette.brand),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Reels play vertically in the Reels tab. Preview your clip, add a title and description, then publish it.',
            style: TextStyle(fontSize: 11.5, color: _muted, height: 1.45),
          ),
        ],
      ),
    );
  }

  Widget _placeholder() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 58,
          height: 58,
          decoration: const BoxDecoration(
            color: Color(0xFFF1ECFC),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.movie_creation_outlined,
            size: 26,
            color: context.palette.brand,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'No video selected',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: _ink,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'MP4, MOV — keep it under 60 seconds',
          style: TextStyle(fontSize: 11.5, color: _muted),
        ),
      ],
    );
  }

  Widget _preview() {
    final controller = _controller;
    final ready = controller != null && controller.value.isInitialized;
    return GestureDetector(
      onTap: () {
        if (controller == null) return;
        setState(() {
          if (controller.value.isPlaying) {
            controller.pause();
          } else {
            controller.play();
          }
        });
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (ready)
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: controller.value.size.width,
                height: controller.value.size.height,
                child: VideoPlayer(controller),
              ),
            )
          else
            const Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white70,
                ),
              ),
            ),
          Positioned(
            bottom: 12,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    (controller?.value.isPlaying ?? false)
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    size: 14,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _durationLabel(controller),
                    style: const TextStyle(fontSize: 10.5, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _durationLabel(VideoPlayerController? controller) {
    final duration = controller?.value.duration;
    if (duration == null) return '--:--';
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
