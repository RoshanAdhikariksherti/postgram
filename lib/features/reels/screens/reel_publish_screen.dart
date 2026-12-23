import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_bytes_reader.dart'
    if (dart.library.js_interop)
        'package:postgram/core/services/storage/media_bytes_reader_web.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/reels/providers/reel_providers.dart';
import 'package:postgram/features/reels/services/reel_audio_mixer_service.dart';

/// Reel-specific publish form: title, description, optional thumbnail,
/// and an Upload button. Reels do not use the post composer options.
class ReelPublishScreen extends ConsumerStatefulWidget {
  /// Path of the recorded/selected video file to upload.
  final String? videoPath;
  final String? effect;
  final double? speed;
  final String? musicId;
  final String? musicName;
  final String? musicArtist;
  final String? musicUrl;

  /// Duet: reel this video was recorded alongside (rendered side-by-side).
  final String? duetOfReelId;

  /// Video comment reply: comment this reel answers.
  final String? replyToCommentId;

  const ReelPublishScreen({
    super.key,
    this.videoPath,
    this.effect,
    this.speed,
    this.musicId,
    this.musicName,
    this.musicArtist,
    this.musicUrl,
    this.duetOfReelId,
    this.replyToCommentId,
  });

  @override
  ConsumerState<ReelPublishScreen> createState() => _ReelPublishScreenState();
}

class _ReelPublishScreenState extends ConsumerState<ReelPublishScreen> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _picker = ImagePicker();

  File? _thumbnail;
  Uint8List? _thumbnailBytes;
  VideoPlayerController? _previewController;
  String? _previewError;
  bool _previewLoading = true;
  bool _uploading = false;
  double _uploadProgress = 0;
  File? _preparedVideo;
  String? _audioMixError;

  @override
  void initState() {
    super.initState();
    _titleController.addListener(() => setState(() {}));
    _loadVideoPreview();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _previewController?.dispose();
    super.dispose();
  }

  Future<void> _loadVideoPreview() async {
    final path = widget.videoPath;
    if (path == null || path.isEmpty) {
      setState(() {
        _previewLoading = false;
        _previewError = 'Choose a video to preview.';
      });
      return;
    }

    setState(() {
      _previewLoading = true;
      _previewError = null;
      _audioMixError = null;
      _preparedVideo = null;
    });
    final previousController = _previewController;
    _previewController = null;
    await previousController?.dispose();

    var previewFile = File(path);
    if ((widget.musicId?.trim().isNotEmpty ?? false)) {
      final audioUrl = widget.musicUrl?.trim() ?? '';
      if (audioUrl.isEmpty) {
        if (!mounted) return;
        setState(() {
          _previewLoading = false;
          _audioMixError =
              'The selected sound could not be resolved. Return and choose it again.';
          _previewError = _audioMixError;
        });
        return;
      }
      if (kIsWeb) {
        // Sound mixing runs through FFmpeg, which has no web build. On web the
        // selected sound is attached to the reel as metadata instead.
        debugPrint('Reel sound mixing is skipped on web.');
      } else {
        try {
          previewFile = await ReelAudioMixerService.mixTrackIntoVideo(
            videoFile: previewFile,
            audioUrl: audioUrl,
            musicId: widget.musicId!,
          );
          _preparedVideo = previewFile;
        } catch (error) {
          debugPrint('Could not mix selected reel sound: $error');
          if (!mounted) return;
          setState(() {
            _previewLoading = false;
            _audioMixError =
                'Could not add “${widget.musicName ?? 'selected sound'}”. Check your connection and retry.';
            _previewError = _audioMixError;
          });
          return;
        }
      }
    }

    // On web the video lives behind a blob: URL, which only the network-style
    // player can open.
    final controller = kIsWeb
        ? VideoPlayerController.networkUrl(Uri.parse(path))
        : VideoPlayerController.file(previewFile);
    try {
      await controller.initialize();
      await controller.setLooping(true);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _previewController = controller;
        _previewLoading = false;
      });
    } catch (error) {
      await controller.dispose();
      debugPrint('Reel publish preview failed: $error');
      if (!mounted) return;
      setState(() {
        _previewLoading = false;
        _previewError = 'Preview could not open. You can still try uploading.';
      });
    }
  }

  Future<void> _togglePreview() async {
    final controller = _previewController;
    if (controller == null || !controller.value.isInitialized) return;
    try {
      if (controller.value.isPlaying) {
        await controller.pause();
      } else {
        await controller.play();
      }
      if (mounted) setState(() {});
    } catch (error) {
      debugPrint('Reel preview playback failed: $error');
    }
  }

  bool get _canUpload =>
      !_uploading &&
      !_previewLoading &&
      _audioMixError == null &&
      _titleController.text.trim().isNotEmpty &&
      (widget.videoPath?.isNotEmpty ?? false);

  String get _videoName {
    final path = widget.videoPath ?? '';
    if (path.isEmpty) return 'No video selected';
    return path.split(RegExp(r'[\\/]')).last;
  }

  Future<void> _pickThumbnail() async {
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1080,
      );
      if (image != null && mounted) {
        if (kIsWeb) {
          // Web: keep the bytes in memory (the blob URL cannot back a File).
          final bytes = await readMediaBytes(image.path);
          final tooLarge = MediaSizeGuard.check(
            bytes.length,
            maxBytes: MediaSizeLimits.postMaxImageBytes,
            mediaLabel: 'thumbnail',
          );
          if (tooLarge != null) {
            if (!mounted) return;
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(tooLarge)));
            return;
          }
          setState(() => _thumbnailBytes = bytes);
          return;
        }
        if (rejectOversizedMedia(
          context,
          image,
          maxBytes: MediaSizeLimits.postMaxImageBytes,
          mediaLabel: 'thumbnail',
        )) {
          return;
        }
        setState(() => _thumbnail = File(image.path));
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not open gallery: $error')));
    }
  }

  Future<void> _upload() async {
    if (!_canUpload) {
      if (_titleController.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please add a title for your reel.')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Record or choose a video first, then upload.'),
          ),
        );
      }
      return;
    }

    final description = _descriptionController.text.trim();
    final hashtags = RegExp(
      r'#\w+',
    ).allMatches(description).map((m) => m.group(0)!).toList();

    setState(() {
      _uploading = true;
      _uploadProgress = 0;
    });
    try {
      // Web: the video sits behind a blob URL, so fetch the bytes up front.
      Uint8List? videoBytes;
      if (kIsWeb) {
        videoBytes = await readMediaBytes(widget.videoPath!);
        final tooLarge = MediaSizeGuard.check(
          videoBytes.length,
          maxBytes: MediaSizeLimits.reelMaxVideoBytes,
          mediaLabel: 'video',
        );
        if (tooLarge != null) {
          if (mounted) {
            setState(() => _uploading = false);
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(tooLarge)));
          }
          return;
        }
      }
      final durationSeconds =
          _previewController?.value.isInitialized == true
          ? _previewController!.value.duration.inSeconds
          : null;

      final createdReel = await ref
          .read(reelServiceProvider)
          .createReelFromFile(
            videoFile: _preparedVideo ?? File(widget.videoPath!),
            videoBytes: videoBytes,
            videoName: widget.videoPath!.split(RegExp(r'[\\/]')).last,
            thumbnailFile: _thumbnail,
            thumbnailBytes: _thumbnailBytes,
            durationSeconds: durationSeconds,
            title: _titleController.text.trim(),
            caption: description,
            hashtags: hashtags,
            musicId: widget.musicId,
            musicName: widget.musicName,
            musicArtist: widget.musicArtist,
            duetOfReelId: widget.duetOfReelId,
            replyToCommentId: widget.replyToCommentId,
            isPublic: true,
            privacySetting: 'public',
            onUploadProgress: (p) {
              if (mounted) setState(() => _uploadProgress = p);
            },
          );

      if (!mounted) return;
      // Show the just-published reel at the top of the feed and auto-play it,
      // instead of reloading (which may not have indexed the new reel yet).
      ref.read(reelFeedProvider.notifier).prependReel(createdReel);
      ref.read(reelFocusRequestProvider.notifier).state = createdReel.id;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Reel uploaded 🎉')));
      context.go('/reels');
    } catch (error) {
      debugPrint('Reel upload failed: $error');
      if (!mounted) return;
      setState(() => _uploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not upload reel. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final infoParts = <String>[
      if (widget.effect != null && widget.effect!.isNotEmpty) widget.effect!,
      if (widget.speed != null) '${widget.speed}x',
      if (widget.musicName != null) widget.musicName!,
    ];

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: _uploading ? null : () => context.pop(),
          icon: Icon(Icons.arrow_back_rounded, color: palette.textPrimary),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'New Reel',
            style: TextStyle(
              color: palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _videoPreview(palette),
          const SizedBox(height: 22),
          // Video summary.
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: palette.brandSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.movie_creation_outlined,
                    color: palette.brand,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _videoName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                      if (infoParts.isNotEmpty)
                        Text(
                          infoParts.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          // Thumbnail (optional).
          _sectionLabel('Thumbnail', optional: true),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: _uploading ? null : _pickThumbnail,
            child: Container(
              height: 170,
              width: 96,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: palette.brandSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: palette.border),
                image: _thumbnail == null && _thumbnailBytes == null
                    ? null
                    : DecorationImage(
                        image: _thumbnailBytes != null
                            ? MemoryImage(_thumbnailBytes!)
                            : FileImage(_thumbnail!),
                        fit: BoxFit.cover,
                      ),
              ),
              child: _thumbnail == null && _thumbnailBytes == null
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_photo_alternate_outlined,
                          color: palette.brand,
                          size: 30,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Add',
                          style: TextStyle(
                            color: palette.brand,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    )
                  : null,
            ),
          ),
          if (_thumbnail != null || _thumbnailBytes != null)
            TextButton.icon(
              onPressed: _uploading
                  ? null
                  : () => setState(() {
                        _thumbnail = null;
                        _thumbnailBytes = null;
                      }),
              icon: const Icon(Icons.close_rounded, size: 16),
              label: const Text('Remove thumbnail'),
              style: TextButton.styleFrom(
                foregroundColor: palette.textSecondary,
              ),
            ),
          const SizedBox(height: 18),

          // Title (required).
          _sectionLabel('Title'),
          const SizedBox(height: 8),
          _field(
            controller: _titleController,
            hint: 'Give your reel a title',
            maxLength: 100,
            enabled: !_uploading,
          ),
          const SizedBox(height: 14),

          // Description (optional).
          _sectionLabel('Description', optional: true),
          const SizedBox(height: 8),
          _field(
            controller: _descriptionController,
            hint: 'Describe your reel. Use #hashtags to get discovered.',
            maxLength: 500,
            maxLines: 5,
            enabled: !_uploading,
          ),

          if (_uploading) ...[
            const SizedBox(height: 20),
            Text(
              'Uploading… ${(_uploadProgress * 100).toStringAsFixed(0)}%',
              style: TextStyle(
                color: palette.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: _uploadProgress > 0 ? _uploadProgress : null,
                minHeight: 6,
                backgroundColor: palette.surface,
                color: palette.brand,
              ),
            ),
          ],
          const SizedBox(height: 28),

          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: _canUpload ? _upload : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: palette.brand,
                foregroundColor: Colors.white,
                disabledBackgroundColor: palette.brand.withValues(alpha: 0.35),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _uploading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Publish Reel',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _videoPreview(Palette palette) {
    final controller = _previewController;
    final ready = controller != null && controller.value.isInitialized;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel('Preview'),
        const SizedBox(height: 8),
        Center(
          child: SizedBox(
            width: 240,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: AspectRatio(
                aspectRatio: 9 / 16,
                child: Container(
                  color: Colors.black,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (ready)
                        FittedBox(
                          fit: BoxFit.cover,
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox(
                            width: controller.value.size.width,
                            height: controller.value.size.height,
                            child: VideoPlayer(controller),
                          ),
                        )
                      else
                        Center(
                          child: _previewLoading
                              ? Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircularProgressIndicator(
                                      color: palette.brand,
                                    ),
                                    if (widget.musicId?.isNotEmpty == true) ...[
                                      const SizedBox(height: 14),
                                      const Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 20,
                                        ),
                                        child: Text(
                                          'Adding your selected sound…',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                )
                              : Padding(
                                  padding: const EdgeInsets.all(18),
                                  child: Text(
                                    _previewError ??
                                        'Choose a video to preview.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                        ),
                      if (ready)
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _togglePreview,
                            child: Center(
                              child: AnimatedOpacity(
                                duration: const Duration(milliseconds: 160),
                                opacity: controller.value.isPlaying ? 0 : 1,
                                child: Container(
                                  width: 58,
                                  height: 58,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.5),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 38,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (ready)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: VideoProgressIndicator(
                            controller,
                            allowScrubbing: !_uploading,
                            colors: VideoProgressColors(
                              playedColor: palette.brand,
                              bufferedColor: Colors.white54,
                              backgroundColor: Colors.white24,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (!ready && !_previewLoading && _previewError != null) ...[
          const SizedBox(height: 4),
          Center(
            child: TextButton.icon(
              onPressed: _loadVideoPreview,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(
                _audioMixError == null ? 'Retry preview' : 'Retry sound mix',
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _sectionLabel(String text, {bool optional = false}) {
    final palette = context.palette;
    return Row(
      children: [
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
        ),
        if (optional) ...[
          const SizedBox(width: 6),
          Text(
            '(optional)',
            style: TextStyle(color: palette.textSecondary, fontSize: 11.5),
          ),
        ],
      ],
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String hint,
    required int maxLength,
    int maxLines = 1,
    bool enabled = true,
  }) {
    final palette = context.palette;
    return TextField(
      controller: controller,
      maxLength: maxLength,
      maxLines: maxLines,
      enabled: enabled,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: palette.textSecondary, fontSize: 13),
        filled: true,
        fillColor: palette.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.brand),
        ),
      ),
    );
  }
}
