import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:postgram/features/profiles/models/cover_model.dart';

/// ============================================================================
/// COVER EDITOR CONTROLLER
/// ============================================================================
///
/// Riverpod controller for managing cover photo editing state.
/// Handles image selection, frame selection, text options, and saving.
///
/// ============================================================================

/// Controller provider
final coverEditorControllerProvider =
    StateNotifierProvider<CoverEditorController, CoverEditorState>((ref) {
  return CoverEditorController();
});

/// Controller class
class CoverEditorController extends StateNotifier<CoverEditorState> {
  CoverEditorController() : super(CoverEditorState.initial);

  /// Set image from URL
  void setImageUrl(String? url) {
    state = state.copyWith(
      imageUrl: url,
      error: null,
    );
  }

  /// Set image from file
  void setImageFile(File? file) {
    state = state.copyWith(
      imageUrl: file?.path,
      error: null,
    );
  }

  /// Select image from gallery
  Future<void> pickFromGallery() async {
    try {
      final picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 90,
      );

      if (image != null) {
        final file = File(image.path);
        final sizeError = MediaSizeGuard.checkFile(
          file,
          maxBytes: MediaSizeLimits.avatarMaxImageBytes,
          mediaLabel: 'cover photo',
        );
        if (sizeError != null) {
          state = state.copyWith(error: sizeError);
          return;
        }
        setImageFile(file);
      }
    } catch (e) {
      state = state.copyWith(
        error: 'Failed to pick image: $e',
      );
    }
  }

  /// Set title
  void setTitle(String title) {
    state = state.copyWith(
      title: title.isEmpty ? null : title,
    );
  }

  /// Select frame
  void selectFrame(CoverFrame frame) {
    state = state.copyWith(
      selectedFrame: frame,
    );
  }

  /// Set text position
  void setTextPosition(TextPosition position) {
    state = state.copyWith(
      textPosition: position,
    );
  }

  /// Set text style
  void setTextStyle(TextStyleOption style) {
    state = state.copyWith(
      textStyle: style,
    );
  }

  /// Set aspect ratio
  void setAspectRatio(CoverAspectRatio ratio) {
    state = state.copyWith(
      aspectRatio: ratio,
    );
  }

  /// Set grid preview
  void setGridPreview(List<ProfileGridItem> items) {
    state = state.copyWith(
      gridPreview: items,
    );
  }

  /// Update grid item
  void updateGridItem(int index, ProfileGridItem item) {
    final newGrid = List<ProfileGridItem>.from(state.gridPreview);
    if (index >= 0 && index < newGrid.length) {
      newGrid[index] = item;
      state = state.copyWith(
        gridPreview: newGrid,
      );
    }
  }

  /// Toggle grid item selection
  void toggleGridSelection(int index) {
    final newGrid = List<ProfileGridItem>.from(state.gridPreview);
    if (index >= 0 && index < newGrid.length) {
      newGrid[index] = newGrid[index].copyWith(
        isSelected: !newGrid[index].isSelected,
      );
      state = state.copyWith(
        gridPreview: newGrid,
      );
    }
  }

  /// Save cover
  Future<void> saveCover() async {
    if (!state.canSave) {
      state = state.copyWith(
        error: 'Please select an image first',
      );
      return;
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null || uid.isEmpty) {
        throw StateError('Sign in to update your cover photo.');
      }

      var coverUrl = state.imageUrl;
      if (coverUrl != null &&
          coverUrl.isNotEmpty &&
          !coverUrl.startsWith('http')) {
        final file = File(coverUrl);
        if (await file.exists()) {
          final result = await MediaStorageService().uploadImageFile(
            file,
            folder: 'covers/$uid',
            fileName: 'cover_${DateTime.now().millisecondsSinceEpoch}.jpg',
            maxBytes: MediaSizeLimits.avatarMaxImageBytes,
          );
          coverUrl = result.url;
        }
      }

      if (coverUrl != null && coverUrl.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection(AppConstants.usersCollection)
            .doc(uid)
            .update({'coverUrl': coverUrl});
      }

      state = state.copyWith(
        imageUrl: coverUrl,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to save cover: $e',
      );
    }
  }

  /// Remove cover
  void removeCover() {
    state = state.copyWith(
      imageUrl: null,
      title: null,
      selectedFrame: CoverFrame.frame1,
      textPosition: TextPosition.bottom,
      textStyle: TextStyleOption.classic,
      aspectRatio: CoverAspectRatio.ratio1_1,
    );
  }

  /// Reset to default
  void reset() {
    state = CoverEditorState.initial;
  }

  /// Get current state
  CoverEditorState get currentState => state;

  /// Get image URL
  String? get imageUrl => state.imageUrl;

  /// Get title
  String? get title => state.title;

  /// Get selected frame
  CoverFrame get selectedFrame => state.selectedFrame;

  /// Get text position
  TextPosition get textPosition => state.textPosition;

  /// Get text style
  TextStyleOption get textStyle => state.textStyle;

  /// Get aspect ratio
  CoverAspectRatio get aspectRatio => state.aspectRatio;

  /// Check if has image
  bool get hasImage => state.imageUrl != null;

  /// Check if is loading
  bool get isLoading => state.isLoading;

  /// Get error
  String? get error => state.error;

  /// Get grid items
  List<ProfileGridItem> get gridItems => state.gridItems;

  /// Check if can save
  bool get canSave => state.canSave;

  /// Get text alignment based on position
  Alignment get textAlignment => state.textPosition.alignment;

  /// Get text style based on selected style
  TextStyle get textStyleValue => state.textStyle.style;
}

/// Provider for image picker
final imagePickerProvider = Provider<ImagePicker>((ref) {
  return ImagePicker();
});
