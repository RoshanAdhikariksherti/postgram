import 'dart:io' show File;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/shared/models/story_model.dart';


/// New Story picker: lets users pick a photo or video from Gallery/Camera
/// or launch the text story editor, then forwards the selected media to
/// `/stories/create`.
class NewStoryScreen extends StatefulWidget {
  const NewStoryScreen({super.key});

  @override
  State<NewStoryScreen> createState() => _NewStoryScreenState();
}

class _NewStoryScreenState extends State<NewStoryScreen> {
  final _picker = ImagePicker();
  final List<XFile> _pickedMedia = [];
  int _selectedIndex = -1;
  bool _picking = false;

  Future<void> _pickImage(ImageSource source) async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final file = await _picker.pickImage(source: source);
      if (file != null && mounted) {
        if (rejectOversizedMedia(
          context,
          file,
          maxBytes: MediaSizeLimits.postMaxImageBytes,
          mediaLabel: 'photo',
        )) {
          return;
        }
        XFile finalFile = file;
        if (!kIsWeb && file.path.isNotEmpty) {
          final compressed = await const MediaCompressionService()
              .compressImageFile(
            File(file.path),
            fileName: file.name,
            writeTempFile: true,
          );
          finalFile = XFile(compressed.tempFilePath ?? file.path);
        }
        if (!mounted) return;
        setState(() {
          _pickedMedia.insert(0, finalFile);
          _selectedIndex = 0;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not pick image: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pickVideo(ImageSource source) async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final file = await _picker.pickVideo(source: source);
      if (file != null && mounted) {
        if (rejectOversizedMedia(
          context,
          file,
          maxBytes: MediaSizeLimits.storyMaxVideoBytes,
          mediaLabel: 'video',
        )) {
          return;
        }
        XFile finalFile = file;
        if (!kIsWeb && file.path.isNotEmpty) {
          final compressed = await const MediaCompressionService()
              .compressVideoFile(
            File(file.path),
            fileName: file.name,
          );
          finalFile = XFile(compressed.tempFilePath ?? file.path);
        }
        if (!mounted) return;
        setState(() {
          _pickedMedia.insert(0, finalFile);
          _selectedIndex = 0;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not pick video: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _continueToStory() {
    if (_selectedIndex >= 0 && _selectedIndex < _pickedMedia.length) {
      final file = _pickedMedia[_selectedIndex];
      final lower = file.path.toLowerCase();
      final isVideo = lower.endsWith('.mp4') || lower.endsWith('.mov');
      context.push('/stories/create', extra: {
        'mediaFile': file,
        'mediaType': isVideo ? StoryMediaType.video : StoryMediaType.image,
      });
    } else {
      context.push('/story/text-editor');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.surface,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 12, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => context.pop(),
                    icon: Icon(Icons.close_rounded,
                        color: context.palette.textPrimary),
                  ),
                  Flexible(
                    child: Text('New Story',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: context.palette.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 17)),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => context.push('/story/text-editor'),
                    icon: Icon(Icons.text_fields_rounded,
                        color: context.palette.brand, size: 18),
                    label: Text('Text Story',
                        style: TextStyle(
                            color: context.palette.brand, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),

            // Source Action Buttons
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed:
                          _picking ? null : () => _pickImage(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: const Text('Camera'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _picking
                          ? null
                          : () => _pickImage(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('Photo'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _picking
                          ? null
                          : () => _pickVideo(ImageSource.gallery),
                      icon: const Icon(Icons.videocam_outlined, size: 18),
                      label: const Text('Video'),
                    ),
                  ),
                ],
              ),
            ),

            if (_picking) LinearProgressIndicator(color: context.palette.brand),

            // Picked Media Grid
            Expanded(
              child: _pickedMedia.isEmpty
                  ? Center(
                      child: SingleChildScrollView(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_photo_alternate_outlined,
                                size: 48, color: context.palette.brand),
                            const SizedBox(height: 12),
                            Text(
                              'Select a photo or video to start your story',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: context.palette.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Or tap "Text Story" above to create a text-only story.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: context.palette.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 6,
                        mainAxisSpacing: 6,
                      ),
                      itemCount: _pickedMedia.length,
                      itemBuilder: (context, index) {
                        final file = _pickedMedia[index];
                        final isSelected = _selectedIndex == index;
                        final isVideo =
                            file.path.toLowerCase().endsWith('.mp4') ||
                                file.path.toLowerCase().endsWith('.mov');
                        return GestureDetector(
                          onTap: () => setState(() => _selectedIndex = index),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: isVideo || kIsWeb
                                    ? Container(
                                        color: context.palette.brandSoft,
                                        child: Icon(
                                          isVideo
                                              ? Icons.videocam_rounded
                                              : Icons.image_rounded,
                                          color: context.palette.brand,
                                          size: 32,
                                        ),
                                      )
                                    : Image.file(
                                        File(file.path),
                                        fit: BoxFit.cover,
                                      ),
                              ),
                              Positioned(
                                top: 6,
                                right: 6,
                                child: CircleAvatar(
                                  radius: 11,
                                  backgroundColor:
                                      isSelected ? context.palette.brand : Colors.black45,
                                  child: isSelected
                                      ? const Icon(Icons.check,
                                          color: Colors.white, size: 14)
                                      : null,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),

            // Bottom action bar
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              decoration: BoxDecoration(
                color: context.palette.surface,
                border:
                    Border(top: BorderSide(color: context.palette.border)),
              ),
              child: Row(
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: context.palette.brandSoft,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                          _selectedIndex >= 0 ? '1 selected' : '0 selected',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: context.palette.brand,
                              fontSize: 12,
                              fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const Spacer(),
                  Flexible(
                    child: ElevatedButton(
                      onPressed: _selectedIndex < 0 ? null : _continueToStory,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.palette.brand,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: context.palette.brandContainer,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 13),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Add to Story',
                            style: TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 13.5)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
