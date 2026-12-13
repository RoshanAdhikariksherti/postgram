import 'package:flutter/material.dart';

/// ============================================================================
/// COVER EDITOR MODEL
/// ============================================================================
///
/// Model for editing profile cover photos in Postgram.
/// Used in the Edit Cover screen.
///
/// ============================================================================

/// Cover aspect ratio options
enum CoverAspectRatio {
  original,
  ratio1_1,
  ratio4_3,
  ratio16_9,
  ratio2_3,
}

/// Extension for aspect ratio display and values
extension CoverAspectRatioExtension on CoverAspectRatio {
  String get displayName {
    switch (this) {
      case CoverAspectRatio.original:
        return 'Original';
      case CoverAspectRatio.ratio1_1:
        return '1:1';
      case CoverAspectRatio.ratio4_3:
        return '4:3';
      case CoverAspectRatio.ratio16_9:
        return '16:9';
      case CoverAspectRatio.ratio2_3:
        return '2:3';
    }
  }

  double get ratio {
    switch (this) {
      case CoverAspectRatio.original:
        return 1.0;
      case CoverAspectRatio.ratio1_1:
        return 1.0;
      case CoverAspectRatio.ratio4_3:
        return 4 / 3;
      case CoverAspectRatio.ratio16_9:
        return 16 / 9;
      case CoverAspectRatio.ratio2_3:
        return 2 / 3;
    }
  }

  /// Available aspect ratios
  static List<CoverAspectRatio> get values => [
        CoverAspectRatio.original,
        CoverAspectRatio.ratio1_1,
        CoverAspectRatio.ratio4_3,
        CoverAspectRatio.ratio16_9,
        CoverAspectRatio.ratio2_3,
      ];
}

/// Text position on cover
enum TextPosition {
  top,
  center,
  bottom,
  left,
  right,
}

/// Extension for text position display
extension TextPositionExtension on TextPosition {
  String get displayName {
    switch (this) {
      case TextPosition.top:
        return 'Top';
      case TextPosition.center:
        return 'Center';
      case TextPosition.bottom:
        return 'Bottom';
      case TextPosition.left:
        return 'Left';
      case TextPosition.right:
        return 'Right';
    }
  }

  /// Get alignment
  Alignment get alignment {
    switch (this) {
      case TextPosition.top:
        return Alignment.topCenter;
      case TextPosition.center:
        return Alignment.center;
      case TextPosition.bottom:
        return Alignment.bottomCenter;
      case TextPosition.left:
        return Alignment.centerLeft;
      case TextPosition.right:
        return Alignment.centerRight;
    }
  }

  /// Available text positions
  static List<TextPosition> get values => [
        TextPosition.top,
        TextPosition.center,
        TextPosition.bottom,
      ];
}

/// Text style for cover
enum TextStyleOption {
  classic,
  modern,
  bold,
  elegant,
  minimal,
}

/// Extension for text style display
extension TextStyleOptionExtension on TextStyleOption {
  String get displayName {
    switch (this) {
      case TextStyleOption.classic:
        return 'Classic';
      case TextStyleOption.modern:
        return 'Modern';
      case TextStyleOption.bold:
        return 'Bold';
      case TextStyleOption.elegant:
        return 'Elegant';
      case TextStyleOption.minimal:
        return 'Minimal';
    }
  }

  /// Get text style
  TextStyle get style {
    switch (this) {
      case TextStyleOption.classic:
        return const TextStyle(
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        );
      case TextStyleOption.modern:
        return const TextStyle(
          fontWeight: FontWeight.w700,
          letterSpacing: 0.0,
        );
      case TextStyleOption.bold:
        return const TextStyle(
          fontWeight: FontWeight.w900,
          letterSpacing: 1.0,
        );
      case TextStyleOption.elegant:
        return const TextStyle(
          fontWeight: FontWeight.w400,
          fontStyle: FontStyle.italic,
          letterSpacing: 1.5,
        );
      case TextStyleOption.minimal:
        return const TextStyle(
          fontWeight: FontWeight.w500,
          letterSpacing: 0.0,
        );
    }
  }

  /// Available text styles
  static List<TextStyleOption> get values => [
        TextStyleOption.classic,
        TextStyleOption.modern,
        TextStyleOption.bold,
        TextStyleOption.elegant,
        TextStyleOption.minimal,
      ];
}

/// Cover frame preset
enum CoverFrame {
  none,
  frame1,
  frame2,
  frame3,
  frame4,
  frame5,
}

/// Extension for cover frame display and thumbnail
extension CoverFrameExtension on CoverFrame {
  String get displayName {
    switch (this) {
      case CoverFrame.none:
        return 'None';
      case CoverFrame.frame1:
        return 'Frame 1';
      case CoverFrame.frame2:
        return 'Frame 2';
      case CoverFrame.frame3:
        return 'Frame 3';
      case CoverFrame.frame4:
        return 'Frame 4';
      case CoverFrame.frame5:
        return 'Frame 5';
    }
  }

  /// Get thumbnail asset path (would be actual assets in production)
  String get thumbnailPath {
    switch (this) {
      case CoverFrame.none:
        return '';
      case CoverFrame.frame1:
        return 'assets/images/cover_frames/frame1.png';
      case CoverFrame.frame2:
        return 'assets/images/cover_frames/frame2.png';
      case CoverFrame.frame3:
        return 'assets/images/cover_frames/frame3.png';
      case CoverFrame.frame4:
        return 'assets/images/cover_frames/frame4.png';
      case CoverFrame.frame5:
        return 'assets/images/cover_frames/frame5.png';
    }
  }

  /// Get overlay color for frame preview
  Color get overlayColor {
    switch (this) {
      case CoverFrame.none:
        return Colors.transparent;
      case CoverFrame.frame1:
        return const Color(0xFFFFD700).withValues(alpha: 0.3); // Gold
      case CoverFrame.frame2:
        return const Color(0xFFFF69B4).withValues(alpha: 0.3); // Pink
      case CoverFrame.frame3:
        return const Color(0xFF87CEEB).withValues(alpha: 0.3); // Light Blue
      case CoverFrame.frame4:
        return const Color(0xFF98FB98).withValues(alpha: 0.3); // Light Green
      case CoverFrame.frame5:
        return const Color(0xFFA020F0).withValues(alpha: 0.3); // Purple
    }
  }

  /// Available frames
  static List<CoverFrame> get values => [
        CoverFrame.frame1,
        CoverFrame.frame2,
        CoverFrame.frame3,
        CoverFrame.frame4,
        CoverFrame.frame5,
      ];
}

/// Profile grid preview item
class ProfileGridItem {
  final String? imageUrl;
  final bool isReel;
  final bool isSelected;

  const ProfileGridItem({
    this.imageUrl,
    this.isReel = false,
    this.isSelected = false,
  });

  /// Copy with method
  ProfileGridItem copyWith({
    String? imageUrl,
    bool? isReel,
    bool? isSelected,
  }) {
    return ProfileGridItem(
      imageUrl: imageUrl ?? this.imageUrl,
      isReel: isReel ?? this.isReel,
      isSelected: isSelected ?? this.isSelected,
    );
  }
}

/// Cover editor state
class CoverEditorState {
  final String? imageUrl;
  final String? title;
  final CoverFrame selectedFrame;
  final TextPosition textPosition;
  final TextStyleOption textStyle;
  final CoverAspectRatio aspectRatio;
  final List<ProfileGridItem> gridPreview;
  final bool isLoading;
  final String? error;

  const CoverEditorState({
    this.imageUrl,
    this.title,
    this.selectedFrame = CoverFrame.frame1,
    this.textPosition = TextPosition.bottom,
    this.textStyle = TextStyleOption.classic,
    this.aspectRatio = CoverAspectRatio.ratio1_1,
    this.gridPreview = const [],
    this.isLoading = false,
    this.error,
  });

  /// Copy with method
  CoverEditorState copyWith({
    String? imageUrl,
    String? title,
    CoverFrame? selectedFrame,
    TextPosition? textPosition,
    TextStyleOption? textStyle,
    CoverAspectRatio? aspectRatio,
    List<ProfileGridItem>? gridPreview,
    bool? isLoading,
    String? error,
  }) {
    return CoverEditorState(
      imageUrl: imageUrl ?? this.imageUrl,
      title: title ?? this.title,
      selectedFrame: selectedFrame ?? this.selectedFrame,
      textPosition: textPosition ?? this.textPosition,
      textStyle: textStyle ?? this.textStyle,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      gridPreview: gridPreview ?? this.gridPreview,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }

  /// Check if can save
  bool get canSave => imageUrl != null && !isLoading;

  /// Get grid preview as list of 3 items
  List<ProfileGridItem> get gridItems {
    if (gridPreview.isNotEmpty) return gridPreview;
    return [
      ProfileGridItem(imageUrl: imageUrl, isReel: true, isSelected: true),
      ProfileGridItem(imageUrl: imageUrl),
      ProfileGridItem(imageUrl: imageUrl),
    ];
  }

  /// Initial state
  static CoverEditorState get initial => const CoverEditorState(
        selectedFrame: CoverFrame.frame1,
        textPosition: TextPosition.bottom,
        textStyle: TextStyleOption.classic,
        aspectRatio: CoverAspectRatio.ratio1_1,
        gridPreview: [
          ProfileGridItem(isReel: true, isSelected: true),
          ProfileGridItem(),
          ProfileGridItem(),
        ],
      );
}
