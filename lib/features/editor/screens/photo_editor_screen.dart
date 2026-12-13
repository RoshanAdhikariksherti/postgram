import 'dart:io';

import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';

import '../models/edit_filter_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/design_system/postgram_spacing.dart';


/// ============================================================================
/// PHOTO EDITOR SCREEN
/// ============================================================================
///
/// Screen for editing photos with filters and adjustments.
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
  EditFilter? _selectedFilter;
  EditTool? _selectedTool;
  bool _showOriginal = false;
  double _brightnessValue = 0;

  // Picker ta local file path pathauchha; http(s) URL pani support garchha.
  ImageProvider get _imageProvider {
    final url = widget.imageUrl;
    final isRemote = url.startsWith('http://') || url.startsWith('https://');
    return isRemote ? NetworkImage(url) : FileImage(File(url));
  }

  @override
  void initState() {
    super.initState();
    _adjustments = widget.initialAdjustments ?? const PhotoAdjustments();
    _selectedFilter = EditFilter.filters[0]; // Original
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
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: AppBarTitleWithLogo(child: Text(
          'Postgram',
          style: theme.textTheme.titleLarge?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        )),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: () {
              // Save and go to next
              if (widget.onSaved != null) {
                widget.onSaved!(_adjustments);
              }
              Navigator.of(context).pop(_adjustments);
            },
            child: Text(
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
          // Image Preview
          Expanded(
            child: _buildImagePreview(size),
          ),

          // Original/Edited Toggle
          _buildOriginalToggle(),

          // Tools
          _buildToolsBar(),

          // Adjustment Slider
          if (_selectedTool == EditTool.brightness) _buildAdjustmentSlider(),

          // Filter Carousel
          _buildFilterCarousel(),

          // Bottom Actions
          _buildBottomActions(),
        ],
      ),
    );
  }

  Widget _buildImagePreview(Size size) {
    return Container(
      width: double.infinity,
      height: size.height * 0.45,
      decoration: BoxDecoration(
        border: Border.all(color: Colors.white, width: 2),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Stack(
        children: [
          // Image
          Positioned.fill(
            child: _showOriginal
                ? Image(
                    image: _imageProvider,
                    fit: BoxFit.cover,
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
                      child: const Icon(Icons.image, color: Colors.white, size: 64),
                    ),
                  )
                : ColorFiltered(
                    colorFilter: ColorFilter.matrix(_buildColorMatrix()),
                    child: Image(
                      image: _imageProvider,
                      fit: BoxFit.cover,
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
                        child: const Icon(Icons.image, color: Colors.white, size: 64),
                      ),
                    ),
                  ),
          ),

          // Crop overlay (if crop tool selected)
          if (_selectedTool == EditTool.crop)
            Positioned.fill(
              child: CustomPaint(
                painter: _CropOverlayPainter(),
              ),
            ),

          // Rule of thirds grid
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _GridOverlayPainter(),
              ),
            ),
          ),

          // Original/Edited badge
          Positioned(
            bottom: 16,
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
                    _buildToggleButton('Original', _showOriginal, true),
                    _buildToggleButton('Edited', !_showOriginal, false),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToggleButton(String text, bool isActive, bool isLeft) {
    return Container(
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
              color: isActive ? Colors.white : Colors.white.withValues(alpha: 0.7),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOriginalToggle() {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildToggleButton('Original', _showOriginal, true),
          _buildToggleButton('Edited', !_showOriginal, false),
        ],
      ),
    );
  }

  Widget _buildToolsBar() {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: PostgramSpacing.medium),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: PostgramSpacing.medium),
        child: Row(
          children: EditToolModel.tools.map((tool) {
            final isSelected = _selectedTool == tool.type;
            return GestureDetector(
              onTap: () => _selectTool(tool.type),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 8),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                      size: 24,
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

  Widget _buildAdjustmentSlider() {
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.symmetric(horizontal: PostgramSpacing.xLarge),
          child: Column(
            children: [
              // Slider
              Container(
                height: 2,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(1),
                  gradient: LinearGradient(
                    colors: [
                      context.palette.brand,
                      Colors.white,
                      context.palette.brand,
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Thumb
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: context.palette.brand, width: 2),
                ),
              ),
              const SizedBox(height: 8),

              // Value
              Text(
                '+${_brightnessValue.toInt()}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),

              // Label
              Text(
                'Brightness',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 12,
                ),
              ),

              // Range labels
              Row(
                children: [
                  Text(
                    '-100',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 10,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '+100',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section header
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
                    color: Colors.white.withValues(alpha: 0.7)),
                onPressed: () => _cycleFilter(-1),
              ),
              IconButton(
                icon: Icon(Icons.arrow_forward_ios_rounded,
                    color: Colors.white.withValues(alpha: 0.7)),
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

        // Filter thumbnails
        Container(
          height: 80,
          margin: const EdgeInsets.symmetric(vertical: PostgramSpacing.small),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: PostgramSpacing.medium),
            itemCount: EditFilter.filters.length,
            separatorBuilder: (context, index) =>
                const SizedBox(width: PostgramSpacing.small),
            itemBuilder: (context, index) {
              final filter = EditFilter.filters[index];
              final isSelected = _selectedFilter?.id == filter.id;

              return GestureDetector(
                onTap: () => _selectFilter(filter),
                child: Container(
                  width: 80,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(PostgramSpacing.small),
                    border: Border.all(
                      color: isSelected
                          ? context.palette.brand
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Stack(
                    children: [
                      // Thumbnail
                      ClipRRect(
                        borderRadius:
                            BorderRadius.circular(PostgramSpacing.small),
                        child: Image.network(
                          filter.thumbnailUrl,
                          width: 80,
                          height: 80,
                          fit: BoxFit.cover,
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Container(
                              width: 80,
                              height: 80,
                              color: context.palette.textPrimary,
                              child: Center(
                                child: CircularProgressIndicator(
                                  value: loadingProgress.expectedTotalBytes !=
                                          null
                                      ? loadingProgress.cumulativeBytesLoaded /
                                          loadingProgress.expectedTotalBytes!
                                      : null,
                                  color: context.palette.brand,
                                ),
                              ),
                            );
                          },
                          errorBuilder: (context, error, stackTrace) =>
                              Container(
                            width: 80,
                            height: 80,
                            color: Colors.grey[800],
                            child: const Icon(Icons.image,
                                color: Colors.white, size: 24),
                          ),
                        ),
                      ),

                      // Selected indicator
                      if (isSelected)
                        Positioned(
                          bottom: 4,
                          left: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: context.palette.brand,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.check_rounded,
                                    color: Colors.white, size: 12),
                                const SizedBox(width: 4),
                                Text(
                                  filter.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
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
          // Cancel
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
              ),
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.radio_button_unchecked_rounded,
                    color: Colors.white, size: 16),
                label: const Text(
                  'Cancel \u25BE',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: PostgramSpacing.medium),

          // Done
          Expanded(
            flex: 2,
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: context.palette.brand,
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextButton(
                onPressed: () {
                  if (widget.onSaved != null) {
                    widget.onSaved!(_adjustments);
                  }
                  Navigator.of(context).pop(_adjustments);
                },
                child: Text(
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

  List<double> _buildColorMatrix() {
    // Apply brightness, contrast, saturation, warmth adjustments
    final brightness = _brightnessValue / 100;
    final contrast = _adjustments.contrast / 100 + 1;
    final saturation = _adjustments.saturation / 100 + 1;
    final warmth = _adjustments.warmth / 100 * 0.1;

    return [
      contrast * saturation * (1 + warmth),
      0,
      0,
      0,
      brightness * 255,
      0,
      contrast * saturation,
      0,
      0,
      brightness * 255,
      0,
      0,
      contrast * saturation,
      0,
      brightness * 255,
      0,
      0,
      0,
      1,
      0,
    ];
  }

  void _selectTool(EditTool? tool) {
    setState(() {
      _selectedTool = tool;
      if (tool == EditTool.brightness) {
        _brightnessValue = _adjustments.brightness;
      }
    });
  }

  void _selectFilter(EditFilter filter) {
    setState(() {
      _selectedFilter = filter;
      // Apply filter adjustments
      _adjustments = _adjustments.copyWith(
        brightness: filter.adjustments['brightness'] ?? 0,
        contrast: filter.adjustments['contrast'] ?? 0,
        saturation: filter.adjustments['saturation'] ?? 0,
        warmth: filter.adjustments['warmth'] ?? 0,
      );
    });
  }

  void _toggleOriginal() {
    setState(() {
      _showOriginal = !_showOriginal;
    });
  }
}

/// Crop overlay painter
class _CropOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withValues(alpha: 0.5)
      ..style = PaintingStyle.fill;

    // Draw semi-transparent overlay outside crop area
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint);

    // Clear center area (crop area)
    paint.style = PaintingStyle.stroke;
    paint.strokeWidth = 1;
    paint.color = Colors.white;

    final cropSize = Size(size.width * 0.8, size.height * 0.8);
    final offsetX = (size.width - cropSize.width) / 2;
    final offsetY = (size.height - cropSize.height) / 2;

    canvas.drawRect(
      Rect.fromLTWH(offsetX, offsetY, cropSize.width, cropSize.height),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Grid overlay painter
class _GridOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.3)
      ..strokeWidth = 0.5;

    // Draw rule of thirds grid
    final thirdWidth = size.width / 3;
    final thirdHeight = size.height / 3;

    // Vertical lines
    canvas.drawLine(
        Offset(thirdWidth, 0), Offset(thirdWidth, size.height), paint);
    canvas.drawLine(
        Offset(thirdWidth * 2, 0), Offset(thirdWidth * 2, size.height), paint);

    // Horizontal lines
    canvas.drawLine(
        Offset(0, thirdHeight), Offset(size.width, thirdHeight), paint);
    canvas.drawLine(
        Offset(0, thirdHeight * 2), Offset(size.width, thirdHeight * 2), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
