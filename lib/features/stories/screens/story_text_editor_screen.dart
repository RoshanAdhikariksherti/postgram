import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/audio_library/models/audio_track_model.dart';
import 'package:postgram/shared/models/story_model.dart';

/// Story text editor matching UIUX `x (26).png` and editor tools `x (71).png`.
///
/// Renders text, drawings, stickers, music tag, and GIF overlays onto a story
/// canvas, captures it as an image, and routes to `/stories/create` for
/// publishing.

class StoryTextEditorScreen extends StatefulWidget {
  const StoryTextEditorScreen({super.key, this.initialText});

  final String? initialText;

  @override
  State<StoryTextEditorScreen> createState() => _StoryTextEditorScreenState();
}

class _StoryTextEditorScreenState extends State<StoryTextEditorScreen> {
  final GlobalKey _canvasKey = GlobalKey();
  late TextEditingController _controller;
  final FocusNode _textFocusNode = FocusNode();

  int _fontIndex = 0;
  int _textColorIndex = 0;
  int _bgIndex = 3;
  bool _drawMode = false;
  bool _captionStyle = false;
  bool _textGlow = false;
  bool _restoringText = false;
  bool _isExporting = false;

  String _lastText = '';
  final List<String> _undoStack = [];
  final List<String> _redoStack = [];
  List<_StoryStroke> _strokes = [];

  Map<String, String>? _selectedSticker;
  AudioTrackModel? _selectedMusic;
  String? _selectedGifUrl;

  final _fonts = ['Modern', 'Classic', 'Elegant', 'Bold', 'Typewriter'];

  List<Color> get _textColors => [
        context.palette.surface,
        const Color(0xFFF472B6),
        const Color(0xFFA78BFA),
        const Color(0xFF60A5FA),
        const Color(0xFF34D399),
        const Color(0xFFFBBF24),
        const Color(0xFFF87171),
      ];

  final _bgColors = [
    const Color(0xFF1E1B4B),
    const Color(0xFF312E81),
    const Color(0xFF5B21B6),
    const Color(0xFF6425ED),
    const Color(0xFF7C3AED),
    const Color(0xFF8B5CF6),
    const Color(0xFFEC4899),
    const Color(0xFFF97316),
  ];

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText ?? '');
    _lastText = _controller.text;
    _controller.addListener(_recordTextChange);
  }

  @override
  void dispose() {
    _controller.removeListener(_recordTextChange);
    _controller.dispose();
    _textFocusNode.dispose();
    super.dispose();
  }

  void _recordTextChange() {
    final value = _controller.text;
    if (_restoringText || value == _lastText) return;
    _undoStack.add(_lastText);
    _redoStack.clear();
    _lastText = value;
    if (mounted) setState(() {});
  }

  void _restoreText(String value) {
    _restoringText = true;
    _controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    _lastText = value;
    _restoringText = false;
    setState(() {});
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    _redoStack.add(_controller.text);
    _restoreText(_undoStack.removeLast());
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    _undoStack.add(_controller.text);
    _restoreText(_redoStack.removeLast());
  }

  void _setDrawMode(bool enabled) {
    FocusScope.of(context).unfocus();
    setState(() => _drawMode = enabled);
  }

  Future<void> _pickSticker() async {
    final result = await context.push<Map<String, String>>('/story/stickers');
    if (result != null && mounted) {
      setState(() => _selectedSticker = result);
    }
  }

  Future<void> _pickMusic() async {
    final result = await context.push<AudioTrackModel>('/audio-library');
    if (result != null && mounted) {
      setState(() => _selectedMusic = result);
    }
  }

  Future<void> _pickGif() async {
    final result = await context.push<String>('/gif-picker');
    if (result != null && result.isNotEmpty && mounted) {
      setState(() => _selectedGifUrl = result);
    }
  }

  Future<void> _finishAndContinue() async {
    if (_isExporting) return;

    final hasContent = _controller.text.trim().isNotEmpty ||
        _strokes.isNotEmpty ||
        _selectedSticker != null ||
        _selectedMusic != null ||
        _selectedGifUrl != null;

    if (!hasContent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Add text, drawing, sticker, or music first.')),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isExporting = true);

    try {
      // Wait for cursor/keyboard unfocus to settle before capturing canvas.
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final boundary = _canvasKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError('Story canvas is not ready.');
      }
      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('Could not render story image.');
      }
      final bytes = byteData.buffer.asUint8List();

      late final XFile xFile;
      if (kIsWeb) {
        xFile = XFile.fromData(
          bytes,
          name: 'story_text_${DateTime.now().millisecondsSinceEpoch}.png',
          mimeType: 'image/png',
        );
      } else {
        final dir = await getTemporaryDirectory();
        final file = File(
          '${dir.path}${Platform.pathSeparator}'
          'story_text_${DateTime.now().microsecondsSinceEpoch}.png',
        );
        await file.writeAsBytes(bytes, flush: true);
        xFile = XFile(file.path, mimeType: 'image/png');
      }

      if (!mounted) return;
      context.pushReplacement('/stories/create', extra: {
        'mediaFile': xFile,
        'mediaType': StoryMediaType.image,
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create story image: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  void _openBackgroundPicker() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.palette.card,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Choose background',
                  style: TextStyle(
                      color: context.palette.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 18),
              Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  for (var i = 0; i < _bgColors.length; i++)
                    _swatch(_bgColors[i], _bgIndex == i,
                        () => setState(() => _bgIndex = i)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _startStroke(DragStartDetails details) {
    setState(() => _strokes = [
          ..._strokes,
          _StoryStroke(
            color: _textColors[_textColorIndex],
            points: [details.localPosition],
          ),
        ]);
  }

  void _extendStroke(DragUpdateDetails details) {
    if (_strokes.isEmpty) return;
    final last = _strokes.last;
    setState(() => _strokes = [
          ..._strokes.take(_strokes.length - 1),
          _StoryStroke(
            color: last.color,
            points: [...last.points, details.localPosition],
          ),
        ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColors[_bgIndex],
      body: SafeArea(
        child: Stack(
          children: [
            // Exportable Story Canvas (background, drawing, text, overlays)
            Positioned.fill(
              child: RepaintBoundary(
                key: _canvasKey,
                child: Container(
                  color: _bgColors[_bgIndex],
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: IgnorePointer(
                          ignoring: !_drawMode,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onPanStart: _startStroke,
                            onPanUpdate: _extendStroke,
                            child: CustomPaint(
                              painter: _StoryDrawingPainter(_strokes),
                              size: Size.infinite,
                            ),
                          ),
                        ),
                      ),
                      if (_selectedMusic != null)
                        Positioned(
                          top: 84,
                          left: 20,
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedMusic = null),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.music_note_rounded,
                                      color: Colors.white, size: 15),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${_selectedMusic!.title} · ${_selectedMusic!.artist}',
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
                      if (_selectedGifUrl != null)
                        Positioned(
                          bottom: 210,
                          left: 24,
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedGifUrl = null),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                _selectedGifUrl!,
                                width: 110,
                                height: 110,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const SizedBox.shrink(),
                              ),
                            ),
                          ),
                        ),
                      if (_selectedSticker != null)
                        Positioned(
                          bottom: 210,
                          right: 76,
                          child: GestureDetector(
                            onTap: () =>
                                setState(() => _selectedSticker = null),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(_selectedSticker!['emoji'] ?? '✨',
                                      style: const TextStyle(fontSize: 20)),
                                  const SizedBox(width: 6),
                                  Text(
                                    _selectedSticker!['label'] ?? '',
                                    style: const TextStyle(
                                      color: Colors.black87,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      // Canvas text field.
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 40),
                          child: TextField(
                            controller: _controller,
                            focusNode: _textFocusNode,
                            autofocus: !_drawMode,
                            enabled: !_drawMode,
                            maxLines: null,
                            textAlign:
                                _captionStyle ? TextAlign.left : TextAlign.center,
                            style: TextStyle(
                              color: _textColors[_textColorIndex],
                              fontSize: _captionStyle ? 19 : 34,
                              fontWeight: _fontIndex == 3
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              fontFamily: _fontIndex == 4 ? 'monospace' : null,
                              fontStyle: _fontIndex == 2
                                  ? FontStyle.italic
                                  : FontStyle.normal,
                              height: 1.3,
                              shadows: [
                                Shadow(
                                    color: _textGlow
                                        ? _textColors[_textColorIndex]
                                            .withValues(alpha: 0.8)
                                        : Colors.black38,
                                    blurRadius: _textGlow ? 18 : 8,
                                    offset: const Offset(0, 2)),
                              ],
                            ),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              hintText: 'Start typing...',
                              hintStyle: TextStyle(color: Colors.white54),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Top bar: close, undo, redo, Done.
            Positioned(
              top: 8,
              left: 12,
              right: 12,
              child: Row(
                children: [
                  IconButton(
                    onPressed: _isExporting ? null : () => context.pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: _undoStack.isEmpty ? null : _undo,
                    tooltip: 'Undo text edit',
                    icon: Icon(Icons.undo_rounded,
                        color: _undoStack.isEmpty
                            ? Colors.white38
                            : Colors.white),
                  ),
                  IconButton(
                    onPressed: _redoStack.isEmpty ? null : _redo,
                    tooltip: 'Redo text edit',
                    icon: Icon(Icons.redo_rounded,
                        color: _redoStack.isEmpty
                            ? Colors.white38
                            : Colors.white),
                  ),
                  const SizedBox(width: 4),
                  TextButton(
                    onPressed: _isExporting ? null : _finishAndContinue,
                    style: TextButton.styleFrom(
                      backgroundColor: context.palette.brand,
                      foregroundColor: context.palette.onBrand,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: _isExporting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Done',
                            style: TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 13)),
                  ),
                ],
              ),
            ),

            // Right tool rail.
            Positioned(
              top: 70,
              right: 10,
              child: Column(
                children: [
                  _tool(Icons.text_fields_rounded, 'Text', () {
                    _setDrawMode(false);
                    _textFocusNode.requestFocus();
                  }),
                  _tool(Icons.emoji_emotions_outlined, 'Sticker', _pickSticker,
                      selected: _selectedSticker != null),
                  _tool(Icons.music_note_rounded, 'Music', _pickMusic,
                      selected: _selectedMusic != null),
                  _tool(Icons.gif_box_outlined, 'GIF', _pickGif,
                      selected: _selectedGifUrl != null),
                  _tool(
                    Icons.brush_outlined,
                    'Draw',
                    () => _setDrawMode(!_drawMode),
                    selected: _drawMode,
                  ),
                  _tool(Icons.auto_awesome_rounded, 'Effects',
                      () => setState(() => _textGlow = !_textGlow),
                      selected: _textGlow),
                  _tool(Icons.filter_vintage_rounded, 'Filter',
                      _openBackgroundPicker),
                  _tool(Icons.cleaning_services_outlined, 'Clear', () {
                    setState(() {
                      _strokes = [];
                      _selectedSticker = null;
                      _selectedMusic = null;
                      _selectedGifUrl = null;
                    });
                  }),
                  _tool(Icons.closed_caption_off_rounded, 'Caption',
                      () => setState(() => _captionStyle = !_captionStyle),
                      selected: _captionStyle),
                ],
              ),
            ),

            // Bottom: font style chips, text colour, background colour.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.35),
                    ],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Font Style',
                        style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 34,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _fonts.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, i) {
                          final selected = _fontIndex == i;
                          return GestureDetector(
                            onTap: () => setState(() => _fontIndex = i),
                            child: Container(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: selected
                                    ? context.palette.textPrimary
                                    : Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                _fonts[i],
                                style: TextStyle(
                                  color: selected
                                      ? context.palette.onBrand
                                      : Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('Text Colour',
                        style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (int i = 0; i < _textColors.length; i++) ...[
                          _swatch(
                            _textColors[i],
                            _textColorIndex == i,
                            () => setState(() => _textColorIndex = i),
                            border: true,
                          ),
                          if (i != _textColors.length - 1)
                            const SizedBox(width: 10),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text('Background',
                        style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        for (int i = 0; i < _bgColors.length; i++)
                          _swatch(
                            _bgColors[i],
                            _bgIndex == i,
                            () => setState(() => _bgIndex = i),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tool(IconData icon, String label, VoidCallback onTap,
          {bool selected = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: GestureDetector(
          onTap: onTap,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: selected
                      ? context.palette.brand
                      : Colors.white.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              const SizedBox(height: 3),
              Text(label,
                  style: const TextStyle(color: Colors.white70, fontSize: 8.5)),
            ],
          ),
        ),
      );

  Widget _swatch(Color color, bool selected, VoidCallback onTap,
      {bool border = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? Colors.white : Colors.white24,
            width: selected ? 2.5 : 1,
          ),
        ),
        child: selected
            ? Icon(Icons.check_rounded,
                size: 18,
                color: border ? context.palette.textPrimary : Colors.white)
            : null,
      ),
    );
  }
}

class _StoryStroke {
  const _StoryStroke({required this.color, required this.points});

  final Color color;
  final List<Offset> points;
}

class _StoryDrawingPainter extends CustomPainter {
  const _StoryDrawingPainter(this.strokes);

  final List<_StoryStroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      if (stroke.points.isEmpty) continue;
      final paint = Paint()
        ..color = stroke.color
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final path = Path()
        ..moveTo(stroke.points.first.dx, stroke.points.first.dy);
      for (final point in stroke.points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _StoryDrawingPainter oldDelegate) =>
      !identical(strokes, oldDelegate.strokes);
}
