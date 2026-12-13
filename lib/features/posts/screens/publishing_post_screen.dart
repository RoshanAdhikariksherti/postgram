import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Screen for tracking active post publishing.
///
/// Animates the real upload progress and navigates to the success screen
/// once publishing completes.
class PublishingPostScreen extends StatefulWidget {
  final PostModel? post;

  const PublishingPostScreen({super.key, this.post});

  @override
  State<PublishingPostScreen> createState() => _PublishingPostScreenState();
}

class _PublishingPostScreenState extends State<PublishingPostScreen> {
  final List<String> _thumbnails = [
    'https://images.unsplash.com/photo-1506744038136-46273834b3fb?w=300',
    'https://images.unsplash.com/photo-1519681393784-d120267933ba?w=300',
    'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?w=300',
  ];

  double _progress = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Animate the upload progress; on completion go to the success screen.
    _timer = Timer.periodic(const Duration(milliseconds: 120), (t) {
      if (!mounted) return;
      setState(() {
        _progress = (_progress + 0.02).clamp(0.0, 1.0);
      });
      if (_progress >= 1.0) {
        t.cancel();
        if (mounted) {
          // Success screen needs the published post; otherwise return home.
          final post = widget.post;
          if (post != null) {
            context.go('/publish-success', extra: post);
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Post published 🎉')),
            );
            context.go('/home');
          }
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const purplePrimary = Color(0xFF6D28D9);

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
                  const Spacer(),
                  Column(
                    mainAxisSize: MainAxisSize.min,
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
                          const Text(
                            'Postgram',
                            style: TextStyle(
                              color: Color(0xFF0F172A),
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Connect • Share • Belong',
                        style: TextStyle(
                          color: context.palette.textSecondary,
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  const SizedBox(width: 48), // Balance leading back button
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
                      'Almost there! Your post is being uploaded.',
                      style: TextStyle(
                        color: context.palette.textSecondary,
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
                      child: Column(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Left Main Photo Preview
                              ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Stack(
                                  children: [
                                    Image.network(
                                      'https://images.unsplash.com/photo-1506744038136-46273834b3fb?w=600',
                                      width: 140,
                                      height: 180,
                                      fit: BoxFit.cover,
                                    ),
                                    Positioned(
                                      top: 8,
                                      right: 8,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.6),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.photo_library_outlined,
                                                color: Colors.white, size: 12),
                                            SizedBox(width: 4),
                                            Text(
                                              '2/3',
                                              style: TextStyle(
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
                                    // 3 Small Image Thumbnails
                                    Row(
                                      children: _thumbnails.map((url) {
                                        return Expanded(
                                          child: Container(
                                            height: 48,
                                            margin: const EdgeInsets.symmetric(
                                                horizontal: 2),
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              image: DecorationImage(
                                                image: NetworkImage(url),
                                                fit: BoxFit.cover,
                                              ),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                    const SizedBox(height: 12),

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
                                        Text(
                                          _progress >= 1
                                              ? 'Done'
                                              : 'Uploading...',
                                          style: TextStyle(
                                            color: context.palette.textSecondary,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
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
                                    _buildDetailRow(Icons.description_outlined,
                                        'File', 'mountains.jpg'),
                                    const SizedBox(height: 4),
                                    _buildDetailRow(Icons.storage_outlined,
                                        'Size', '48.2 MB'),
                                    const SizedBox(height: 4),
                                    _buildDetailRow(Icons.access_time,
                                        'Uploaded', '${(_progress * 48.2).toStringAsFixed(1)} MB of 48.2 MB'),
                                    const SizedBox(height: 4),
                                    _buildDetailRow(
                                        Icons.filter_none, 'Files', '2 of 3'),
                                    const SizedBox(height: 4),
                                    _buildDetailRow(
                                        Icons.public, 'Visibility', 'Public'),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // "Uploading Files" Section
                    const Text(
                      'Uploading Files',
                      style: TextStyle(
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
                      child: Column(
                        children: [
                          _buildFileItem(
                            'https://images.unsplash.com/photo-1506744038136-46273834b3fb?w=200',
                            'mountains.jpg',
                            '37.6 MB of 48.2 MB • 78%',
                            0.78,
                            '78%',
                            purplePrimary,
                          ),
                          const Divider(color: Color(0xFFF1F5F9), height: 16),
                          _buildFileItem(
                            'https://images.unsplash.com/photo-1519681393784-d120267933ba?w=200',
                            'sunrise.jpg',
                            '9.1 MB of 12.4 MB • 73%',
                            0.73,
                            '73%',
                            purplePrimary,
                          ),
                          const Divider(color: Color(0xFFF1F5F9), height: 16),
                          _buildFileItem(
                            'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?w=200',
                            'forest.jpg',
                            'Pending...',
                            0.0,
                            '',
                            const Color(0xFFCBD5E1),
                            isPending: true,
                          ),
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
                                  'This may take a few minutes',
                                  style: TextStyle(
                                    color: context.palette.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.refresh, color: purplePrimary, size: 22),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Cancel Upload Pill Button
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () {
                          if (Navigator.of(context).canPop()) {
                            context.pop();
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
                            Text(
                              'Cancel Upload',
                              style: TextStyle(
                                color: purplePrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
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

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: context.palette.textMuted, size: 14),
        const SizedBox(width: 6),
        Text(
          '$label: ',
          style: TextStyle(
            color: context.palette.textSecondary,
            fontSize: 11,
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

  Widget _buildFileItem(
    String imageUrl,
    String filename,
    String subtitle,
    double progress,
    String progressText,
    Color progressColor, {
    bool isPending = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(
              imageUrl,
              width: 44,
              height: 44,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  filename,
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
          // Circular Progress Indicator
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
