import 'dart:io' show File;
import 'dart:typed_data' show Uint8List;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/widgets/custom_button.dart';
import 'package:postgram/core/widgets/custom_text_field.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/stories/repositories/stories_repository.dart';
import 'package:postgram/features/stories/screens/story_audience_screen.dart';
import 'package:postgram/shared/models/story_model.dart';
import 'package:postgram/shared/models/story_question_sticker.dart';
import 'package:video_player/video_player.dart';
import 'package:postgram/core/theme/design_tokens.dart';

class CreateStoryScreen extends ConsumerStatefulWidget {
  const CreateStoryScreen({
    super.key,
    this.initialMedia,
    this.initialMediaType,
  });

  /// Media already picked on the New Story screen, if any.
  final XFile? initialMedia;
  final StoryMediaType? initialMediaType;

  @override
  ConsumerState<CreateStoryScreen> createState() => _CreateStoryScreenState();
}

class _CreateStoryScreenState extends ConsumerState<CreateStoryScreen> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _captionController = TextEditingController();

  XFile? _mediaFile;
  StoryMediaType _mediaType = StoryMediaType.image;
  bool _isPicking = false;
  bool _isLoading = false;
  double? _uploadProgress;
  String _uploadStatus = 'Uploading media...';
  String? _pickerError;
  String? _previewError;
  String? _uploadError;
  String _storyAudience = 'everyone';
  bool _saveToArchive = true;
  StoryQuestionSticker? _questionSticker;

  bool get _canPublish =>
      _mediaFile != null && _previewError == null && !_isPicking && !_isLoading;

  @override
  void initState() {
    super.initState();
    _mediaFile = widget.initialMedia;
    if (widget.initialMediaType != null) {
      _mediaType = widget.initialMediaType!;
    }
    _loadStoryAudience();
    _loadArchivePreference();
  }

  Future<void> _loadArchivePreference() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    try {
      final enabled = await ref
          .read(storiesRepositoryProvider)
          .getAutoArchivePreference(uid);
      if (mounted) setState(() => _saveToArchive = enabled);
    } catch (_) {
      // Default to archiving when the preference cannot be read.
    }
  }

  Future<void> _toggleSaveToArchive(bool value) async {
    setState(() => _saveToArchive = value);
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    try {
      // Persist so future stories (and the expiry sweep) honour the choice.
      await ref
          .read(storiesRepositoryProvider)
          .setAutoArchivePreference(uid, value);
    } catch (_) {
      // The per-story flag still applies to this upload.
    }
  }

  Future<void> _loadStoryAudience() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    try {
      final audience =
          await ref.read(storiesRepositoryProvider).getPreferredAudience(uid);
      if (mounted) setState(() => _storyAudience = audience);
    } catch (_) {
      // Publishing can continue with the default Everyone selection.
    }
  }

  Future<void> _chooseAudience() async {
    final current = StoryAudience.values
            .where((value) => value.name == _storyAudience)
            .firstOrNull ??
        StoryAudience.everyone;
    final selected =
        await context.push<StoryAudience>('/stories/audience', extra: current);
    if (mounted && selected != null) {
      setState(() => _storyAudience = selected.name);
      await _loadStoryAudience();
    }
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _chooseMediaType() async {
    if (_isPicking || _isLoading) return;

    final mediaType = await showModalBottomSheet<StoryMediaType>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Photo'),
              subtitle: const Text('Choose an image from your device'),
              onTap: () => Navigator.of(sheetContext).pop(StoryMediaType.image),
            ),
            ListTile(
              leading: const Icon(Icons.video_library_outlined),
              title: const Text('Video'),
              subtitle: const Text('Choose a video from your device'),
              onTap: () => Navigator.of(sheetContext).pop(StoryMediaType.video),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Text(
                kIsWeb
                    ? 'Web preview and playback depend on your browser. '
                        'JPG, PNG, WebP, GIF, and H.264 MP4 videos are the '
                        'most compatible choices.'
                    : 'Video format support varies by device. If a preview '
                        'cannot play, choose another video before publishing.',
                style: Theme.of(sheetContext).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );

    if (!mounted || mediaType == null) return;
    await _pickMedia(mediaType);
  }

  Future<void> _pickMedia(StoryMediaType mediaType) async {
    setState(() {
      _isPicking = true;
      _pickerError = null;
      _previewError = null;
      _uploadError = null;
    });

    try {
      final XFile? picked = mediaType == StoryMediaType.video
          ? await _picker.pickVideo(source: ImageSource.gallery)
          : await _picker.pickImage(source: ImageSource.gallery);

      if (picked == null) return;
      final validationError = _validatePickedMedia(picked, mediaType);
      if (validationError != null) {
        setState(() => _pickerError = validationError);
        return;
      }

      XFile finalPicked = picked;
      if (!kIsWeb && picked.path.isNotEmpty) {
        const compression = MediaCompressionService();
        if (mediaType == StoryMediaType.video) {
          final compressed = await compression.compressVideoFile(
            File(picked.path),
            fileName: picked.name,
          );
          finalPicked = XFile(compressed.tempFilePath ?? picked.path);
        } else {
          final compressed = await compression.compressImageFile(
            File(picked.path),
            fileName: picked.name,
            writeTempFile: true,
          );
          finalPicked = XFile(compressed.tempFilePath ?? picked.path);
        }
      }
      if (!mounted) return;

      setState(() {
        _mediaFile = finalPicked;
        _mediaType = mediaType;
        _uploadProgress = null;
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      final permissionDenied = error.code == 'photo_access_denied' ||
          error.code == 'video_access_denied' ||
          error.code == 'access_denied';
      setState(() {
        _pickerError = permissionDenied
            ? 'Media access was denied. Allow photo/video access in your '
                'device or browser settings and try again.'
            : kIsWeb
                ? 'Your browser could not open the media picker. Try a current '
                    'browser and make sure a photo or video file is available.'
                : 'The media picker could not open. Check app permissions and try '
                    'again.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _pickerError = kIsWeb
            ? 'The selected file could not be read by this browser.'
            : 'The selected file could not be read. Please choose another one.';
      });
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  String? _validatePickedMedia(XFile file, StoryMediaType mediaType) {
    final isVideo = mediaType == StoryMediaType.video;
    final sizeError = MediaSizeGuard.checkFile(
      file,
      maxBytes: isVideo
          ? MediaSizeLimits.storyMaxVideoBytes
          : MediaSizeLimits.postMaxImageBytes,
      mediaLabel: isVideo ? 'video' : 'photo',
    );
    if (sizeError != null) return sizeError;

    final mimeType = file.mimeType?.trim().toLowerCase();
    final extension = _fileExtension(file);

    if (mimeType != null &&
        mimeType.isNotEmpty &&
        mimeType != 'application/octet-stream') {
      final matches = isVideo
          ? mimeType.startsWith('video/')
          : mimeType.startsWith('image/');
      if (!matches) {
        return isVideo
            ? 'That file is not a video. Choose a video file.'
            : 'That file is not an image. Choose a photo file.';
      }
    }

    if (extension != null) {
      final supportedExtensions =
          isVideo ? _supportedVideoExtensions : _supportedImageExtensions;
      if (!supportedExtensions.contains(extension)) {
        return isVideo
            ? 'This video format is not supported. Choose an MP4, WebM, MOV, '
                'or another video supported by your device.'
            : 'This image format is not supported. Choose a JPG, PNG, WebP, '
                'GIF, HEIC, or another image supported by your device.';
      }
    }

    if (kIsWeb && !isVideo) {
      final webMimeSupported = mimeType == null ||
          mimeType.isEmpty ||
          _webImageMimeTypes.contains(mimeType);
      final webExtensionSupported =
          extension == null || _webImageExtensions.contains(extension);
      if (!webMimeSupported || !webExtensionSupported) {
        return 'This browser cannot preview that image format. Choose a JPG, '
            'PNG, WebP, or GIF image.';
      }
    }

    return null;
  }

  String? _fileExtension(XFile file) {
    final candidates = <String>[file.name, file.path];
    for (final candidate in candidates) {
      final normalized = candidate.split(RegExp(r'[?#]')).first.trim();
      final dotIndex = normalized.lastIndexOf('.');
      if (dotIndex < 0 || dotIndex == normalized.length - 1) continue;
      final extension = normalized.substring(dotIndex + 1).toLowerCase();
      if (RegExp(r'^[a-z0-9]{1,10}$').hasMatch(extension)) return extension;
    }
    return null;
  }

  void _clearMedia() {
    if (_isLoading || _isPicking) return;
    setState(() {
      _mediaFile = null;
      _mediaType = StoryMediaType.image;
      _previewError = null;
      _pickerError = null;
      _uploadError = null;
      _uploadProgress = null;
      _questionSticker = null;
    });
  }

  Future<void> _editQuestionSticker() async {
    final mediaFile = _mediaFile;
    if (mediaFile == null || _isLoading || _isPicking) return;
    final sticker = await context.push<StoryQuestionSticker>(
      '/stories/question-sticker',
      extra: mediaFile,
    );
    if (mounted && sticker != null) {
      setState(() => _questionSticker = sticker);
    }
  }

  void _handlePreviewError(String message) {
    if (!mounted) return;
    setState(() => _previewError = message);
  }

  Future<void> _uploadStory() async {
    final mediaFile = _mediaFile;
    if (mediaFile == null || !_canPublish) return;

    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to publish a story.')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _uploadError = null;
      _uploadProgress = 0;
      _uploadStatus = 'Uploading media...';
    });

    try {
      final storiesRepository = ref.read(storiesRepositoryProvider);
      final allowedViewerUids = _storyAudience == 'custom'
          ? await storiesRepository.getPreferredAudienceUids(user.uid)
          : <String>[];
      await storiesRepository.uploadStory(
        authorUid: user.uid,
        authorUsername: user.email?.split('@').first ?? 'user',
        authorDisplayName: user.displayName ?? 'User',
        authorPhotoUrl: user.photoURL,
        mediaFile: mediaFile,
        mediaType: _mediaType,
        caption: _captionController.text.trim(),
        audience: _storyAudience,
        allowedViewerUids: allowedViewerUids,
        questionSticker: _questionSticker,
        saveToArchive: _saveToArchive,
        onUploadProgress: (progress) {
          if (!mounted) return;
          setState(() {
            _uploadProgress = progress;
            if (progress != null && progress >= 1) {
              _uploadStatus = 'Saving story...';
            }
          });
        },
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Story published.')),
      );
      context.go('/home');
    } on StoryUploadException catch (error) {
      if (mounted) setState(() => _uploadError = error.message);
    } catch (_) {
      if (mounted) {
        setState(() {
          _uploadError = 'The story could not be published. Please try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mediaFile = _mediaFile;

    return Scaffold(
      appBar: AppBar(title: AppBarTitleWithLogo(child: const Text('Create Story (24h Expiration)'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            GestureDetector(
              onTap: _chooseMediaType,
              child: Container(
                height: 380,
                width: double.infinity,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.grey.shade900,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (mediaFile == null)
                      const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_a_photo,
                            size: 48,
                            color: Colors.white70,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'Select Photo or Video for Story',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ],
                      )
                    else if (_mediaType == StoryMediaType.video)
                      _VideoPreview(
                        key: ValueKey<String>(
                          '${_mediaType.name}:${mediaFile.path}:${mediaFile.name}',
                        ),
                        file: mediaFile,
                        onError: _handlePreviewError,
                      )
                    else
                      _ImagePreview(
                        key: ValueKey<String>(
                          '${_mediaType.name}:${mediaFile.path}:${mediaFile.name}',
                        ),
                        file: mediaFile,
                        onError: _handlePreviewError,
                      ),
                    if (mediaFile != null)
                      Positioned(
                        top: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: context.palette.textSecondary,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _mediaType == StoryMediaType.video
                                    ? Icons.videocam_outlined
                                    : Icons.photo_outlined,
                                color: Colors.white,
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _mediaType == StoryMediaType.video
                                    ? 'Video'
                                    : 'Photo',
                                style: const TextStyle(color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (_questionSticker case final sticker?)
                      Positioned(
                        left: 18,
                        right: 54,
                        top: 112,
                        child: _QuestionStickerPreview(sticker: sticker),
                      ),
                    if (mediaFile != null)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: IconButton(
                          tooltip: 'Remove selected media',
                          color: Colors.white,
                          icon: const Icon(Icons.close_rounded),
                          onPressed: _clearMedia,
                        ),
                      ),
                    if (_isPicking)
                      ColoredBox(
                        color: context.palette.textSecondary,
                        child: const Center(child: CircularProgressIndicator()),
                      ),
                  ],
                ),
              ),
            ),
            if (_pickerError != null) _InlineError(message: _pickerError!),
            if (_previewError != null) _InlineError(message: _previewError!),
            const SizedBox(height: 24),
            CustomTextField(
              controller: _captionController,
              hintText: 'Add a caption...',
              prefixIcon: Icons.text_fields,
            ),
            if (mediaFile != null) ...[
              const SizedBox(height: 10),
              Card(
                child: ListTile(
                  leading: Icon(
                    Icons.question_answer_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(_questionSticker == null
                      ? 'Add a question sticker'
                      : 'Edit question sticker'),
                  subtitle: Text(_questionSticker?.prompt ??
                      'Let viewers send a private response'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _editQuestionSticker,
                ),
              ),
              if (_questionSticker != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _isLoading
                        ? null
                        : () => setState(() => _questionSticker = null),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Remove sticker'),
                  ),
                ),
            ],
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: const Icon(Icons.people_alt_outlined),
                title: const Text('Story audience'),
                subtitle: Text(_audienceLabel(_storyAudience)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _isLoading ? null : _chooseAudience,
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: SwitchListTile(
                secondary: const Icon(Icons.archive_outlined),
                title: const Text('Save to archive'),
                subtitle: Text(
                  _saveToArchive
                      ? 'Keep this story in your archive after it expires.'
                      : 'Delete this story when it expires (not archived).',
                ),
                value: _saveToArchive,
                onChanged: _isLoading ? null : _toggleSaveToArchive,
              ),
            ),
            if (_isLoading) ...[
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(child: Text(_uploadStatus)),
                  if (_uploadProgress != null)
                    Text('${(_uploadProgress! * 100).round()}%'),
                ],
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: _uploadProgress,
                color: Theme.of(context).colorScheme.primary,
              ),
            ],
            if (_uploadError != null) _InlineError(message: _uploadError!),
            const SizedBox(height: 24),
            CustomButton(
              text: 'Publish Story',
              isLoading: _isLoading,
              onPressed: _canPublish ? _uploadStory : null,
            ),
          ],
        ),
      ),
    );
  }

  String _audienceLabel(String value) => switch (value) {
        'followers' => 'Followers',
        'closeFriends' => 'Close Friends',
        'custom' => 'Custom Audience',
        _ => 'Everyone',
      };
}

class _QuestionStickerPreview extends StatelessWidget {
  const _QuestionStickerPreview({required this.sticker});

  final StoryQuestionSticker sticker;

  @override
  Widget build(BuildContext context) {
    final radius = switch (sticker.shape) {
      1 => 80.0,
      2 => 40.0,
      3 => 22.0,
      _ => 18.0,
    };
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: sticker.backgroundColorValue.withValues(
            alpha: sticker.style == 3 ? .58 : .9,
          ),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: Colors.white.withValues(alpha: .45)),
          boxShadow: const [
            BoxShadow(
                color: Colors.black38, blurRadius: 12, offset: Offset(0, 5)),
          ],
        ),
        child: Text(
          sticker.prompt,
          textAlign: sticker.textAlign,
          style: TextStyle(
            color: sticker.textColorValue,
            fontWeight: FontWeight.w800,
            fontSize: 18,
            shadows: [
              Shadow(color: Colors.black.withValues(alpha: .25), blurRadius: 6),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImagePreview extends StatelessWidget {
  const _ImagePreview({
    super.key,
    required this.file,
    required this.onError,
  });

  final XFile file;
  final ValueChanged<String> onError;

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return FutureBuilder<Uint8List>(
        future: file.readAsBytes(),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final bytes = snapshot.data;
          if (snapshot.hasError || bytes == null || bytes.isEmpty) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              onError(
                'This image could not be previewed. Choose a JPG, PNG, WebP, '
                'or GIF image supported by your browser.',
              );
            });
            return const _PreviewError(
              message: 'Image preview unavailable',
            );
          }
          return Image.memory(bytes, fit: BoxFit.cover);
        },
      );
    }

    return Image.file(
      File(file.path),
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          onError(
            'This image could not be previewed. Choose another image before '
            'publishing.',
          );
        });
        return const _PreviewError(message: 'Image preview unavailable');
      },
    );
  }
}

class _VideoPreview extends StatefulWidget {
  const _VideoPreview({
    super.key,
    required this.file,
    required this.onError,
  });

  final XFile file;
  final ValueChanged<String> onError;

  @override
  State<_VideoPreview> createState() => _VideoPreviewState();
}

class _VideoPreviewState extends State<_VideoPreview> {
  late final VideoPlayerController _controller;
  bool _isInitialized = false;
  bool _hasFailed = false;

  @override
  void initState() {
    super.initState();
    _controller = kIsWeb
        ? VideoPlayerController.networkUrl(Uri.parse(widget.file.path))
        : VideoPlayerController.file(File(widget.file.path));
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _controller.initialize();
      await _controller.setLooping(true);
      if (!mounted) return;
      setState(() => _isInitialized = true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _hasFailed = true);
      widget.onError(
        kIsWeb
            ? 'This browser cannot play the selected video. H.264 MP4 is the '
                'most compatible web format.'
            : 'This device cannot play the selected video. Choose another '
                'video before publishing.',
      );
    }
  }

  Future<void> _togglePlayback() async {
    if (!_isInitialized || _hasFailed) return;
    if (_controller.value.isPlaying) {
      await _controller.pause();
    } else {
      await _controller.play();
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_hasFailed) {
      return const _PreviewError(message: 'Video preview unavailable');
    }
    if (!_isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }

    return GestureDetector(
      onTap: _togglePlayback,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: _controller.value.aspectRatio > 0
                  ? _controller.value.aspectRatio
                  : 1,
              child: VideoPlayer(_controller),
            ),
          ),
          Center(
            child: IconButton(
              tooltip: _controller.value.isPlaying
                  ? 'Pause video preview'
                  : 'Play video preview',
              icon: Icon(
                _controller.value.isPlaying
                    ? Icons.pause_circle_outline
                    : Icons.play_circle_outline,
                size: 64,
                color: Colors.white70,
              ),
              onPressed: _togglePlayback,
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewError extends StatelessWidget {
  const _PreviewError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.palette.textSecondary,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.broken_image_outlined,
              color: Colors.white70,
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}

const _supportedImageExtensions = <String>{
  'jpg',
  'jpeg',
  'png',
  'webp',
  'gif',
  'heic',
  'heif',
  'bmp',
  'avif',
};

const _supportedVideoExtensions = <String>{
  'mp4',
  'm4v',
  'mov',
  'webm',
  'mkv',
  '3gp',
  'avi',
};

const _webImageExtensions = <String>{'jpg', 'jpeg', 'png', 'webp', 'gif'};

const _webImageMimeTypes = <String>{
  'image/jpeg',
  'image/png',
  'image/webp',
  'image/gif',
};
