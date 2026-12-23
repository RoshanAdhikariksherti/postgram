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

  /// Default filters (values on -100..+100 scale for UI sliders & FFmpeg eq)
  static const List<EditFilter> filters = [
    EditFilter(
      id: 'original',
      name: 'Original',
      thumbnailUrl: '',
    ),
    EditFilter(
      id: 'vivid',
      name: 'Vivid',
      thumbnailUrl: '',
      adjustments: {
        'saturation': 35,
        'contrast': 15,
      },
    ),
    EditFilter(
      id: 'warm',
      name: 'Warm',
      thumbnailUrl: '',
      adjustments: {
        'warmth': 30,
        'saturation': 15,
      },
    ),
    EditFilter(
      id: 'cool',
      name: 'Cool',
      thumbnailUrl: '',
      adjustments: {
        'warmth': -30,
        'contrast': 15,
      },
    ),
    EditFilter(
      id: 'nostalgia',
      name: 'Nostalgia',
      thumbnailUrl: '',
      adjustments: {
        'brightness': 10,
        'warmth': 35,
        'saturation': -15,
      },
    ),
    EditFilter(
      id: 'drama',
      name: 'Drama',
      thumbnailUrl: '',
      adjustments: {
        'contrast': 45,
        'saturation': 20,
        'brightness': -10,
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
        type: EditTool.warmth,
        name: 'Warmth',
        icon: Icons.wb_sunny_outlined),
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
  final String? filterId;
  final String? editedFilePath;

  const PhotoAdjustments({
    this.brightness = 0,
    this.contrast = 0,
    this.saturation = 0,
    this.warmth = 0,
    this.rotation,
    this.cropRect,
    this.filterId,
    this.editedFilePath,
  });

  bool get hasEdits =>
      brightness != 0 ||
      contrast != 0 ||
      saturation != 0 ||
      warmth != 0 ||
      (rotation != null && rotation != 0) ||
      cropRect != null ||
      (filterId != null && filterId != 'original');

  PhotoAdjustments copyWith({
    double? brightness,
    double? contrast,
    double? saturation,
    double? warmth,
    double? rotation,
    Rect? cropRect,
    bool clearCropRect = false,
    String? filterId,
    String? editedFilePath,
  }) {
    return PhotoAdjustments(
      brightness: brightness ?? this.brightness,
      contrast: contrast ?? this.contrast,
      saturation: saturation ?? this.saturation,
      warmth: warmth ?? this.warmth,
      rotation: rotation ?? this.rotation,
      cropRect: clearCropRect ? null : (cropRect ?? this.cropRect),
      filterId: filterId ?? this.filterId,
      editedFilePath: editedFilePath ?? this.editedFilePath,
    );
  }

  /// Reset all adjustments
  PhotoAdjustments reset() => const PhotoAdjustments();
}
