import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

/// Video Editor Screen precisely matching crosscheck a (83).png
class VideoEditorScreen extends ConsumerStatefulWidget {
  final String? videoUrl;

  const VideoEditorScreen({super.key, this.videoUrl});

  @override
  ConsumerState<VideoEditorScreen> createState() => _VideoEditorScreenState();
}

class _VideoEditorScreenState extends ConsumerState<VideoEditorScreen> {
  bool _isPlaying = false;
  double _audioVolume = 0.5;
  int _selectedToolIndex = 0;

  VideoPlayerController? _controller;
  bool _isReady = false;

  String? get _videoPath {
    final url = widget.videoUrl;
    if (url == null || url.isEmpty) return null;
    return url.startsWith('http') ? null : url;
  }

  @override
  void initState() {
    super.initState();
    final path = _videoPath;
    if (path != null) {
      final controller = VideoPlayerController.file(File(path));
      _controller = controller;
      controller.addListener(_onPlayerUpdate);
      controller.initialize().then((_) {
        if (mounted) setState(() => _isReady = true);
      }).catchError((_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not open this video.')),
          );
        }
      });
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
    setState(() => _isPlaying = _controller?.value.isPlaying ?? false);
  }

  void _togglePlay() {
    final controller = _controller;
    if (controller == null || !_isReady) return;
    controller.value.isPlaying ? controller.pause() : controller.play();
  }

  String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.inMinutes.remainder(60))}:${two(d.inSeconds.remainder(60))}';
  }

  void _next() {
    final path = _videoPath;
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a video first.')),
      );
      return;
    }
    context.push('/create-post', extra: {'video': File(path)});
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
                    onPressed: () {
                      if (Navigator.of(context).canPop()) {
                        context.pop();
                      }
                    },
                  ),
                  const SizedBox(width: 4),
                  // Logo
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
                  // 1x dropdown
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF231E3D),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('1x',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600)),
                        SizedBox(width: 2),
                        Icon(Icons.keyboard_arrow_down,
                            color: Colors.white70, size: 16),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // T text icon
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF231E3D),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child:
                        const Icon(Icons.title, color: Colors.white, size: 18),
                  ),
                  const SizedBox(width: 8),
                  // Gallery icon
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF231E3D),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.image_outlined,
                        color: Colors.white, size: 18),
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
                    alignment: Alignment.center,
                    children: [
                      // Video Poster
                      Positioned.fill(
                        child: _isReady
                            ? FittedBox(
                                fit: BoxFit.cover,
                                clipBehavior: Clip.hardEdge,
                                child: SizedBox(
                                  width: _controller!.value.size.width,
                                  height: _controller!.value.size.height,
                                  child: VideoPlayer(_controller!),
                                ),
                              )
                            : const ColoredBox(color: Colors.black),
                      ),

                      // Dark vignette
                      Positioned.fill(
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

                      // Center Play Button
                      GestureDetector(
                        onTap: _togglePlay,
                        child: Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.5),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _isPlaying ? Icons.pause : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 38,
                          ),
                        ),
                      ),

                      // Timestamp Badge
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
                            '${_fmt(_controller?.value.position ?? Duration.zero)} / ${_fmt(_controller?.value.duration ?? Duration.zero)}',
                            style: TextStyle(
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

            // Video Toolbar (Sound, Rotate, 1.0x, Landscape, Adjust)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.volume_up_outlined,
                      color: Colors.white, size: 22),
                  const SizedBox(width: 16),
                  const Icon(Icons.replay, color: Colors.white, size: 22),
                  const SizedBox(width: 16),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: purpleAccent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('1.0x',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold)),
                        Icon(Icons.keyboard_arrow_down,
                            color: Colors.white, size: 16),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF231E3D),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'Landscape',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w500),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Icon(Icons.tune, color: Colors.white, size: 20),
                ],
              ),
            ),

            // Timeline & Filmstrip Card
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cardDark,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  // Timeline header
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('00:00',
                          style:
                              TextStyle(color: Colors.white70, fontSize: 12)),
                      Text('00:24',
                          style:
                              TextStyle(color: Colors.white70, fontSize: 12)),
                      Row(
                        children: [
                          Text('1080P',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold)),
                          Icon(Icons.keyboard_arrow_down,
                              color: Colors.white70, size: 16),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Filmstrip scrubber
                  SizedBox(
                    height: 50,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Row(
                          children: List.generate(6, (_) {
                            return Expanded(
                              child: Container(
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 1),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1E1A33),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            );
                          }),
                        ),

                        // Selection outline with purple handles
                        Container(
                          decoration: BoxDecoration(
                            border: Border.all(
                                color: const Color(0xFFA855F7), width: 2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),

                        // Left handle
                        Positioned(
                          left: 0,
                          child: Container(
                            width: 10,
                            height: 50,
                            decoration: const BoxDecoration(
                              color: Color(0xFFA855F7),
                              borderRadius: BorderRadius.only(
                                topLeft: Radius.circular(4),
                                bottomLeft: Radius.circular(4),
                              ),
                            ),
                            child: const Center(
                              child: SizedBox(
                                width: 2,
                                height: 16,
                                child: ColoredBox(color: Colors.white),
                              ),
                            ),
                          ),
                        ),

                        // Right handle
                        Positioned(
                          right: 0,
                          child: Container(
                            width: 10,
                            height: 50,
                            decoration: const BoxDecoration(
                              color: Color(0xFFA855F7),
                              borderRadius: BorderRadius.only(
                                topRight: Radius.circular(4),
                                bottomRight: Radius.circular(4),
                              ),
                            ),
                            child: const Center(
                              child: SizedBox(
                                width: 2,
                                height: 16,
                                child: ColoredBox(color: Colors.white),
                              ),
                            ),
                          ),
                        ),

                        // Current timestamp needle at 00:06
                        Positioned(
                          left: 100,
                          child: Container(
                            width: 2,
                            height: 50,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),

                  // Time axis labels
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('00:00',
                          style:
                              TextStyle(color: Colors.white38, fontSize: 10)),
                      Text('00:05',
                          style:
                              TextStyle(color: Colors.white38, fontSize: 10)),
                      Text('00:06',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 10)),
                      Text('00:15',
                          style:
                              TextStyle(color: Colors.white38, fontSize: 10)),
                      Text('00:20',
                          style:
                              TextStyle(color: Colors.white38, fontSize: 10)),
                      Text('00:25',
                          style:
                              TextStyle(color: Colors.white38, fontSize: 10)),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Cover Frame & Audio action pills
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2A2345),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.image_outlined,
                                  color: Colors.white, size: 16),
                              SizedBox(width: 6),
                              Text('Cover Frame',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2A2345),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.music_note,
                                  color: Colors.white, size: 16),
                              SizedBox(width: 6),
                              Text('Audio',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Audio Volume Slider Card
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: cardDark,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Text(
                        'Audio',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600),
                      ),
                      SizedBox(width: 4),
                      Icon(Icons.chevron_right,
                          color: Colors.white70, size: 16),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.volume_down_outlined,
                          color: Colors.white70, size: 20),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 4,
                            thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 6),
                            overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 12),
                            activeTrackColor: const Color(0xFFA855F7),
                            inactiveTrackColor: const Color(0xFF2D274F),
                            thumbColor: Colors.white,
                          ),
                          child: Slider(
                            value: _audioVolume,
                            min: 0.0,
                            max: 1.0,
                            onChanged: (val) =>
                                setState(() => _audioVolume = val),
                          ),
                        ),
                      ),
                      const Icon(Icons.volume_off_outlined,
                          color: Colors.white70, size: 20),
                    ],
                  ),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('0%',
                          style:
                              TextStyle(color: Colors.white38, fontSize: 10)),
                      Text('50%',
                          style:
                              TextStyle(color: Colors.white70, fontSize: 10)),
                      Text('100%',
                          style:
                              TextStyle(color: Colors.white38, fontSize: 10)),
                    ],
                  ),
                ],
              ),
            ),

            // Tools Row (Trim, Text, Sticker, Music, Filters, Adjustments)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(_tools.length, (index) {
                  final tool = _tools[index];
                  final isSelected = _selectedToolIndex == index;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedToolIndex = index),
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
                      onPressed: () {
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
                      onPressed: _next,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: purpleAccent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        elevation: 0,
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.arrow_forward,
                              color: Colors.white, size: 18),
                          SizedBox(width: 6),
                          Text('Next',
                              style: TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.bold)),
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
}
