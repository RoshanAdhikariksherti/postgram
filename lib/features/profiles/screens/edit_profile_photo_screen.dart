import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/core/design_system/icons.dart';
import 'package:postgram/core/design_system/typography.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// EDIT PROFILE PHOTO SCREEN
/// ============================================================================
///
/// Screen for editing/cropping profile photo with gallery/camera options.
///
/// ============================================================================

class EditProfilePhotoScreen extends ConsumerStatefulWidget {
  const EditProfilePhotoScreen({super.key, this.currentPhotoUrl});

  final String? currentPhotoUrl;

  @override
  ConsumerState<EditProfilePhotoScreen> createState() =>
      _EditProfilePhotoScreenState();
}

class _EditProfilePhotoScreenState
    extends ConsumerState<EditProfilePhotoScreen> {
  File? _selectedImage;
  String? _imageUrl;
  bool _saving = false;
  double _scale = 1.0;
  double _previousScale = 1.0;
  Offset _offset = Offset.zero;
  Offset _previousOffset = Offset.zero;

  final double _minScale = 1.0;
  final double _maxScale = 4.0;

  @override
  void initState() {
    super.initState();
    _imageUrl = widget.currentPhotoUrl;
  }

  Future<void> _pickFromGallery() async {
    try {
      final pickedFile = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 90,
      );

      if (pickedFile != null && mounted) {
        if (rejectOversizedMedia(
          context,
          pickedFile,
          maxBytes: MediaSizeLimits.avatarMaxImageBytes,
          mediaLabel: 'photo',
        )) {
          return;
        }
        setState(() {
          _selectedImage = File(pickedFile.path);
          _scale = 1.0;
          _offset = Offset.zero;
        });
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to pick image: ${e.message}'),
          backgroundColor: context.palette.negative,
        ),
      );
    }
  }

  Future<void> _takePhoto() async {
    try {
      final pickedFile = await ImagePicker().pickImage(
        source: ImageSource.camera,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 90,
        preferredCameraDevice: CameraDevice.front,
      );

      if (pickedFile != null && mounted) {
        if (rejectOversizedMedia(
          context,
          pickedFile,
          maxBytes: MediaSizeLimits.avatarMaxImageBytes,
          mediaLabel: 'photo',
        )) {
          return;
        }
        setState(() {
          _selectedImage = File(pickedFile.path);
          _scale = 1.0;
          _offset = Offset.zero;
        });
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to capture image: ${e.message}'),
          backgroundColor: context.palette.negative,
        ),
      );
    }
  }

  void _removeCurrentPhoto() {
    setState(() {
      _selectedImage = null;
      _imageUrl = null;
      _scale = 1.0;
      _offset = Offset.zero;
    });
  }

  Future<void> _savePhoto() async {
    if (_saving) return;
    final profileRepo = ref.read(profileRepositoryProvider);
    final uid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    if (uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Sign in to update your photo.'),
          backgroundColor: context.palette.negative,
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      String? newPhotoUrl;
      if (_selectedImage != null) {
        newPhotoUrl = await profileRepo.uploadImage(
          uid: uid,
          imageFile: _selectedImage!,
          path: 'profile_photos',
        );
      } else if (_imageUrl == null) {
        newPhotoUrl = ''; // cleared
      } else {
        newPhotoUrl = _imageUrl; // unchanged
      }

      final current = await profileRepo.getUserProfile(uid);
      if (current != null) {
        await profileRepo.updateProfile(
          current.copyWith(photoUrl: newPhotoUrl),
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Profile photo saved!'),
            backgroundColor: context.palette.positive,
          ),
        );
        context.pop();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not save photo. Try again.'),
            backgroundColor: context.palette.negative,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = _selectedImage != null || _imageUrl != null;

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(PostgramSpacing.space2),
            decoration: BoxDecoration(
              color: context.palette.brandSoft,
              borderRadius: BorderRadius.circular(PostgramSpacing.space3),
            ),
            child: Icon(
              Icons.arrow_back_rounded,
              size: PostgramIcons.md,
              color: context.palette.brand,
            ),
          ),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Edit Profile Photo',
          style: PostgramTypography.heading2Style(
            context,
            color: context.palette.textPrimary,
          ),
        ),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: hasImage ? _savePhoto : null,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                horizontal: PostgramSpacing.space4,
              ),
            ),
            child: Text(
              'Done',
              style: PostgramTypography.labelStyle(
                context,
                color: hasImage
                    ? context.palette.brand
                    : context.palette.textMuted,
              ).copyWith(fontWeight: PostgramTypography.weightBold),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Photo Editor Area
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: PostgramSpacing.screenPaddingHorizontal,
                  vertical: PostgramSpacing.space4,
                ),
                child: Center(child: _buildPhotoEditor(context)),
              ),
            ),

            // Instruction text
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PostgramSpacing.screenPaddingHorizontal,
              ),
              child: Text(
                'Pinch to zoom and drag to reposition',
                style: PostgramTypography.captionStyle(
                  context,
                  color: context.palette.textMuted,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: PostgramSpacing.space4),

            // Zoom controls
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PostgramSpacing.screenPaddingHorizontal,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Zoom out
                  IconButton(
                    icon: Container(
                      padding: const EdgeInsets.all(PostgramSpacing.space2),
                      decoration: BoxDecoration(
                        color: context.palette.brandSoft,
                        borderRadius: BorderRadius.circular(
                          PostgramSpacing.space3,
                        ),
                      ),
                      child: Icon(
                        Icons.zoom_out_rounded,
                        size: PostgramIcons.md,
                        color: context.palette.brand,
                      ),
                    ),
                    onPressed: () {
                      setState(() {
                        _scale = (_scale - 0.2).clamp(_minScale, _maxScale);
                      });
                    },
                  ),
                  // Zoom slider
                  Expanded(
                    child: Slider(
                      value: _scale,
                      min: _minScale,
                      max: _maxScale,
                      onChanged: (value) {
                        setState(() {
                          _scale = value;
                        });
                      },
                      activeColor: context.palette.brand,
                      inactiveColor: context.palette.border,
                      thumbColor: context.palette.brand,
                    ),
                  ),
                  // Zoom in
                  IconButton(
                    icon: Container(
                      padding: const EdgeInsets.all(PostgramSpacing.space2),
                      decoration: BoxDecoration(
                        color: context.palette.brandSoft,
                        borderRadius: BorderRadius.circular(
                          PostgramSpacing.space3,
                        ),
                      ),
                      child: Icon(
                        Icons.zoom_in_rounded,
                        size: PostgramIcons.md,
                        color: context.palette.brand,
                      ),
                    ),
                    onPressed: () {
                      setState(() {
                        _scale = (_scale + 0.2).clamp(_minScale, _maxScale);
                      });
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: PostgramSpacing.space4),

            // Action Buttons
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PostgramSpacing.screenPaddingHorizontal,
              ),
              child: Container(
                padding: const EdgeInsets.all(PostgramSpacing.space4),
                decoration: BoxDecoration(
                  color: context.palette.card,
                  borderRadius: BorderRadius.circular(PostgramSpacing.space4),
                  border: Border.all(
                    color: context.palette.border,
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildActionButton(
                      context,
                      icon: Icons.image_rounded,
                      label: 'Choose from Gallery',
                      subtitle: 'Select a new photo from your device',
                      onTap: _pickFromGallery,
                    ),
                    Container(
                      width: 1,
                      height: 60,
                      color: context.palette.border,
                    ),
                    _buildActionButton(
                      context,
                      icon: Icons.camera_alt_rounded,
                      label: 'Take Photo',
                      subtitle: 'Use your camera to take a new photo',
                      onTap: _takePhoto,
                    ),
                    Container(
                      width: 1,
                      height: 60,
                      color: context.palette.border,
                    ),
                    _buildActionButton(
                      context,
                      icon: Icons.remove_circle_outline_rounded,
                      label: 'Remove Current profile Photo',
                      subtitle: 'Remove your current profile photo',
                      onTap: _removeCurrentPhoto,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: PostgramSpacing.space2),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoEditor(BuildContext context) {
    final hasImage = _selectedImage != null || _imageUrl != null;

    return GestureDetector(
      onScaleStart: (details) {
        _previousScale = _scale;
        _previousOffset = _offset;
      },
      onScaleUpdate: (details) {
        setState(() {
          _scale = (_previousScale * details.scale).clamp(_minScale, _maxScale);
          _offset = _previousOffset + details.focalPointDelta;
        });
      },
      child: Container(
        width: 280,
        height: 280,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: context.palette.elevated,
          border: Border.all(color: context.palette.brand, width: 2),
        ),
        child: hasImage
            ? ClipOval(
                child: Transform.scale(
                  scale: _scale,
                  child: Transform.translate(
                    offset: _offset,
                    child: _buildImageWidget(),
                  ),
                ),
              )
            : Center(
                child: Icon(
                  Icons.person_rounded,
                  size: 64,
                  color: context.palette.textMuted,
                ),
              ),
      ),
    );
  }

  Widget _buildImageWidget() {
    if (_selectedImage != null) {
      return Image.file(
        _selectedImage!,
        fit: BoxFit.cover,
        width: 280,
        height: 280,
      );
    }
    if (_imageUrl != null) {
      return CachedNetworkImage(
        imageUrl: _imageUrl!,
        fit: BoxFit.cover,
        width: 280,
        height: 280,
        memCacheWidth: 560,
        progressIndicatorBuilder: (context, url, loadingProgress) {
          return Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(
                context.palette.brand,
              ),
            ),
          );
        },
        errorWidget: (context, url, error) => Center(
          child: Icon(
            Icons.person_rounded,
            size: 64,
            color: context.palette.textMuted,
          ),
        ),
      );
    }
    return Container();
  }

  Widget _buildActionButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 80,
        padding: const EdgeInsets.symmetric(vertical: PostgramSpacing.space2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(PostgramSpacing.space2),
              decoration: BoxDecoration(
                color: context.palette.brandSoft,
                borderRadius: BorderRadius.circular(PostgramSpacing.space3),
              ),
              child: Icon(
                icon,
                size: PostgramIcons.md,
                color: context.palette.brand,
              ),
            ),
            const SizedBox(height: PostgramSpacing.space2),
            Text(
              label,
              style: PostgramTypography.labelStyle(
                context,
                color: context.palette.textPrimary,
              ).copyWith(fontWeight: PostgramTypography.weightBold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
            Text(
              subtitle,
              style: PostgramTypography.captionStyle(
                context,
                color: context.palette.textMuted,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
