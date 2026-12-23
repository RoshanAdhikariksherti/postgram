import 'dart:io' show File;
import 'dart:typed_data' show Uint8List;
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/shared/models/story_question_sticker.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Q&A sticker editor matching UIUX `a (36).png`.
/// Returns the finished sticker to the story composer when the user taps Add.
class QuestionStickerScreen extends StatefulWidget {
  const QuestionStickerScreen(
      {super.key, this.backgroundImage, this.mediaFile});

  final String? backgroundImage;
  final XFile? mediaFile;

  @override
  State<QuestionStickerScreen> createState() => _QuestionStickerScreenState();
}

class _QuestionStickerScreenState extends State<QuestionStickerScreen> {
  final _questionController = TextEditingController(text: 'Ask me anything!');
  final List<_StickerSnapshot> _undo = [];
  final List<_StickerSnapshot> _redo = [];
  String _lastPrompt = 'Ask me anything!';
  int _textColorIndex = 0;
  int _backgroundColorIndex = 1;
  int _shapeIndex = 0;
  int _alignmentIndex = 1;
  int _styleIndex = 1;
  bool _restoring = false;

  static const _textColors = <Color>[
    Colors.white,
    Color(0xFFDDD6FE),
    Color(0xFF8B5CF6),
    Color(0xFFF472B6),
    Color(0xFFFBBF24),
    Color(0xFF34D399),
  ];
  static const _backgroundColors = <Color>[
    Color(0xFF302C3B),
    Color(0xFF8B5CF6),
    Color(0xFFFBCFE8),
    Color(0xFFFB923C),
    Color(0xFF38BDF8),
    Color(0xFF4ADE80),
  ];
  static const _styleNames = ['Minimal', 'Gradient', 'Solid', 'Glass'];

  @override
  void dispose() {
    _questionController.dispose();
    super.dispose();
  }

  _StickerSnapshot _snapshot({String? prompt}) => _StickerSnapshot(
        prompt: prompt ?? _questionController.text,
        textColorIndex: _textColorIndex,
        backgroundColorIndex: _backgroundColorIndex,
        shapeIndex: _shapeIndex,
        alignmentIndex: _alignmentIndex,
        styleIndex: _styleIndex,
      );

  void _recordChange() {
    _undo.add(_snapshot());
    if (_undo.length > 40) _undo.removeAt(0);
    _redo.clear();
  }

  void _onPromptChanged(String value) {
    if (!_restoring && value != _lastPrompt) {
      _undo.add(_snapshot(prompt: _lastPrompt));
      if (_undo.length > 40) _undo.removeAt(0);
      _redo.clear();
    }
    _lastPrompt = value;
    setState(() {});
  }

  void _restore(_StickerSnapshot value) {
    _restoring = true;
    _questionController.value = TextEditingValue(
      text: value.prompt,
      selection: TextSelection.collapsed(offset: value.prompt.length),
    );
    _lastPrompt = value.prompt;
    _textColorIndex = value.textColorIndex;
    _backgroundColorIndex = value.backgroundColorIndex;
    _shapeIndex = value.shapeIndex;
    _alignmentIndex = value.alignmentIndex;
    _styleIndex = value.styleIndex;
    _restoring = false;
    setState(() {});
  }

  void _undoChange() {
    if (_undo.isEmpty) return;
    _redo.add(_snapshot());
    _restore(_undo.removeLast());
  }

  void _redoChange() {
    if (_redo.isEmpty) return;
    _undo.add(_snapshot());
    _restore(_redo.removeLast());
  }

  void _update(VoidCallback change) {
    _recordChange();
    setState(change);
  }

  void _finish() {
    final prompt = _questionController.text.trim();
    if (prompt.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a question before continuing.')),
      );
      return;
    }
    if (prompt.length > 120) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Keep the question under 120 characters.')),
      );
      return;
    }
    context.pop<StoryQuestionSticker>(
      StoryQuestionSticker(
        prompt: prompt,
        textColor: _textColors[_textColorIndex].toARGB32(),
        backgroundColor: _backgroundColors[_backgroundColorIndex].toARGB32(),
        shape: _shapeIndex,
        alignment: _alignmentIndex,
        style: _styleIndex,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.sizeOf(context);
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            _header(),
            Expanded(
              flex: 4,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _background(),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black26,
                          Colors.transparent,
                          Colors.black45
                        ],
                      ),
                    ),
                  ),
                  Center(child: _stickerPreview()),
                ],
              ),
            ),
            Expanded(
              flex: 6,
              child: Container(
                decoration: BoxDecoration(
                  color: context.palette.card,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(26)),
                ),
                child: Column(
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 10, bottom: 4),
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: context.palette.surface,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('QUESTION'),
                            const SizedBox(height: 8),
                            _questionField(),
                            const SizedBox(height: 15),
                            _label('STICKER'),
                            const SizedBox(height: 8),
                            _stickerTypeRow(),
                            const SizedBox(height: 15),
                            _label('TEXT COLOR'),
                            const SizedBox(height: 8),
                            _colorOptions(
                              _textColors,
                              _textColorIndex,
                              (i) => _update(() => _textColorIndex = i),
                            ),
                            const SizedBox(height: 15),
                            _label('BACKGROUND COLOR'),
                            const SizedBox(height: 8),
                            _colorOptions(
                              _backgroundColors,
                              _backgroundColorIndex,
                              (i) => _update(() => _backgroundColorIndex = i),
                            ),
                            const SizedBox(height: 15),
                            _label('STICKER SHAPE'),
                            const SizedBox(height: 8),
                            _shapeOptions(),
                            const SizedBox(height: 15),
                            _label('ALIGNMENT'),
                            const SizedBox(height: 8),
                            _alignmentOptions(),
                            const SizedBox(height: 15),
                            _label('STYLE PRESETS'),
                            const SizedBox(height: 8),
                            _styleOptions(media.width),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
                      child: SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton.icon(
                          onPressed: _finish,
                          icon: const Icon(Icons.send_rounded, size: 19),
                          label: const Text('Add Question Sticker'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: context.palette.brand,
                            foregroundColor: context.palette.onBrand,
                            elevation: 7,
                            shadowColor:
                                context.palette.brand.withValues(alpha: .6),
                            shape: const StadiumBorder(),
                            textStyle: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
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

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(8, 3, 12, 8),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Back',
              onPressed: () => context.pop(),
              icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
            ),
            const Spacer(),
            const Expanded(
              child: Text(
                'Postgram',
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800),
              ),
            ),
            const Spacer(),
            IconButton(
              tooltip: 'Undo',
              onPressed: _undo.isEmpty ? null : _undoChange,
              color: Colors.white,
              disabledColor: Colors.white38,
              icon: const Icon(Icons.undo_rounded),
            ),
            Text('Undo',
                style: TextStyle(
                    color: _undo.isEmpty ? Colors.white38 : Colors.white70,
                    fontSize: 12)),
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Redo',
              onPressed: _redo.isEmpty ? null : _redoChange,
              color: Colors.white,
              disabledColor: Colors.white38,
              icon: const Icon(Icons.redo_rounded),
            ),
            Text('Redo',
                style: TextStyle(
                    color: _redo.isEmpty ? Colors.white38 : Colors.white70,
                    fontSize: 12)),
          ],
        ),
      );

  Widget _background() {
    final file = widget.mediaFile;
    if (file != null) {
      if (kIsWeb) {
        return FutureBuilder<Uint8List>(
          future: file.readAsBytes(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return const _MediaPlaceholder();
            if (!snapshot.hasData) {
              return Center(
                  child: CircularProgressIndicator(
                      color: context.palette.brand));
            }
            return Image.memory(snapshot.data!, fit: BoxFit.cover);
          },
        );
      }
      return Image.file(
        File(file.path),
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const _MediaPlaceholder(),
      );
    }
    final url = widget.backgroundImage;
    if (url != null && url.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        errorWidget: (_, __, ___) => const _MediaPlaceholder(),
      );
    }
    return const _MediaPlaceholder();
  }

  Widget _stickerPreview() {
    final background = _backgroundColors[_backgroundColorIndex];
    final textColor = _textColors[_textColorIndex];
    final prompt = _questionController.text.trim().isEmpty
        ? 'Ask me anything!'
        : _questionController.text.trim();
    final radius = switch (_shapeIndex) {
      1 => 34.0,
      2 => 48.0,
      3 => 12.0,
      _ => 20.0,
    };

    Widget card = Container(
      constraints: const BoxConstraints(maxWidth: 390),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _styleIndex == 0
            ? Colors.black.withValues(alpha: .34)
            : _styleIndex == 2
                ? background
                : background.withValues(alpha: _styleIndex == 3 ? .46 : .82),
        gradient: _styleIndex == 1
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [background, background.withValues(alpha: .42)],
              )
            : null,
        borderRadius: BorderRadius.circular(radius),
        border:
            Border.all(color: Colors.white.withValues(alpha: .5), width: 1.3),
        boxShadow: const [
          BoxShadow(
              color: Colors.black38, blurRadius: 18, offset: Offset(0, 8)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  prompt,
                  textAlign: switch (_alignmentIndex) {
                    0 => TextAlign.left,
                    2 => TextAlign.right,
                    _ => TextAlign.center,
                  },
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: textColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 9),
              const Icon(Icons.send_rounded, color: Colors.white, size: 22),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .2),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: .28)),
            ),
            child: const Row(
              children: [
                Icon(Icons.person_rounded, color: Colors.white, size: 19),
                SizedBox(width: 8),
                Expanded(
                  child: Text('Type your question here...',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.white, fontSize: 13)),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (_styleIndex == 3) {
      card = ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: card,
        ),
      );
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: 342,
        child: card,
      ),
    );
  }

  Widget _questionField() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
        decoration: BoxDecoration(
            color: context.palette.elevated,
            borderRadius: BorderRadius.circular(14)),
        child: Row(
          children: [
            Icon(Icons.send_outlined,
                color: context.palette.textSecondary, size: 19),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _questionController,
                maxLength: 120,
                maxLines: 2,
                minLines: 1,
                onChanged: _onPromptChanged,
                style: TextStyle(
                    color: context.palette.textPrimary, fontSize: 15),
                decoration: InputDecoration(
                  hintText: 'Ask a question',
                  hintStyle: TextStyle(color: context.palette.textMuted),
                  counterText: '',
                  border: InputBorder.none,
                ),
              ),
            ),
            Icon(Icons.check_circle, color: context.palette.brand),
          ],
        ),
      );

  Widget _stickerTypeRow() => Material(
        color: context.palette.elevated,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _showStickerInfo,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Icon(Icons.sell_outlined,
                    color: context.palette.textSecondary, size: 19),
                const SizedBox(width: 10),
                Text('Q&A',
                    style: TextStyle(
                        color: context.palette.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600)),
                const Spacer(),
                Icon(Icons.chevron_right_rounded,
                    color: context.palette.textMuted),
              ],
            ),
          ),
        ),
      );

  Future<void> _showStickerInfo() => showModalBottomSheet<void>(
        context: context,
        backgroundColor: context.palette.card,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Question & Answer',
                    style: TextStyle(
                        color: context.palette.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(
                    'Viewers can send one private response to the story owner. Only you can read the replies.',
                    style: TextStyle(
                        color: context.palette.textSecondary, height: 1.4)),
              ],
            ),
          ),
        ),
      );

  Widget _colorOptions(
          List<Color> colors, int selected, ValueChanged<int> onSelect) =>
      Wrap(
        spacing: 12,
        runSpacing: 8,
        children: List.generate(colors.length, (index) {
          final chosen = selected == index;
          return GestureDetector(
            onTap: () => onSelect(index),
            child: Container(
              width: 34,
              height: 34,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: chosen
                    ? Border.fromBorderSide(
                        BorderSide(color: context.palette.brand, width: 2))
                    : null,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                    color: colors[index],
                    shape: BoxShape.circle,
                    border: Border.all(color: context.palette.borderStrong)),
              ),
            ),
          );
        }),
      );

  Widget _shapeOptions() {
    const icons = [
      Icons.crop_square_rounded,
      Icons.circle_outlined,
      Icons.stadium_outlined,
      Icons.crop_portrait_rounded
    ];
    return Row(
      children: List.generate(icons.length, (index) {
        final chosen = _shapeIndex == index;
        return Padding(
          padding: const EdgeInsets.only(right: 10),
          child: InkWell(
            onTap: () => _update(() => _shapeIndex = index),
            borderRadius: BorderRadius.circular(11),
            child: Container(
              width: 47,
              height: 44,
              decoration: BoxDecoration(
                color: context.palette.elevated,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                    color: chosen
                        ? context.palette.brand
                        : context.palette.borderStrong,
                    width: chosen ? 2 : 1),
              ),
              child: Icon(icons[index],
                  color: chosen
                      ? context.palette.textPrimary
                      : context.palette.textSecondary),
            ),
          ),
        );
      }),
    );
  }

  Widget _alignmentOptions() => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
            color: context.palette.elevated,
            borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: List.generate(3, (index) {
            const icons = [
              Icons.format_align_left,
              Icons.format_align_center,
              Icons.format_align_right
            ];
            final chosen = _alignmentIndex == index;
            return Expanded(
              child: InkWell(
                onTap: () => _update(() => _alignmentIndex = index),
                borderRadius: BorderRadius.circular(9),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                      color: chosen ? context.palette.brand : Colors.transparent,
                      borderRadius: BorderRadius.circular(9)),
                  child: Icon(icons[index],
                      color: chosen
                          ? context.palette.onBrand
                          : context.palette.textMuted,
                      size: 20),
                ),
              ),
            );
          }),
        ),
      );

  Widget _styleOptions(double width) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: List.generate(_styleNames.length, (index) {
            final chosen = _styleIndex == index;
            final color = _backgroundColors[_backgroundColorIndex];
            return GestureDetector(
              onTap: () => _update(() => _styleIndex = index),
              child: Container(
                width: (width - 56) / 3.45,
                margin: const EdgeInsets.only(right: 10),
                child: Column(
                  children: [
                    Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color: index == 0
                            ? context.palette.skeleton
                            : index == 2
                                ? color
                                : color.withValues(
                                    alpha: index == 3 ? .45 : .72),
                        gradient: index == 1
                            ? LinearGradient(
                                colors: [color, color.withValues(alpha: .45)])
                            : null,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                            color: chosen
                                ? context.palette.brand
                                : context.palette.borderStrong,
                            width: chosen ? 2 : 1),
                      ),
                      child: const Center(
                          child: Icon(Icons.send_outlined,
                              color: Colors.white, size: 20)),
                    ),
                    const SizedBox(height: 4),
                    Text(_styleNames[index],
                        style: TextStyle(
                            color: chosen
                                ? context.palette.textPrimary
                                : context.palette.textSecondary,
                            fontSize: 11)),
                  ],
                ),
              ),
            );
          }),
        ),
      );

  Widget _label(String value) => Text(
        value,
        style: TextStyle(
            color: context.palette.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: .8),
      );
}

class _StickerSnapshot {
  const _StickerSnapshot({
    required this.prompt,
    required this.textColorIndex,
    required this.backgroundColorIndex,
    required this.shapeIndex,
    required this.alignmentIndex,
    required this.styleIndex,
  });

  final String prompt;
  final int textColorIndex;
  final int backgroundColorIndex;
  final int shapeIndex;
  final int alignmentIndex;
  final int styleIndex;
}

class _MediaPlaceholder extends StatelessWidget {
  const _MediaPlaceholder();

  @override
  Widget build(BuildContext context) => const ColoredBox(
        color: Color(0xFF1A1829),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_photo_alternate_outlined,
                  color: Colors.white70, size: 42),
              SizedBox(height: 8),
              Text('Choose story media to preview your sticker',
                  style: TextStyle(color: Colors.white70),
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}
