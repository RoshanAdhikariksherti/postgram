import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/feed/providers/feed_provider.dart';
import 'package:postgram/shared/models/post_model.dart';

/// Signature of a real publish job driven by this screen.
///
/// The job receives an [onProgress] callback it should call with the overall
/// upload progress (0.0–1.0) and resolves with the published post.
typedef PublishJob = Future<PostModel> Function(
  void Function(double progress) onProgress,
);

/// Screen for tracking active post publishing.
///
/// Displays the real post media/content being published, animates upload
/// progress, and navigates to the success screen once publishing completes.
///
/// When [publishJob] is supplied (production flow from the composer), the
/// progress shown comes from the real upload events of the job. When only an
/// already-published [post] is supplied (onboarding showcase), the screen
/// animates a short confirmation before showing the success screen.
class PublishingPostScreen extends ConsumerStatefulWidget {
  final PostModel? post;
  final PublishJob? publishJob;

  const PublishingPostScreen({super.key, this.post, this.publishJob});

  @override
  ConsumerState<PublishingPostScreen> createState() =>
      _PublishingPostScreenState();
}

class _PublishingPostScreenState extends ConsumerState<PublishingPostScreen> {
  double _progress = 0;
  Timer? _timer;
  String? _error;

  List<String> get _mediaUrls => widget.post?.mediaUrls ?? const <String>[];

  bool get _hasVideo =>
      widget.post?.videoUrl != null && widget.post!.videoUrl!.trim().isNotEmpty;

  int get _totalFiles => _mediaUrls.length + (_hasVideo ? 1 : 0);

  String _formatAudience(String? audience) {
    final raw = (audience ?? 'public').trim();
    if (raw.isEmpty) return 'Public';
    return raw[0].toUpperCase() + raw.substring(1).toLowerCase();
  }

  String _extractFileName(String url, String fallback) {
    final uri = Uri.tryParse(url);
    if (uri != null && uri.pathSegments.isNotEmpty) {
      final last = uri.pathSegments.last.trim();
      if (last.isNotEmpty) return last;
    }
    return fallback;
  }

  void _onProgress(double value) {
    if (!mounted) return;
    setState(() {
      _progress = value.clamp(0.0, 1.0);
      _error = null;
    });
  }

  Future<void> _runPublishJob() async {
    try {
      final published = await widget.publishJob!(_onProgress);
      if (!mounted) return;
      // The feed lists posts with a paginated query, so it is refreshed to
      // show the new post right away.
      ref.invalidate(latestPostsProvider);
      ref.invalidate(forYouPostsProvider);
      ref.invalidate(newPostsCountProvider);
      setState(() => _progress = 1.0);
      context.go('/publish-success', extra: published);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Could not publish the post: $error');
    }
  }

  @override
  void initState() {
    super.initState();
    final job = widget.publishJob;
    if (job != null) {
      // Real publishing: progress comes from the upload events of the job.
      _runPublishJob();
    } else {
      // Showcase: the post already exists; animate a short confirmation.
      _timer = Timer.periodic(const Duration(milliseconds: 120), (t) {
        if (!mounted) return;
        setState(() {
          _progress = (_progress + 0.02).clamp(0.0, 1.0);
        });
        if (_progress >= 1.0) {
          t.cancel();
          if (mounted) {
            final post = widget.post;
            if (post != null) {
              context.go('/publish-success', extra: post);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Post published')),
              );
              context.go('/home');
            }
          }
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const purplePrimary = Color(0xFF6D28D9);
    final mediaUrls = _mediaUrls;
    final totalFiles = _totalFiles;
    final completedFiles =
        totalFiles == 0 ? 0 : (_progress * totalFiles).floor().clamp(0, totalFiles);
    final activeFileIndex =
        totalFiles == 0 ? 0 : (_progress * totalFiles).ceil().clamp(1, totalFiles);
    final contentText = widget.post?.content.trim() ?? '';
    final visibilityLabel = _formatAudience(widget.post?.audience);
    final contentTypeLabel = _hasVideo && mediaUrls.isNotEmpty
        ? '${mediaUrls.length} Photos + Video'
        : _hasVideo
            ? 'Video Post'
            : mediaUrls.isNotEmpty
                ? '${mediaUrls.length} ${mediaUrls.length == 1 ? 'Photo' : 'Photos'}'
                : 'Text Post';

    final List<({String? imageUrl, String name, IconData icon})> uploadEntries = [
      for (int i = 0; i < mediaUrls.length; i++)
        (
          imageUrl: mediaUrls[i],
          name: _extractFileName(mediaUrls[i], 'photo_${i + 1}.jpg'),
          icon: Icons.image_outlined,
        ),
      if (_hasVideo)
        (
          imageUrl: null,
          name: _extractFileName(widget.post!.videoUrl!, 'video.mp4'),
          icon: Icons.videocam_outlined,
        ),
    ];

    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back,
                        color: Color(0xFF0F172A), size: 24),
                    onPressed: () {
                      if (Navigator.of(context).canPop()) {
                        context.pop();
                      }
                    },
                  ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                                ),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Center(
                                child: Text(
                                  'P',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Postgram',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF0F172A),
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Connect • Share • Belong',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.palette.textSecondary,
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),

            // Header Title
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Publishing Your Post',
                      style: TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _error == null
                          ? 'Almost there! Your post is being uploaded.'
                          : _error!,
                      style: TextStyle(
                        color: _error == null
                            ? context.palette.textSecondary
                            : Theme.of(context).colorScheme.error,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Scrollable Content
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Main Status Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: context.palette.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFF1F5F9)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Left Main Preview
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Stack(
                              children: [
                                if (mediaUrls.isNotEmpty)
                                  Image.network(
                                    mediaUrls.first,
                                    width: 140,
                                    height: 180,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        _buildFallbackPreview(
                                      icon: Icons.image_outlined,
                                      label: 'Media Preview',
                                    ),
                                  )
                                else if (_hasVideo)
                                  _buildFallbackPreview(
                                    icon: Icons.videocam_rounded,
                                    label: 'Video Post',
                                  )
                                else
                                  _buildFallbackPreview(
                                    icon: Icons.article_outlined,
                                    label: contentText.isNotEmpty
                                        ? contentText
                                        : 'Text Post',
                                  ),
                                if (totalFiles > 0)
                                  Positioned(
                                    top: 8,
                                    right: 8,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 3),
                                      decoration: BoxDecoration(
                                        color:
                                            Colors.black.withValues(alpha: 0.6),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            _hasVideo && mediaUrls.isEmpty
                                                ? Icons.videocam_outlined
                                                : Icons.photo_library_outlined,
                                            color: Colors.white,
                                            size: 12,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '$activeFileIndex/$totalFiles',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),

                          // Right Details Column
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (mediaUrls.length > 1) ...[
                                  Row(
                                    children: mediaUrls.take(3).map((url) {
                                      return Expanded(
                                        child: Container(
                                          height: 48,
                                          margin: const EdgeInsets.symmetric(
                                              horizontal: 2),
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            color: const Color(0xFFEDE9FE),
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          child: Image.network(
                                            url,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                const Icon(
                                              Icons.image_outlined,
                                              size: 18,
                                              color: purplePrimary,
                                            ),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                  const SizedBox(height: 12),
                                ],

                                // Live percent & Uploading...
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '${(_progress * 100).toStringAsFixed(0)}%',
                                      style: const TextStyle(
                                        color: purplePrimary,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Flexible(
                                      child: Text(
                                        _progress >= 1 ? 'Done' : 'Uploading...',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: context.palette.textSecondary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),

                                // Linear Progress Bar
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: _progress,
                                    backgroundColor: const Color(0xFFEDE9FE),
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                            purplePrimary),
                                    minHeight: 6,
                                  ),
                                ),
                                const SizedBox(height: 12),

                                // Upload Details
                                _buildDetailRow(
                                  Icons.description_outlined,
                                  'Type',
                                  contentTypeLabel,
                                ),
                                const SizedBox(height: 4),
                                _buildDetailRow(
                                  Icons.filter_none,
                                  'Media',
                                  totalFiles == 0
                                      ? 'Text only'
                                      : '$completedFiles of $totalFiles uploaded',
                                ),
                                const SizedBox(height: 4),
                                _buildDetailRow(
                                  Icons.public,
                                  'Visibility',
                                  visibilityLabel,
                                ),
                                if (contentText.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  _buildDetailRow(
                                    Icons.notes_rounded,
                                    'Caption',
                                    contentText,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // "Uploading Files" Section
                    Text(
                      uploadEntries.isEmpty
                          ? 'Publishing Details'
                          : 'Uploading Files',
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Uploading Files List Container
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: context.palette.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFF1F5F9)),
                      ),
                      child: uploadEntries.isEmpty
                          ? _buildFileItem(
                              imageUrl: null,
                              icon: Icons.article_outlined,
                              filename: 'Post content',
                              subtitle: _progress >= 1
                                  ? 'Published'
                                  : 'Syncing post • ${(_progress * 100).round()}%',
                              progress: _progress,
                              progressText: '${(_progress * 100).round()}%',
                              progressColor: purplePrimary,
                            )
                          : Column(
                              children: [
                                for (int i = 0;
                                    i < uploadEntries.length;
                                    i++) ...[
                                  if (i > 0)
                                    const Divider(
                                        color: Color(0xFFF1F5F9), height: 16),
                                  Builder(
                                    builder: (context) {
                                      final entry = uploadEntries[i];
                                      final count = uploadEntries.length;
                                      final start = i / count;
                                      final end = (i + 1) / count;
                                      final itemProgress = ((_progress - start) /
                                              (end - start))
                                          .clamp(0.0, 1.0);
                                      final isPending = itemProgress <= 0.0;
                                      final pct = (itemProgress * 100).round();
                                      final subtitle = isPending
                                          ? 'Pending...'
                                          : itemProgress >= 1.0
                                              ? 'Uploaded • 100%'
                                              : 'Uploading • $pct%';
                                      return _buildFileItem(
                                        imageUrl: entry.imageUrl,
                                        icon: entry.icon,
                                        filename: entry.name,
                                        subtitle: subtitle,
                                        progress: itemProgress,
                                        progressText: '$pct%',
                                        progressColor: isPending
                                            ? const Color(0xFFCBD5E1)
                                            : purplePrimary,
                                        isPending: isPending,
                                      );
                                    },
                                  ),
                                ],
                              ],
                            ),
                    ),
                    const SizedBox(height: 16),

                    // "Uploading to Postgram" Info Tile
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: context.palette.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFF1F5F9)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.cloud_upload_outlined,
                              color: purplePrimary, size: 28),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Uploading to Postgram',
                                  style: TextStyle(
                                    color: Color(0xFF0F172A),
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Finalizing your post for your audience',
                                  style: TextStyle(
                                    color: context.palette.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.cloud_done_outlined,
                              color: purplePrimary, size: 22),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Cancel Upload Pill Button
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () {
                          _timer?.cancel();
                          if (Navigator.of(context).canPop()) {
                            context.pop();
                          } else {
                            context.go('/home');
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(
                              color: Color(0xFFDDD6FE), width: 1.5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.close, color: purplePrimary, size: 20),
                            SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Cancel Upload',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: purplePrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFallbackPreview({
    required IconData icon,
    required String label,
  }) {
    return Container(
      width: 140,
      height: 180,
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFEDE9FE), Color(0xFFF5F3FF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: const Color(0xFF6D28D9), size: 36),
          const SizedBox(height: 10),
          Text(
            label,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: context.palette.textMuted, size: 14),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            '$label: ',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.palette.textSecondary,
              fontSize: 11,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFileItem({
    required String? imageUrl,
    required IconData icon,
    required String filename,
    required String subtitle,
    required double progress,
    required String progressText,
    required Color progressColor,
    bool isPending = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: imageUrl != null
                ? Image.network(
                    imageUrl,
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 44,
                      height: 44,
                      color: const Color(0xFFEDE9FE),
                      child: Icon(icon, color: const Color(0xFF6D28D9)),
                    ),
                  )
                : Container(
                    width: 44,
                    height: 44,
                    color: const Color(0xFFEDE9FE),
                    child: Icon(icon, color: const Color(0xFF6D28D9)),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  filename,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 38,
            height: 38,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: isPending ? 0 : progress,
                  strokeWidth: 3,
                  backgroundColor: const Color(0xFFF1F5F9),
                  valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                ),
                if (!isPending)
                  Text(
                    progressText,
                    style: const TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
