import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/design_system/postgram_spacing.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';

import '../models/edit_filter_model.dart';
import '../services/media_editor_service.dart';

/// ============================================================================
/// PHOTO EDITOR SCREEN
/// ============================================================================
///
/// Screen for editing photos with live filters, adjustments, crop/rotate,
/// and FFmpeg-backed export.
///
/// ============================================================================

class PhotoEditorScreen extends StatefulWidget {
  final String imageUrl;
  final PhotoAdjustments? initialAdjustments;
  final ValueChanged<PhotoAdjustments>? onSaved;

  const PhotoEditorScreen({
    super.key,
    required this.imageUrl,
    this.initialAdjustments,
    this.onSaved,
  });

  @override
  State<PhotoEditorScreen> createState() => _PhotoEditorScreenState();
}

class _PhotoEditorScreenState extends State<PhotoEditorScreen> {
  late PhotoAdjustments _adjustments;
  final List<PhotoAdjustments> _history = [];
  EditFilter? _selectedFilter;
  EditTool? _selectedTool;
  bool _showOriginal = false;
  bool _isExporting = false;
  bool _flipHorizontal = false;
  String? _localOverridePath;
  String _selectedCropPreset = 'Original';
  String _overlayText = '';
  Offset _textOffset = const Offset(0, -40);
  String? _selectedSticker;
  Offset _stickerOffset = const Offset(0, 40);

  static const List<String> _stickerOptions = ['🔥', '❤️', '😂', '✨', '😍', '👏', '🎉', '💯'];

  static const Map<String, Rect?> _cropPresets = {
    'Original': null,
    '1:1': Rect.fromLTWH(0.1, 0.1, 0.8, 0.8),
    '4:5': Rect.fromLTWH(0.1, 0.0, 0.8, 1.0),
    '16:9': Rect.fromLTWH(0.0, 0.22, 1.0, 0.56),
  };

  String get _activeImagePath =>
      (_localOverridePath != null && _localOverridePath!.isNotEmpty)
          ? _localOverridePath!
          : widget.imageUrl.trim();

  ImageProvider? get _imageProvider {
    final url = _activeImagePath;
    if (url.isEmpty) return null;
    final isRemote = url.startsWith('http://') || url.startsWith('https://');
    return isRemote ? NetworkImage(url) : FileImage(File(url));
  }

  int get _quarterTurns => (((_adjustments.rotation ?? 0) / 90).round()) % 4;

  bool get _hasAnyEdits =>
      _adjustments.hasEdits || _flipHorizontal;

  void _pushHistory() {
    _history.add(_adjustments);
    if (_history.length > 25) _history.removeAt(0);
  }

  void _undo() {
    if (_history.isEmpty) return;
    setState(() {
      _adjustments = _history.removeLast();
      _selectedFilter = EditFilter.filters.firstWhere(
        (f) => f.id == (_adjustments.filterId ?? 'original'),
        orElse: () => EditFilter.filters[0],
      );
      _showOriginal = false;
    });
  }

  Future<void> _pickPhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;
    if (rejectOversizedMedia(
      context,
      picked,
      maxBytes: MediaSizeLimits.postMaxImageBytes,
      mediaLabel: 'photo',
    )) {
      return;
    }
    setState(() {
      _localOverridePath = picked.path;
      _showOriginal = false;
    });
  }

  Future<void> _editTextOverlay() async {
    final controller = TextEditingController(text: _overlayText);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1A33),
        title: const Text('Add Text', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'Write something...',
            hintStyle: TextStyle(color: Colors.white54),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(''),
            child: const Text('Clear'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null && mounted) {
      setState(() => _overlayText = result);
    }
  }

  void _openStickerPicker() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1E1A33),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Wrap(
            spacing: 16,
            runSpacing: 16,
            alignment: WrapAlignment.center,
            children: [
              for (final emoji in _stickerOptions)
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    setState(() => _selectedSticker =
                        _selectedSticker == emoji ? null : emoji);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _selectedSticker == emoji
                          ? context.palette.brand
                          : Colors.white12,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(emoji, style: const TextStyle(fontSize: 28)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _adjustments = widget.initialAdjustments ?? const PhotoAdjustments();
    final initialFilterId = _adjustments.filterId ?? 'original';
    _selectedFilter = EditFilter.filters.firstWhere(
      (f) => f.id == initialFilterId,
      orElse: () => EditFilter.filters[0],
    );
  }

  Future<void> _saveAndExit() async {
    if (_isExporting) return;

    PhotoAdjustments result = _adjustments;
    final imagePath = _activeImagePath;

    if (imagePath.isNotEmpty && _hasAnyEdits) {
      setState(() => _isExporting = true);
      try {
        final exported = await MediaEditorService.exportEditedPhoto(
          imageUrl: imagePath,
          adjustments: _adjustments,
          flipHorizontal: _flipHorizontal,
        );
        result = _adjustments.copyWith(editedFilePath: exported.path);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Photo export failed: $e')),
          );
        }
        if (mounted) setState(() => _isExporting = false);
        return;
      }
      if (mounted) setState(() => _isExporting = false);
    }

    widget.onSaved?.call(result);
    if (mounted) {
      Navigator.of(context).pop(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
          onPressed: _isExporting ? null : () => Navigator.of(context).pop(),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Postgram',
            style: theme.textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        centerTitle: true,
        actions: [
          if (_history.isNotEmpty)
            IconButton(
              tooltip: 'Undo',
              icon: const Icon(Icons.undo_rounded, color: Colors.white),
              onPressed: _isExporting ? null : _undo,
            ),
          IconButton(
            tooltip: 'Flip horizontal',
            icon: Icon(
              Icons.flip_rounded,
              color: _flipHorizontal ? context.palette.brand : Colors.white,
            ),
            onPressed: _isExporting
                ? null
                : () => setState(() {
                      _flipHorizontal = !_flipHorizontal;
                      _showOriginal = false;
                    }),
          ),
          IconButton(
            tooltip: 'Add text',
            icon: const Icon(Icons.text_fields_rounded, color: Colors.white),
            onPressed: _isExporting ? null : _editTextOverlay,
          ),
          IconButton(
            tooltip: 'Stickers',
            icon: const Icon(Icons.emoji_emotions_outlined, color: Colors.white),
            onPressed: _isExporting ? null : _openStickerPicker,
          ),
          IconButton(
            tooltip: 'Pick photo',
            icon: const Icon(Icons.photo_library_outlined, color: Colors.white),
            onPressed: _isExporting ? null : _pickPhoto,
          ),
          TextButton(
            onPressed: _isExporting ? null : _saveAndExit,
            child: _isExporting
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: context.palette.brand,
                    ),
                  )
                : Text(
                    'Next >',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: context.palette.brand,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: _buildImagePreview(size)),
          _buildToolsBar(),
          if (_selectedTool == EditTool.crop) _buildCropPresetsBar(),
          if (_isSliderTool(_selectedTool)) _buildAdjustmentSlider(),
          _buildFilterCarousel(),
          _buildBottomActions(),
        ],
      ),
    );
  }

  bool _isSliderTool(EditTool? tool) =>
      tool == EditTool.brightness ||
      tool == EditTool.contrast ||
      tool == EditTool.saturation ||
      tool == EditTool.warmth;

  Widget _buildImagePreview(Size size) {
    final provider = _imageProvider;

    return Container(
      width: double.infinity,
      height: size.height * 0.45,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.white24, width: 1.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Stack(
          children: [
            Positioned.fill(
              child: provider == null
                  ? Container(
                      color: context.palette.textPrimary,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.image_outlined,
                                color: Colors.white54, size: 64),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: _pickPhoto,
                              icon: const Icon(Icons.photo_library_outlined),
                              label: const Text('Select Photo'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.diagonal3Values(
                        (!_showOriginal && _flipHorizontal) ? -1.0 : 1.0,
                        1.0,
                        1.0,
                      ),
                      child: RotatedBox(
                        quarterTurns: _showOriginal ? 0 : _quarterTurns,
                        child: _showOriginal
                            ? _buildImageWidget(provider)
                            : ColorFiltered(
                                colorFilter: ColorFilter.matrix(
                                  _buildColorMatrix(_adjustments),
                                ),
                                child: _buildImageWidget(provider),
                              ),
                      ),
                    ),
            ),
            if (!_showOriginal && _overlayText.isNotEmpty)
              Center(
                child: Transform.translate(
                  offset: _textOffset,
                  child: GestureDetector(
                    onPanUpdate: (d) =>
                        setState(() => _textOffset += d.delta),
                    onTap: _editTextOverlay,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _overlayText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (!_showOriginal && _selectedSticker != null)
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
                      style: const TextStyle(fontSize: 44),
                    ),
                  ),
                ),
              ),
            if (_selectedTool == EditTool.crop || _adjustments.cropRect != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _CropOverlayPainter(
                      cropRect: _adjustments.cropRect,
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _GridOverlayPainter()),
              ),
            ),
            Positioned(
              bottom: 12,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildToggleButton(
                        'Original',
                        _showOriginal,
                        true,
                        () => setState(() => _showOriginal = true),
                      ),
                      _buildToggleButton(
                        'Edited',
                        !_showOriginal,
                        false,
                        () => setState(() => _showOriginal = false),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageWidget(ImageProvider provider) {
    return Image(
      image: provider,
      fit: BoxFit.contain,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return Container(
          color: context.palette.textPrimary,
          child: Center(
            child: CircularProgressIndicator(
              value: loadingProgress.expectedTotalBytes != null
                  ? loadingProgress.cumulativeBytesLoaded /
                      loadingProgress.expectedTotalBytes!
                  : null,
              color: context.palette.brand,
            ),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) => Container(
        color: context.palette.textPrimary,
        child: const Icon(Icons.broken_image_outlined,
            color: Colors.white54, size: 64),
      ),
    );
  }

  Widget _buildToggleButton(
    String text,
    bool isActive,
    bool isLeft,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? context.palette.brand : Colors.transparent,
          borderRadius: BorderRadius.horizontal(
            left: isLeft ? const Radius.circular(20) : Radius.zero,
            right: isLeft ? Radius.zero : const Radius.circular(20),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isActive) const Icon(Icons.circle, color: Colors.white, size: 8),
            if (isActive) const SizedBox(width: 4),
            Text(
              text,
              style: TextStyle(
                color: isActive
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.7),
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToolsBar() {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: PostgramSpacing.small),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: PostgramSpacing.medium),
        child: Row(
          children: EditToolModel.tools.map((tool) {
            final isSelected = _selectedTool == tool.type;
            return GestureDetector(
              onTap: () => _selectTool(tool.type),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected
                      ? context.palette.brand
                      : Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      tool.icon,
                      color: isSelected
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.7),
                      size: 22,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tool.name,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: isSelected
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildCropPresetsBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.medium, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: _cropPresets.keys.map((preset) {
          final isActive = _selectedCropPreset == preset;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: ChoiceChip(
              label: Text(preset),
              selected: isActive,
              selectedColor: context.palette.brand,
              backgroundColor: Colors.white12,
              labelStyle: TextStyle(
                color: isActive ? Colors.white : Colors.white70,
                fontSize: 12,
              ),
              onSelected: (_) {
                setState(() {
                  _selectedCropPreset = preset;
                  final rect = _cropPresets[preset];
                  _adjustments = rect == null
                      ? _adjustments.copyWith(clearCropRect: true)
                      : _adjustments.copyWith(cropRect: rect);
                  _showOriginal = false;
                });
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  double _currentSliderValue() {
    switch (_selectedTool) {
      case EditTool.brightness:
        return _adjustments.brightness;
      case EditTool.contrast:
        return _adjustments.contrast;
      case EditTool.saturation:
        return _adjustments.saturation;
      case EditTool.warmth:
        return _adjustments.warmth;
      default:
        return 0;
    }
  }

  String _currentSliderLabel() {
    switch (_selectedTool) {
      case EditTool.brightness:
        return 'Brightness';
      case EditTool.contrast:
        return 'Contrast';
      case EditTool.saturation:
        return 'Saturation';
      case EditTool.warmth:
        return 'Warmth';
      default:
        return '';
    }
  }

  void _updateSliderValue(double value) {
    setState(() {
      _showOriginal = false;
      switch (_selectedTool) {
        case EditTool.brightness:
          _adjustments = _adjustments.copyWith(brightness: value);
          break;
        case EditTool.contrast:
          _adjustments = _adjustments.copyWith(contrast: value);
          break;
        case EditTool.saturation:
          _adjustments = _adjustments.copyWith(saturation: value);
          break;
        case EditTool.warmth:
          _adjustments = _adjustments.copyWith(warmth: value);
          break;
        default:
          break;
      }
    });
  }

  Widget _buildAdjustmentSlider() {
    final val = _currentSliderValue().clamp(-100.0, 100.0);
    final formatted = val >= 0 ? '+${val.round()}' : '${val.round()}';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: PostgramSpacing.xLarge),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _currentSliderLabel(),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 12,
                ),
              ),
              Text(
                formatted,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: context.palette.brand,
              inactiveTrackColor: Colors.white24,
              thumbColor: Colors.white,
              overlayColor: context.palette.brand.withValues(alpha: 0.2),
            ),
            child: Slider(
              value: val,
              min: -100,
              max: 100,
              onChanged: _updateSliderValue,
            ),
          ),
        ],
      ),
    );
  }

  void _cycleFilter(int delta) {
    final filters = EditFilter.filters;
    final current = filters.indexWhere(
        (filter) => filter.id == (_selectedFilter?.id ?? 'original'));
    final base = current < 0 ? 0 : current;
    final next = (base + delta) % filters.length;
    _selectFilter(filters[next < 0 ? next + filters.length : next]);
  }

  void _showAllFilters() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final filter in EditFilter.filters)
              ListTile(
                leading: const Icon(Icons.filter_vintage_rounded),
                title: Text(filter.name),
                trailing: _selectedFilter?.id == filter.id
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _selectFilter(filter);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterCarousel() {
    final theme = Theme.of(context);
    final provider = _imageProvider;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: PostgramSpacing.medium),
          child: Row(
            children: [
              Text(
                'Filters',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              IconButton(
                icon: Icon(Icons.arrow_back_ios_new_rounded,
                    color: Colors.white.withValues(alpha: 0.7), size: 18),
                onPressed: () => _cycleFilter(-1),
              ),
              IconButton(
                icon: Icon(Icons.arrow_forward_ios_rounded,
                    color: Colors.white.withValues(alpha: 0.7), size: 18),
                onPressed: () => _cycleFilter(1),
              ),
              TextButton(
                onPressed: _showAllFilters,
                child: Text(
                  'More \u25BE',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          height: 80,
          margin: const EdgeInsets.symmetric(vertical: PostgramSpacing.small),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding:
                const EdgeInsets.symmetric(horizontal: PostgramSpacing.medium),
            itemCount: EditFilter.filters.length,
            separatorBuilder: (context, index) =>
                const SizedBox(width: PostgramSpacing.small),
            itemBuilder: (context, index) {
              final filter = EditFilter.filters[index];
              final isSelected = _selectedFilter?.id == filter.id;
              final previewAdj = PhotoAdjustments(
                brightness: filter.adjustments['brightness'] ?? 0,
                contrast: filter.adjustments['contrast'] ?? 0,
                saturation: filter.adjustments['saturation'] ?? 0,
                warmth: filter.adjustments['warmth'] ?? 0,
              );

              return GestureDetector(
                onTap: () => _selectFilter(filter),
                child: Container(
                  width: 80,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(PostgramSpacing.small),
                    border: Border.all(
                      color: isSelected
                          ? context.palette.brand
                          : Colors.white24,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Stack(
                    children: [
                      ClipRRect(
                        borderRadius:
                            BorderRadius.circular(PostgramSpacing.small - 1),
                        child: provider != null
                            ? ColorFiltered(
                                colorFilter: ColorFilter.matrix(
                                  _buildColorMatrix(previewAdj),
                                ),
                                child: Image(
                                  image: provider,
                                  width: 80,
                                  height: 80,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    width: 80,
                                    height: 80,
                                    color: Colors.grey[850],
                                    child: const Icon(Icons.filter_vintage,
                                        color: Colors.white54, size: 24),
                                  ),
                                ),
                              )
                            : Container(
                                width: 80,
                                height: 80,
                                color: Colors.grey[850],
                                child: const Icon(Icons.filter_vintage,
                                    color: Colors.white54, size: 24),
                              ),
                      ),
                      Positioned(
                        bottom: 4,
                        left: 4,
                        right: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? context.palette.brand
                                : Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (isSelected)
                                const Padding(
                                  padding: EdgeInsets.only(right: 3),
                                  child: Icon(Icons.check_rounded,
                                      color: Colors.white, size: 11),
                                ),
                              Flexible(
                                child: Text(
                                  filter.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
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
            },
          ),
        ),
      ],
    );
  }

  Widget _buildBottomActions() {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.all(PostgramSpacing.medium),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
              ),
              child: TextButton.icon(
                onPressed:
                    _isExporting ? null : () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded,
                    color: Colors.white, size: 16),
                label: const Text(
                  'Cancel',
                  style: TextStyle(color: Colors.white, fontSize: 14),
                ),
              ),
            ),
          ),
          const SizedBox(width: PostgramSpacing.medium),
          Expanded(
            flex: 2,
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: context.palette.brand,
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextButton(
                onPressed: _isExporting ? null : _saveAndExit,
                child: _isExporting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'Done',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<double> _buildColorMatrix(PhotoAdjustments adj) {
    final brightness = adj.brightness / 100.0;
    final contrast = (adj.contrast / 100.0) + 1.0;
    final saturation = (adj.saturation / 100.0) + 1.0;
    final warmth = (adj.warmth / 100.0) * 0.15;

    final rScale = contrast * saturation * (1 + warmth);
    final gScale = contrast * saturation;
    final bScale = contrast * saturation * (1 - warmth);
    final offset = brightness * 128.0;

    return [
      rScale,
      0,
      0,
      0,
      offset,
      0,
      gScale,
      0,
      0,
      offset,
      0,
      0,
      bScale,
      0,
      offset,
      0,
      0,
      0,
      1,
      0,
    ];
  }

  void _selectTool(EditTool tool) {
    if (tool == EditTool.rotate) {
      setState(() {
        _pushHistory();
        final nextRot = ((_adjustments.rotation ?? 0) + 90) % 360;
        _adjustments = _adjustments.copyWith(rotation: nextRot);
        _showOriginal = false;
      });
      return;
    }

    if (tool == EditTool.reset) {
      setState(() {
        _pushHistory();
        _adjustments = _adjustments.reset();
        _flipHorizontal = false;
        _overlayText = '';
        _selectedSticker = null;
        _selectedFilter = EditFilter.filters[0];
        _selectedCropPreset = 'Original';
        _selectedTool = null;
        _showOriginal = false;
      });
      return;
    }

    setState(() {
      _selectedTool = _selectedTool == tool ? null : tool;
    });
  }

  void _selectFilter(EditFilter filter) {
    setState(() {
      _pushHistory();
      _selectedFilter = filter;
      _showOriginal = false;
      _adjustments = _adjustments.copyWith(
        filterId: filter.id,
        brightness: filter.adjustments['brightness'] ?? 0,
        contrast: filter.adjustments['contrast'] ?? 0,
        saturation: filter.adjustments['saturation'] ?? 0,
        warmth: filter.adjustments['warmth'] ?? 0,
      );
    });
  }
}

/// Crop overlay painter
class _CropOverlayPainter extends CustomPainter {
  final Rect? cropRect;

  const _CropOverlayPainter({this.cropRect});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = cropRect != null
        ? Rect.fromLTWH(
            cropRect!.left * size.width,
            cropRect!.top * size.height,
            cropRect!.width * size.width,
            cropRect!.height * size.height,
          )
        : Rect.fromLTWH(
            size.width * 0.1,
            size.height * 0.1,
            size.width * 0.8,
            size.height * 0.8,
          );

    final dimPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;

    final fullPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final holePath = Path()..addRect(rect);
    final overlayPath =
        Path.combine(PathOperation.difference, fullPath, holePath);
    canvas.drawPath(overlayPath, dimPaint);

    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Colors.white;
    canvas.drawRect(rect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) =>
      oldDelegate.cropRect != cropRect;
}

/// Grid overlay painter
class _GridOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..strokeWidth = 0.5;

    final thirdWidth = size.width / 3;
    final thirdHeight = size.height / 3;

    canvas.drawLine(
        Offset(thirdWidth, 0), Offset(thirdWidth, size.height), paint);
    canvas.drawLine(
        Offset(thirdWidth * 2, 0), Offset(thirdWidth * 2, size.height), paint);
    canvas.drawLine(
        Offset(0, thirdHeight), Offset(size.width, thirdHeight), paint);
    canvas.drawLine(
        Offset(0, thirdHeight * 2), Offset(size.width, thirdHeight * 2), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
