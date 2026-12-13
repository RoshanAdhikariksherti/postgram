import 'package:flutter/material.dart';

/// ============================================================================
/// EDIT FILTER MODEL
/// ============================================================================
///
/// Model for photo editing filters and adjustments.
///
/// ============================================================================

class EditFilter {
  final String id;
  final String name;
  final String thumbnailUrl;
  final Map<String, double> adjustments;

  const EditFilter({
    required this.id,
    required this.name,
    required this.thumbnailUrl,
    this.adjustments = const {},
  });

  /// Default filters
  static const List<EditFilter> filters = [
    EditFilter(
      id: 'original',
      name: 'Original',
      thumbnailUrl: 'assets/images/filters/original.png',
    ),
    EditFilter(
      id: 'vivid',
      name: 'Vivid',
      thumbnailUrl: 'assets/images/filters/vivid.png',
      adjustments: {
        'saturation': 1.3,
        'contrast': 1.1,
      },
    ),
    EditFilter(
      id: 'warm',
      name: 'Warm',
      thumbnailUrl: 'assets/images/filters/warm.png',
      adjustments: {
        'warmth': 1.2,
        'saturation': 1.1,
      },
    ),
    EditFilter(
      id: 'cool',
      name: 'Cool',
      thumbnailUrl: 'assets/images/filters/cool.png',
      adjustments: {
        'warmth': 0.8,
        'contrast': 1.1,
      },
    ),
    EditFilter(
      id: 'nostalgia',
      name: 'Nostalgia',
      thumbnailUrl: 'assets/images/filters/nostalgia.png',
      adjustments: {
        'brightness': 1.1,
        'warmth': 1.3,
        'saturation': 0.9,
      },
    ),
    EditFilter(
      id: 'drama',
      name: 'Drama',
      thumbnailUrl: 'assets/images/filters/drama.png',
      adjustments: {
        'contrast': 1.5,
        'saturation': 1.2,
        'brightness': 0.9,
      },
    ),
  ];
}

/// Edit tool type
enum EditTool {
  crop,
  rotate,
  brightness,
  contrast,
  saturation,
  warmth,
  color,
  reset,
}

/// Edit tool model
class EditToolModel {
  final EditTool type;
  final String name;
  final IconData icon;

  const EditToolModel({
    required this.type,
    required this.name,
    required this.icon,
  });

  static const List<EditToolModel> tools = [
    EditToolModel(type: EditTool.crop, name: 'Crop', icon: Icons.crop_rounded),
    EditToolModel(
        type: EditTool.rotate,
        name: 'Rotate',
        icon: Icons.rotate_90_degrees_ccw_rounded),
    EditToolModel(
        type: EditTool.brightness,
        name: 'Brightness',
        icon: Icons.brightness_6_rounded),
    EditToolModel(
        type: EditTool.contrast,
        name: 'Contrast',
        icon: Icons.contrast_rounded),
    EditToolModel(
        type: EditTool.saturation,
        name: 'Saturation',
        icon: Icons.palette_rounded),
    EditToolModel(
        type: EditTool.reset, name: 'Reset', icon: Icons.refresh_rounded),
  ];
}

/// Photo edit adjustments
class PhotoAdjustments {
  final double brightness;
  final double contrast;
  final double saturation;
  final double warmth;
  final double? rotation;
  final Rect? cropRect;

  const PhotoAdjustments({
    this.brightness = 0,
    this.contrast = 0,
    this.saturation = 0,
    this.warmth = 0,
    this.rotation,
    this.cropRect,
  });

  PhotoAdjustments copyWith({
    double? brightness,
    double? contrast,
    double? saturation,
    double? warmth,
    double? rotation,
    Rect? cropRect,
  }) {
    return PhotoAdjustments(
      brightness: brightness ?? this.brightness,
      contrast: contrast ?? this.contrast,
      saturation: saturation ?? this.saturation,
      warmth: warmth ?? this.warmth,
      rotation: rotation ?? this.rotation,
      cropRect: cropRect ?? this.cropRect,
    );
  }

  /// Reset all adjustments
  PhotoAdjustments reset() => const PhotoAdjustments();
}
