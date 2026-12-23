import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';

import '../models/edit_filter_model.dart';
import '../services/media_editor_service.dart';

/// Video Editor Screen with live playback controls, trim, speed, volume,
/// rotation, resolution, filters, adjustments, cover frame extraction, and
/// FFmpeg-backed export.
class VideoEditorScreen extends ConsumerStatefulWidget {
  final String? videoUrl;

  const VideoEditorScreen({super.key, this.videoUrl});

  @override
  ConsumerState<VideoEditorScreen> createState() => _VideoEditorScreenState();
}

class _VideoEditorScreenState extends ConsumerState<VideoEditorScreen> {
  static const List<double> _speedOptions = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
  static const List<String> _resolutionOptions = ['480P', '720P', '1080P', '4K'];
  static const List<String> _stickerOptions = ['🔥', '❤️', '😂', '✨', '🎵', '👏'];

  bool _isPlaying = false;
  bool _isMuted = false;
  bool _isExporting = false;
  bool _isExtractingCover = false;

  double _audioVolume = 1.0;
  double _speed = 1.0;
  int _rotationQuarterTurns = 0;
  bool _flipHorizontal = false;
  String _resolution = '1080P';
  int _selectedToolIndex = 0;

  Duration _trimStart = Duration.zero;
  Duration _trimEnd = Duration.zero;

  String _overlayText = '';
  Offset _textOffset = const Offset(0, -60);
  String? _selectedSticker;
  Offset _stickerOffset = const Offset(0, 40);
  String _selectedFilterId = 'original';
  double _brightness = 0;
  double _contrast = 0;
  double _saturation = 0;
  double _warmth = 0;

  String? _pickedVideoPath;
  File? _coverFrameFile;

  VideoPlayerController? _controller;
  bool _isReady = false;

  String? get _videoPath {
    if (_pickedVideoPath != null && _pickedVideoPath!.isNotEmpty) {
      return _pickedVideoPath;
    }
    final url = widget.videoUrl;
    if (url == null || url.isEmpty) return null;
    return url.startsWith('http') ? null : url;
  }

  String? get _videoSource {
    if (_pickedVideoPath != null && _pickedVideoPath!.isNotEmpty) {
      return _pickedVideoPath;
    }
    final url = widget.videoUrl;
    if (url == null || url.isEmpty) return null;
    return url;
  }

  bool get _hasEdits {
    final total = _controller?.value.duration ?? Duration.zero;
    final trimmed = _trimStart > Duration.zero ||
        (total > Duration.zero && _trimEnd < total);
    return trimmed ||
        (_speed - 1.0).abs() > 0.01 ||
        _isMuted ||
        (_audioVolume - 1.0).abs() > 0.01 ||
        _rotationQuarterTurns % 4 != 0 ||
        _flipHorizontal ||
        _resolution != '1080P' ||
        _brightness != 0 ||
        _contrast != 0 ||
        _saturation != 0 ||
        _warmth != 0;
  }

  void _resetAllEdits() {
    final total = _controller?.value.duration ?? Duration.zero;
    setState(() {
      _speed = 1.0;
      _audioVolume = 1.0;
      _isMuted = false;
      _rotationQuarterTurns = 0;
      _flipHorizontal = false;
      _resolution = '1080P';
      _brightness = 0;
      _contrast = 0;
      _saturation = 0;
      _warmth = 0;
      _selectedFilterId = 'original';
      _overlayText = '';
      _selectedSticker = null;
      _trimStart = Duration.zero;
      _trimEnd = total;
    });
    _controller?.setPlaybackSpeed(1.0);
    _controller?.setVolume(1.0);
  }

  @override
  void initState() {
    super.initState();
    final src = _videoSource;
    if (src != null) {
      _initVideoController(src);
    }
  }

  Future<void> _initVideoController(String source) async {
    final old = _controller;
    old?.removeListener(_onPlayerUpdate);
    await old?.dispose();

    if (!mounted) return;
    setState(() {
      _isReady = false;
      _isPlaying = false;
      _controller = null;
    });

    final isRemote =
        source.startsWith('http://') || source.startsWith('https://');
    final controller = isRemote
        ? VideoPlayerController.networkUrl(Uri.parse(source))
        : VideoPlayerController.file(File(source));
    _controller = controller;
    controller.addListener(_onPlayerUpdate);
    try {
      await controller.initialize();
      await controller.setVolume(_isMuted ? 0 : _audioVolume);
      await controller.setPlaybackSpeed(_speed);
      if (mounted) {
        setState(() {
          _isReady = true;
          _trimStart = Duration.zero;
          _trimEnd = controller.value.duration;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open this video.')),
        );
      }
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onPlayerUpdate);
    _controller?.dispose();
    super.dispose();
  }

  void _onPlayerUpdate() {
    if (!mounted) return;
    final controller = _controller;
    if (controller == null) return;

    final pos = controller.value.position;
    if (_isReady && _trimEnd > _trimStart && pos >= _trimEnd && controller.value.isPlaying) {
      controller.pause();
      controller.seekTo(_trimStart);
    }
    setState(() => _isPlaying = controller.value.isPlaying);
  }

  void _togglePlay() {
    final controller = _controller;
    if (controller == null || !_isReady) return;
    if (controller.value.isPlaying) {
      controller.pause();
    } else {
      if (controller.value.position < _trimStart ||
          controller.value.position >= _trimEnd) {
        controller.seekTo(_trimStart);
      }
      controller.play();
    }
  }

  Future<void> _pickVideoFromGallery() async {
    try {
      final picked = await ImagePicker().pickVideo(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      if (rejectOversizedMedia(
        context,
        picked,
        maxBytes: MediaSizeLimits.postMaxVideoBytes,
        mediaLabel: 'video',
      )) {
        return;
      }
      _pickedVideoPath = picked.path;
      _coverFrameFile = null;
      await _initVideoController(picked.path);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not pick video: $e')),
        );
      }
    }
  }

  Future<void> _extractCoverFrame() async {
    final path = _videoPath;
    if (path == null || _isExtractingCover) return;
    setState(() => _isExtractingCover = true);
    try {
      final pos = _controller?.value.position ?? _trimStart;
      final cover = await MediaEditorService.extractCoverFrame(
        videoPath: path,
        position: pos,
      );
      if (mounted) {
        setState(() => _coverFrameFile = cover);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Cover frame captured at ${_fmt(pos)}.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Cover extraction unavailable: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isExtractingCover = false);
    }
  }

  Future<void> _setSpeed(double speed) async {
    setState(() => _speed = speed);
    await _controller?.setPlaybackSpeed(speed);
  }

  Future<void> _toggleMute() async {
    setState(() => _isMuted = !_isMuted);
    await _controller?.setVolume(_isMuted ? 0.0 : _audioVolume);
  }

  Future<void> _editOverlayText() async {
    final textController = TextEditingController(text: _overlayText);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E1A33),
        title: const Text('Add Text Overlay',
            style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: textController,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'Enter text...',
            hintStyle: TextStyle(color: Colors.white54),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(''),
            child: const Text('Clear'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(textController.text.trim()),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    textController.dispose();
    if (result != null && mounted) {
      setState(() => _overlayText = result);
    }
  }

  String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.inMinutes.remainder(60))}:${two(d.inSeconds.remainder(60))}';
  }

  Future<void> _next() async {
    if (_isExporting) return;
    final path = _videoPath;
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a video first.')),
      );
      return;
    }

    File outputFile = File(path);
    if (_hasEdits) {
      setState(() => _isExporting = true);
      try {
        await _controller?.pause();
        outputFile = await MediaEditorService.exportEditedVideo(
          videoPath: path,
          trimStart: _trimStart,
          trimEnd: _trimEnd,
          speed: _speed,
          volume: _audioVolume,
          isMuted: _isMuted,
          rotationQuarterTurns: _rotationQuarterTurns,
          flipHorizontal: _flipHorizontal,
          resolution: _resolution,
          brightness: _brightness,
          contrast: _contrast,
          saturation: _saturation,
          warmth: _warmth,
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Video export failed: $e')),
          );
        }
        if (mounted) setState(() => _isExporting = false);
        return;
      }
      if (mounted) setState(() => _isExporting = false);
    }

    if (!mounted) return;
    context.push('/create-post', extra: {
      'video': outputFile,
      if (_coverFrameFile != null) 'coverImage': _coverFrameFile,
      if (_overlayText.isNotEmpty) 'overlayText': _overlayText,
    });
  }

  List<double> _buildColorMatrix() {
    final b = _brightness / 100.0;
    final c = (_contrast / 100.0) + 1.0;
    final s = (_saturation / 100.0) + 1.0;
    final w = (_warmth / 100.0) * 0.15;
    final offset = b * 128.0;
    return [
      c * s * (1 + w), 0, 0, 0, offset,
      0, c * s, 0, 0, offset,
      0, 0, c * s * (1 - w), 0, offset,
      0, 0, 0, 1, 0,
    ];
  }

  final List<Map<String, dynamic>> _tools = [
    {'icon': Icons.content_cut, 'label': 'Trim'},
    {'icon': Icons.text_fields, 'label': 'Text'},
    {'icon': Icons.sentiment_satisfied_alt, 'label': 'Sticker'},
    {'icon': Icons.music_note, 'label': 'Music'},
    {'icon': Icons.blur_circular, 'label': 'Filters'},
    {'icon': Icons.tune, 'label': 'Adjustments'},
  ];

  @override
  Widget build(BuildContext context) {
    const bgDark = Color(0xFF0F0E17);
    const cardDark = Color(0xFF1E1A33);
    const purpleAccent = Color(0xFF6D28D9);
    final totalDuration = _controller?.value.duration ?? Duration.zero;
    final totalMs = totalDuration.inMilliseconds.toDouble();

    return Scaffold(
      backgroundColor: bgDark,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new,
                        color: Colors.white, size: 20),
                    onPressed: _isExporting
                        ? null
                        : () {
                            if (Navigator.of(context).canPop()) {
                              context.pop();
                            }
                          },
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Center(
                      child: Text(
                        'P',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Postgram',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  PopupMenuButton<double>(
                    onSelected: _setSpeed,
                    color: cardDark,
                    itemBuilder: (_) => _speedOptions
                        .map((s) => PopupMenuItem<double>(
                              value: s,
                              child: Text('${s}x',
                                  style: const TextStyle(color: Colors.white)),
                            ))
                        .toList(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF231E3D),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${_speed}x',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600)),
                          const SizedBox(width: 2),
                          const Icon(Icons.keyboard_arrow_down,
                              color: Colors.white70, size: 16),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _editOverlayText,
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: const Color(0xFF231E3D),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.title,
                          color: Colors.white, size: 18),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _pickVideoFromGallery,
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: const Color(0xFF231E3D),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.image_outlined,
                          color: Colors.white, size: 18),
                    ),
                  ),
                ],
              ),
            ),

            // Video Player Area
            Expanded(
              flex: 4,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    fit: StackFit.expand,
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: _isReady
                            ? Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.diagonal3Values(
                                  _flipHorizontal ? -1.0 : 1.0,
                                  1.0,
                                  1.0,
                                ),
                                child: RotatedBox(
                                  quarterTurns: _rotationQuarterTurns % 4,
                                  child: ColorFiltered(
                                    colorFilter:
                                        ColorFilter.matrix(_buildColorMatrix()),
                                    child: FittedBox(
                                      fit: BoxFit.cover,
                                      clipBehavior: Clip.hardEdge,
                                      child: SizedBox(
                                        width: _controller!.value.size.width,
                                        height: _controller!.value.size.height,
                                        child: VideoPlayer(_controller!),
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            : ColoredBox(
                                color: Colors.black,
                                child: Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.videocam_outlined,
                                              color: Colors.white38, size: 48),
                                          const SizedBox(height: 10),
                                          FilledButton.icon(
                                            onPressed: _pickVideoFromGallery,
                                            icon: const Icon(
                                                Icons.video_library_outlined),
                                            label: const Text('Select Video'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                      ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.4),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (_overlayText.isNotEmpty)
                        Center(
                          child: Transform.translate(
                            offset: _textOffset,
                            child: GestureDetector(
                              onPanUpdate: (d) =>
                                  setState(() => _textOffset += d.delta),
                              onTap: _editOverlayText,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  _overlayText,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (_selectedSticker != null)
                        Center(
                          child: Transform.translate(
                            offset: _stickerOffset,
                            child: GestureDetector(
                              onPanUpdate: (d) =>
                                  setState(() => _stickerOffset += d.delta),
                              onDoubleTap: () =>
                                  setState(() => _selectedSticker = null),
                              child: Text(
                                _selectedSticker!,
                                style: const TextStyle(fontSize: 38),
                              ),
                            ),
                          ),
                        ),
                      if (_isReady)
                        Center(
                          child: GestureDetector(
                            onTap: _togglePlay,
                            child: Container(
                              width: 58,
                              height: 58,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.5),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _isPlaying
                                    ? Icons.pause
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 38,
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        right: 12,
                        bottom: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${_fmt(_controller?.value.position ?? Duration.zero)} / ${_fmt(totalDuration)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Video Toolbar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: _toggleMute,
                    child: Icon(
                      _isMuted
                          ? Icons.volume_off_outlined
                          : Icons.volume_up_outlined,
                      color: _isMuted ? Colors.redAccent : Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 16),
                  GestureDetector(
                    onTap: () async {
                      await _controller?.seekTo(_trimStart);
                      await _controller?.play();
                    },
                    child:
                        const Icon(Icons.replay, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 16),
                  PopupMenuButton<double>(
                    onSelected: _setSpeed,
                    color: cardDark,
                    itemBuilder: (_) => _speedOptions
                        .map((s) => PopupMenuItem<double>(
                              value: s,
                              child: Text('${s}x',
                                  style: const TextStyle(color: Colors.white)),
                            ))
                        .toList(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: purpleAccent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${_speed}x',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold)),
                          const Icon(Icons.keyboard_arrow_down,
                              color: Colors.white, size: 16),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () =>
                        setState(() => _flipHorizontal = !_flipHorizontal),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(
                        color: _flipHorizontal
                            ? purpleAccent
                            : const Color(0xFF231E3D),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.flip_rounded,
                          color: Colors.white, size: 17),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => setState(() =>
                        _rotationQuarterTurns = (_rotationQuarterTurns + 1) % 4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF231E3D),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _rotationQuarterTurns % 2 == 1
                            ? '${(_rotationQuarterTurns * 90)}°'
                            : 'Rotate',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w500),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_hasEdits)
                    GestureDetector(
                      onTap: _resetAllEdits,
                      child: const Icon(Icons.restart_alt_rounded,
                          color: Colors.white70, size: 20),
                    ),
                  if (_hasEdits) const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => setState(() => _selectedToolIndex = 5),
                    child:
                        const Icon(Icons.tune, color: Colors.white, size: 20),
                  ),
                ],
              ),
            ),

            // Timeline & Trim Card
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cardDark,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_fmt(_trimStart),
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12)),
                      Text(_fmt(_trimEnd),
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12)),
                      PopupMenuButton<String>(
                        onSelected: (res) => setState(() => _resolution = res),
                        color: cardDark,
                        itemBuilder: (_) => _resolutionOptions
                            .map((r) => PopupMenuItem<String>(
                                  value: r,
                                  child: Text(r,
                                      style:
                                          const TextStyle(color: Colors.white)),
                                ))
                            .toList(),
                        child: Row(
                          children: [
                            Text(_resolution,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold)),
                            const Icon(Icons.keyboard_arrow_down,
                                color: Colors.white70, size: 16),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_isReady && totalMs > 0)
                    RangeSlider(
                      values: RangeValues(
                        _trimStart.inMilliseconds
                            .toDouble()
                            .clamp(0.0, totalMs),
                        _trimEnd.inMilliseconds
                            .toDouble()
                            .clamp(0.0, totalMs),
                      ),
                      min: 0.0,
                      max: totalMs,
                      activeColor: const Color(0xFFA855F7),
                      inactiveColor: const Color(0xFF2D274F),
                      onChanged: (values) {
                        if (values.end - values.start < 500) return;
                        setState(() {
                          _trimStart =
                              Duration(milliseconds: values.start.round());
                          _trimEnd = Duration(milliseconds: values.end.round());
                        });
                      },
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: LinearProgressIndicator(
                        value: 0,
                        backgroundColor: Color(0xFF2D274F),
                      ),
                    ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: _extractCoverFrame,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2A2345),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _isExtractingCover
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white),
                                      )
                                    : const Icon(Icons.image_outlined,
                                        color: Colors.white, size: 16),
                                const SizedBox(width: 6),
                                Text(
                                  _coverFrameFile != null
                                      ? 'Cover Saved'
                                      : 'Cover Frame',
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          onTap: _toggleMute,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2A2345),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _isMuted
                                      ? Icons.music_off
                                      : Icons.music_note,
                                  color: Colors.white,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _isMuted ? 'Audio Muted' : 'Audio On',
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Active Tool Panel
            _buildActiveToolPanel(cardDark),

            // Tools Row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(_tools.length, (index) {
                  final tool = _tools[index];
                  final isSelected = _selectedToolIndex == index;
                  return GestureDetector(
                    onTap: () {
                      setState(() => _selectedToolIndex = index);
                      if (index == 1) _editOverlayText();
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          tool['icon'] as IconData,
                          color: isSelected
                              ? const Color(0xFFA855F7)
                              : Colors.white70,
                          size: 22,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tool['label'] as String,
                          style: TextStyle(
                            color: isSelected
                                ? const Color(0xFFA855F7)
                                : Colors.white70,
                            fontSize: 10,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),

            // Bottom Buttons (Cancel & Next)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isExporting
                          ? null
                          : () {
                              if (Navigator.of(context).canPop()) {
                                context.pop();
                              }
                            },
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF2E274D)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.close, color: Colors.white, size: 18),
                          SizedBox(width: 6),
                          Text('Cancel',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isExporting ? null : _next,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: purpleAccent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        elevation: 0,
                      ),
                      child: _isExporting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.arrow_forward,
                                    color: Colors.white, size: 18),
                                SizedBox(width: 6),
                                Text('Next',
                                    style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold)),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveToolPanel(Color cardDark) {
    // 0: Trim (already in timeline), 3: Music/Volume
    if (_selectedToolIndex == 2) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: cardDark,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            ..._stickerOptions.map((emoji) => GestureDetector(
                  onTap: () => setState(() => _selectedSticker =
                      _selectedSticker == emoji ? null : emoji),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: _selectedSticker == emoji
                          ? const Color(0xFF6D28D9)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(emoji, style: const TextStyle(fontSize: 20)),
                  ),
                )),
          ],
        ),
      );
    }

    if (_selectedToolIndex == 4) {
      return Container(
        height: 52,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: cardDark,
          borderRadius: BorderRadius.circular(14),
        ),
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: EditFilter.filters.map((filter) {
            final selected = _selectedFilterId == filter.id;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(filter.name),
                selected: selected,
                selectedColor: const Color(0xFF6D28D9),
                backgroundColor: const Color(0xFF2A2345),
                labelStyle: TextStyle(
                    color: selected ? Colors.white : Colors.white70,
                    fontSize: 12),
                onSelected: (_) {
                  setState(() {
                    _selectedFilterId = filter.id;
                    _brightness = filter.adjustments['brightness'] ?? 0;
                    _contrast = filter.adjustments['contrast'] ?? 0;
                    _saturation = filter.adjustments['saturation'] ?? 0;
                    _warmth = filter.adjustments['warmth'] ?? 0;
                  });
                },
              ),
            );
          }).toList(),
        ),
      );
    }

    if (_selectedToolIndex == 5) {
      return Container(
        constraints: const BoxConstraints(maxHeight: 132),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: cardDark,
          borderRadius: BorderRadius.circular(14),
        ),
        child: SingleChildScrollView(
          child: Column(
            children: [
              _miniSlider('Brightness', _brightness,
                  (v) => setState(() => _brightness = v)),
              _miniSlider(
                  'Contrast', _contrast, (v) => setState(() => _contrast = v)),
              _miniSlider('Saturation', _saturation,
                  (v) => setState(() => _saturation = v)),
              _miniSlider('Warmth', _warmth, (v) => setState(() => _warmth = v)),
            ],
          ),
        ),
      );
    }

    // Default: Audio Volume Slider Card
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: cardDark,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Audio Volume',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              Text(
                _isMuted ? 'Muted' : '${(_audioVolume * 100).round()}%',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
          Row(
            children: [
              const Icon(Icons.volume_down_outlined,
                  color: Colors.white70, size: 20),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 4,
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 6),
                    overlayShape:
                        const RoundSliderOverlayShape(overlayRadius: 12),
                    activeTrackColor: const Color(0xFFA855F7),
                    inactiveTrackColor: const Color(0xFF2D274F),
                    thumbColor: Colors.white,
                  ),
                  child: Slider(
                    value: _isMuted ? 0.0 : _audioVolume,
                    min: 0.0,
                    max: 1.0,
                    onChanged: (val) async {
                      setState(() {
                        _audioVolume = val;
                        _isMuted = val == 0;
                      });
                      await _controller?.setVolume(val);
                    },
                  ),
                ),
              ),
              const Icon(Icons.volume_up_outlined,
                  color: Colors.white70, size: 20),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniSlider(String label, double value, ValueChanged<double> onChanged) {
    return Row(
      children: [
        SizedBox(
          width: 72,
          child: Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(-100.0, 100.0),
            min: -100,
            max: 100,
            activeColor: const Color(0xFFA855F7),
            inactiveColor: const Color(0xFF2D274F),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
