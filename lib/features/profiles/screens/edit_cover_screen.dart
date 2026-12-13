import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';


class EditCoverScreen extends ConsumerStatefulWidget {
  final String? currentCoverUrl;

  const EditCoverScreen({super.key, this.currentCoverUrl});

  @override
  ConsumerState<EditCoverScreen> createState() => _EditCoverScreenState();
}

class _EditCoverScreenState extends ConsumerState<EditCoverScreen> {
  final ImagePicker _imagePicker = ImagePicker();
  Uint8List? _pickedCoverBytes;
  String? _pickedCoverMimeType;
  int _selectedFrameIndex = -1;
  String? _existingCoverUrl;
  bool _usingCurrentCover = true;
  bool _isSavingCover = false;
  bool _isRemovingCover = false;

  final List<String> _frames = [
    'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?w=500',
    'https://images.unsplash.com/photo-1519046904884-53103b34b206?w=500',
    'https://images.unsplash.com/photo-1500382017468-9049fed747ef?w=500',
    'https://images.unsplash.com/photo-1470071459604-3b5ec3a7fe05?w=500',
    'https://images.unsplash.com/photo-1447752875215-b2761acb3c5d?w=500',
    'https://images.unsplash.com/photo-1518495973542-4542c06a5843?w=500',
  ];

  @override
  void initState() {
    super.initState();
    _existingCoverUrl = widget.currentCoverUrl;
    if (_existingCoverUrl == null || _existingCoverUrl!.isEmpty) {
      _loadExistingCover();
    }
  }

  Future<void> _loadExistingCover() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null || uid.isEmpty) return;
    try {
      final profile =
          await ref.read(profileRepositoryProvider).getUserProfile(uid);
      if (mounted && _existingCoverUrl == null) {
        setState(() => _existingCoverUrl = profile?.coverUrl);
      }
    } catch (_) {
      // Existing cover is optional; keep the empty preview if it cannot load.
    }
  }

  ImageProvider? get _coverImageProvider {
    final bytes = _pickedCoverBytes;
    if (bytes != null) return MemoryImage(bytes);
    final currentUrl = _existingCoverUrl;
    if (_usingCurrentCover && currentUrl != null && currentUrl.isNotEmpty) {
      return NetworkImage(currentUrl);
    }
    if (_selectedFrameIndex >= 0) {
      return NetworkImage(_frames[_selectedFrameIndex]);
    }
    return null;
  }

  Future<void> _pickCover(ImageSource source) async {
    if (source == ImageSource.camera && kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Camera capture is unavailable on web. Choose a photo from your device.'),
        ),
      );
      return;
    }
    try {
      final file = await _imagePicker.pickImage(
        source: source,
        imageQuality: 90,
        maxWidth: 2560,
        maxHeight: 2560,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) throw StateError('The selected image is empty.');
      if (!mounted) return;
      setState(() {
        _pickedCoverBytes = bytes;
        _pickedCoverMimeType = file.mimeType;
        _usingCurrentCover = false;
        _selectedFrameIndex = -1;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load that photo: $error')),
      );
    }
  }

  Future<void> _saveCover() async {
    if (_isSavingCover || _isRemovingCover) return;
    final profileRepo = ref.read(profileRepositoryProvider);
    final uid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    if (uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sign in to save your cover.')));
      return;
    }
    setState(() => _isSavingCover = true);
    try {
      final current = await profileRepo.getUserProfile(uid);
      if (!mounted) return;
      if (current == null) throw StateError('Your profile could not be found.');
      var coverUrl = _existingCoverUrl;
      if (!_usingCurrentCover && _pickedCoverBytes == null) {
        if (_selectedFrameIndex < 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Choose a photo or cover frame first.')),
          );
          return;
        }
        coverUrl = _frames[_selectedFrameIndex];
      }
      final imageBytes = _pickedCoverBytes;
      if (imageBytes != null) {
        final extension = _pickedCoverMimeType?.split('/').last ?? 'jpg';
        final result = await MediaStorageService().uploadImageBytes(
          imageBytes,
          folder: 'covers/$uid',
          fileName: 'cover_${DateTime.now().millisecondsSinceEpoch}.$extension',
          contentType: _pickedCoverMimeType ?? 'image/jpeg',
        );
        coverUrl = result.url;
        if (!mounted) return;
      }
      if (coverUrl == null || coverUrl.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose a photo or cover frame first.')),
        );
        return;
      }
      await profileRepo.updateProfile(current.copyWith(coverUrl: coverUrl));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Cover saved to your profile.')));
        context.pop();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not save cover.')));
      }
    } finally {
      if (mounted) setState(() => _isSavingCover = false);
    }
  }

  Future<void> _removeCover() async {
    if (_isSavingCover || _isRemovingCover) return;
    final shouldRemove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove cover photo?'),
        content: Text('Your profile will no longer show a cover photo.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('Remove'),
          ),
        ],
      ),
    );
    if (shouldRemove != true || !mounted) return;
    final uid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    if (uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to remove your cover.')),
      );
      return;
    }
    setState(() => _isRemovingCover = true);
    try {
      await ref.read(profileRepositoryProvider).removeProfileCover(uid);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cover removed from your profile.')),
      );
      context.pop();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not remove the cover.')),
      );
    } finally {
      if (mounted) setState(() => _isRemovingCover = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.chevron_left, color: context.palette.textPrimary, size: 28),
          onPressed: () => context.pop(),
        ),
        title: AppBarTitleWithLogo(child: Text(
          'Edit Cover',
          style: TextStyle(
            color: context.palette.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        )),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16, top: 10, bottom: 10),
            child: ElevatedButton(
              onPressed: _isSavingCover || _isRemovingCover ? null : _saveCover,
              style: ElevatedButton.styleFrom(
                backgroundColor: context.palette.brand,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              child: _isSavingCover
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      'Save',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Main Cover Preview with Dashed Crop Rectangle
            Container(
              height: 260,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                image: _coverImageProvider == null
                    ? null
                    : DecorationImage(
                        image: _coverImageProvider!, fit: BoxFit.cover),
              ),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: Colors.black.withValues(alpha: 0.2),
                ),
                child: Center(
                  child: _coverImageProvider == null
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.image_outlined,
                                color: context.palette.textPrimary, size: 34),
                            SizedBox(height: 8),
                            Text('Choose a cover photo',
                                style: TextStyle(color: context.palette.textPrimary)),
                          ],
                        )
                      : Container(
                          width: 210,
                          height: 210,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.85),
                              width: 1.5,
                              style: BorderStyle.solid,
                            ),
                          ),
                        ),
                ),
              ),
            ),

            SizedBox(height: 20),

            // Section Header: Cover Frame
            Text(
              'Cover Frame',
              style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 10),

            // Horizontal Frame Selector Carousel
            SizedBox(
              height: 70,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _frames.length,
                separatorBuilder: (_, __) => SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final isSelected =
                      !_usingCurrentCover && _selectedFrameIndex == index;
                  return GestureDetector(
                    onTap: () => setState(() {
                      _selectedFrameIndex = index;
                      _pickedCoverBytes = null;
                      _pickedCoverMimeType = null;
                      _usingCurrentCover = false;
                    }),
                    child: Container(
                      width: 70,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color:
                              isSelected ? context.palette.brand : Colors.transparent,
                          width: 2.5,
                        ),
                        image: DecorationImage(
                          image: NetworkImage(_frames[index]),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            SizedBox(height: 14),

            // Drag hint
            Center(
              child: Text(
                'Preview of how the cover will appear on your profile',
                style: TextStyle(
                  color: context.palette.textMuted,
                  fontSize: 11.5,
                ),
              ),
            ),

            SizedBox(height: 14),

            // Choose from Gallery (primary button)
            Container(
              width: double.infinity,
              height: 48,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _pickCover(ImageSource.gallery),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.image_outlined,
                            color: Colors.white, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Choose from Gallery',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(width: 6),
                        Icon(Icons.chevron_right,
                            color: Colors.white, size: 18),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            SizedBox(height: 10),

            // Take Photo
            Container(
              width: double.infinity,
              height: 48,
              decoration: BoxDecoration(
                color: context.palette.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.palette.border),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _pickCover(ImageSource.camera),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.camera_alt_outlined,
                            color: Color(0xFF8B5CF6), size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Take Photo',
                          style: TextStyle(
                            color: context.palette.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(width: 6),
                        Icon(Icons.chevron_right,
                            color: context.palette.textMuted, size: 18),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            SizedBox(height: 10),

            // Remove Cover (red text)
            Container(
              width: double.infinity,
              height: 48,
              decoration: BoxDecoration(
                color: context.palette.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.palette.border),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _removeCover,
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.remove_circle_outline,
                            color: Color(0xFFEF4444), size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Remove Cover',
                          style: TextStyle(
                            color: Color(0xFFEF4444),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(width: 6),
                        Icon(Icons.chevron_right,
                            color: context.palette.textMuted, size: 18),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            SizedBox(height: 16),

            // Tip section
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF8B5CF6).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline,
                      color: Color(0xFF8B5CF6), size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tip: Choose a photo that represents you. This will be visible on your profile to others.',
                      style: TextStyle(
                        color: context.palette.textMuted,
                        fontSize: 11.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
