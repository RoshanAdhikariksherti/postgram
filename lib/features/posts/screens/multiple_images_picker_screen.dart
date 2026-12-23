import 'dart:io';

import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Multiple Images Picker & Reordering Screen — real device gallery
/// selection through [ImagePicker], with preview, reorder and crop/edit entry.
class MultipleImagesPickerScreen extends StatefulWidget {
  const MultipleImagesPickerScreen({super.key});

  @override
  State<MultipleImagesPickerScreen> createState() =>
      _MultipleImagesPickerScreenState();
}

class _MultipleImagesPickerScreenState
    extends State<MultipleImagesPickerScreen> {
  final ImagePicker _picker = ImagePicker();
  final List<XFile> _selected = [];
  int _currentPreviewIndex = 0;
  bool _picking = false;

  Future<void> _pickFromGallery() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final files = await _picker.pickMultiImage();
      if (files.isNotEmpty) {
        if (!mounted) return;
        for (final file in files) {
          if (rejectOversizedMedia(
            context,
            file,
            maxBytes: MediaSizeLimits.postMaxImageBytes,
            mediaLabel: 'photo',
          )) {
            return;
          }
        }
        setState(() {
          _selected
            ..clear()
            ..addAll(files);
          _currentPreviewIndex = 0;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open the gallery.')),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pickFromCamera() async {
    try {
      final file = await _picker.pickImage(source: ImageSource.camera);
      if (file != null && mounted) {
        if (rejectOversizedMedia(
          context,
          file,
          maxBytes: MediaSizeLimits.postMaxImageBytes,
          mediaLabel: 'photo',
        )) {
          return;
        }
        setState(() {
          _selected.add(file);
          _currentPreviewIndex = _selected.length - 1;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open the camera.')),
        );
      }
    }
  }

  void _removeSelected(int index) {
    setState(() {
      _selected.removeAt(index);
      if (_currentPreviewIndex >= _selected.length) {
        _currentPreviewIndex = _selected.length - 1;
      }
      if (_currentPreviewIndex < 0) _currentPreviewIndex = 0;
    });
  }

  void _goNext() {
    if (_selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Pick at least one image first.')),
      );
      return;
    }
    context.push('/create-post', extra: {'files': _selected.map((f) => File(f.path)).toList()});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded,
              size: 20, color: context.palette.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: AppBarTitleWithLogo(child: Text(
          'Multiple Images',
          style: TextStyle(
            color: context.palette.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        )),
        actions: [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Row(
              children: [
                GestureDetector(
                  onTap: _goNext,
                  child: Text(
                    'Next',
                    style: TextStyle(
                      color: context.palette.brand,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(width: 6),
                Container(
                  padding: EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: context.palette.brand,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${_selected.length}',
                    style: TextStyle(
                      color: context.palette.onBrand,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Selected Hero Image Preview with Edit & Crop buttons
          Container(
            height: 200,
            width: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: context.palette.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.palette.border),
            ),
            child: Stack(
              children: [
                // Real preview (first selected image)
                if (_selected.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.file(
                      File(_selected[_currentPreviewIndex].path),
                      width: double.infinity,
                      height: 200,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Center(
                        child: Icon(Icons.photo_library_rounded,
                            size: 64, color: context.palette.brand),
                      ),
                    ),
                  )
                else
                  Center(
                    child: Icon(Icons.photo_library_rounded,
                        size: 64, color: context.palette.brand),
                  ),
                Positioned(
                  bottom: 12,
                  left: 14,
                  child: _overlayPill(
                    icon: Icons.tune_rounded,
                    label: 'Edit',
                    onTap: () {
                      if (_selected.isNotEmpty) {
                        context.push('/editor/photo', extra: _selected.first.path);
                      } else {
                        _pickFromGallery();
                      }
                    },
                  ),
                ),
                Positioned(
                  bottom: 12,
                  right: 14,
                  child: _overlayPill(
                    icon: Icons.crop_rounded,
                    label: 'Crop',
                    onTap: () {
                      if (_selected.isEmpty) {
                        _pickFromGallery();
                      } else {
                        context.push('/editor/photo', extra: _selected.first.path);
                      }
                    },
                  ),
                ),
                if (_selected.isEmpty)
                  Positioned.fill(
                    child: GestureDetector(
                      onTap: _pickFromGallery,
                      child: Center(
                        child: Text(
                          'Tap to pick images',
                          style:
                              TextStyle(color: context.palette.textMuted, fontSize: 13),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: 12),

          // Source actions
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickFromGallery,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.palette.textPrimary,
                      side: BorderSide(color: context.palette.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: Icon(Icons.photo_library_outlined, size: 18),
                    label: Text('Gallery'),
                  ),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickFromCamera,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.palette.textPrimary,
                      side: BorderSide(color: context.palette.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: Icon(Icons.photo_camera_outlined, size: 18),
                    label: Text('Camera'),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 12),

          // 4-Column Selection Grid (real picked images)
          Expanded(
            child: _selected.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_photo_alternate_outlined,
                            size: 56, color: context.palette.brand),
                        SizedBox(height: 12),
                        Text(
                          'No images selected yet',
                          style: TextStyle(
                              color: context.palette.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Pick multiple images from your gallery',
                          style: TextStyle(
                              color: context.palette.textMuted, fontSize: 12),
                        ),
                        SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _pickFromGallery,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: context.palette.brand,
                            foregroundColor: context.palette.onBrand,
                          ),
                          icon: Icon(Icons.photo_library, size: 18),
                          label: Text('Open Gallery'),
                        ),
                      ],
                    ),
                  )
                : GridView.builder(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    gridDelegate:
                        SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: _selected.length + 1,
                    itemBuilder: (context, index) {
                      if (index == _selected.length) {
                        // Add-more tile.
                        return GestureDetector(
                          onTap: _pickFromGallery,
                          child: Container(
                            decoration: BoxDecoration(
                              color: context.palette.surface,
                              borderRadius: BorderRadius.circular(12),
                              border:
                                  Border.all(color: context.palette.border),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.add_rounded,
                                    color: context.palette.brand, size: 24),
                                SizedBox(height: 2),
                                Text('Add',
                                    style: TextStyle(
                                        color: context.palette.textSecondary,
                                        fontSize: 10)),
                              ],
                            ),
                          ),
                        );
                      }

                      final isSelected = index == _currentPreviewIndex;
                      final selectionNumber =
                          _selected.length > 1 ? index + 1 : null;

                      return GestureDetector(
                        onTap: () =>
                            setState(() => _currentPreviewIndex = index),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected
                                  ? context.palette.brand
                                  : context.palette.border,
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(11),
                                child: Image.file(
                                  File(_selected[index].path),
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Center(
                                    child: Icon(Icons.image_outlined,
                                        color: context.palette.brand, size: 28),
                                  ),
                                ),
                              ),
                              if (selectionNumber != null)
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: Container(
                                    width: 18,
                                    height: 18,
                                    decoration: BoxDecoration(
                                      color: context.palette.brand,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Center(
                                      child: Text(
                                        '$selectionNumber',
                                        style: TextStyle(
                                            color: context.palette.onBrand,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ),
                                ),
                              Positioned(
                                top: 2,
                                left: 2,
                                child: GestureDetector(
                                  onTap: () => _removeSelected(index),
                                  child: Container(
                                    padding: EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      color: context.palette.textSecondary,
                                      borderRadius:
                                          BorderRadius.circular(6),
                                    ),
                                    child: Icon(Icons.close,
                                        size: 12, color: context.palette.textPrimary),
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
      ),
    );
  }

  Widget _overlayPill({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: context.palette.scrim,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: context.palette.textPrimary),
            SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                  color: context.palette.textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
