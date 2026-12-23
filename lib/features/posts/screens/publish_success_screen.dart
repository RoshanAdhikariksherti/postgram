import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:share_plus/share_plus.dart';

/// Publish Success Screen - Celebration screen after post is published
/// Features: Congratulations message, post preview, action buttons
class PublishSuccessScreen extends StatelessWidget {
  final PostModel post;

  const PublishSuccessScreen({super.key, required this.post});

  Future<void> _sharePost(BuildContext context) async {
    final postUrl =
        '${AppConstants.deepLinkPrefix}/post/${Uri.encodeComponent(post.id)}';
    final shareText = post.content.trim().isEmpty
        ? 'Check out my new post on Postgram:\n$postUrl'
        : '${post.content.trim()}\n\n$postUrl';
    try {
      await SharePlus.instance.share(
        ShareParams(text: shareText, title: 'Share Postgram post'),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the share sheet.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.of(context).size;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: Colors.white,
            size: 28,
          ),
          onPressed: () => context.go('/home'),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: context.palette.brand,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.camera_alt_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Postgram',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: DesignTokens.space2,
            ),
            child: OutlinedButton(
              onPressed: () => _sharePost(context),
              style: OutlinedButton.styleFrom(
                backgroundColor: context.palette.surface,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(
                  horizontal: DesignTokens.space4,
                  vertical: DesignTokens.space2,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                ),
              ),
              child: const Text(
                'Share',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.black, Color(0xFF1a0f2b), Color(0xFF2d1b4e)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SingleChildScrollView(
          child: Column(
            children: [
              // Celebration Section
              const SizedBox(height: DesignTokens.space8),

              // Congratulations text
              Text(
                'Congratulations!',
                style: theme.textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: context.palette.brand,
                  fontSize: 28,
                ),
              ),

              const SizedBox(height: DesignTokens.space2),

              // Illustration
              SizedBox(
                width: 300,
                height: 250,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Phone with mountains
                    Align(
                      alignment: Alignment.center,
                      child: Container(
                        width: 160,
                        height: 300,
                        decoration: BoxDecoration(
                          color: context.palette.brand,
                          borderRadius: BorderRadius.circular(40),
                          boxShadow: [
                            BoxShadow(
                              color: context.palette.brand.withValues(
                                alpha: 0.5,
                              ),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Stack(
                          children: [
                            // Screen
                            Positioned(
                              top: 40,
                              left: 10,
                              right: 10,
                              bottom: 40,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: context.palette.surface,
                                  borderRadius: BorderRadius.circular(20),
                                  image: post.mediaUrls.isEmpty
                                      ? null
                                      : DecorationImage(
                                          image: NetworkImage(
                                            post.mediaUrls.first,
                                          ),
                                          fit: BoxFit.cover,
                                        ),
                                ),
                              ),
                            ),
                            // Postgram logo on phone
                            const Positioned(
                              top: 20,
                              left: 0,
                              right: 0,
                              child: Center(
                                child: Text(
                                  'Postgram',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Checkmark circle
                    Positioned(
                      bottom: 60,
                      left: 100,
                      child: Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: context.palette.brand,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: context.palette.brand.withValues(
                                alpha: 0.5,
                              ),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                    ),

                    // Decorative elements
                    const Positioned(
                      top: 40,
                      left: 40,
                      child: Icon(
                        Icons.star_rounded,
                        color: Colors.yellow,
                        size: 24,
                      ),
                    ),
                    const Positioned(
                      top: 60,
                      right: 60,
                      child: Icon(
                        Icons.star_rounded,
                        color: Colors.yellow,
                        size: 20,
                      ),
                    ),
                    const Positioned(
                      top: 80,
                      left: 120,
                      child: Icon(
                        Icons.brightness_1,
                        color: Colors.orange,
                        size: 16,
                      ),
                    ),
                    const Positioned(
                      top: 100,
                      right: 100,
                      child: Icon(
                        Icons.brightness_1,
                        color: Colors.purple,
                        size: 12,
                      ),
                    ),
                    const Positioned(
                      bottom: 140,
                      left: 40,
                      child: Icon(
                        Icons.brightness_1,
                        color: Colors.blue,
                        size: 16,
                      ),
                    ),
                    const Positioned(
                      bottom: 100,
                      right: 40,
                      child: Icon(
                        Icons.brightness_1,
                        color: Colors.pink,
                        size: 12,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: DesignTokens.space8),

              // Success Card
              Container(
                width: size.width - 48,
                decoration: BoxDecoration(
                  color: context.palette.surface,
                  borderRadius: BorderRadius.circular(DesignTokens.radiusXl),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(DesignTokens.space6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    Text(
                      'Your Post Is Live!',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: context.palette.textPrimary,
                        fontSize: 24,
                      ),
                    ),

                    const SizedBox(height: DesignTokens.space2),

                    // Subtitle
                    Text(
                      'Your moment has been shared with your Postgram community.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: context.palette.textSecondary,
                        fontSize: 16,
                      ),
                    ),

                    const SizedBox(height: DesignTokens.space6),

                    // Post Preview
                    Container(
                      decoration: BoxDecoration(
                        color: context.palette.subtle,
                        borderRadius: BorderRadius.circular(
                          DesignTokens.radiusLg,
                        ),
                        border: Border.all(
                          color: context.palette.border,
                          width: 1,
                        ),
                      ),
                      padding: const EdgeInsets.all(DesignTokens.space4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Post header
                          Row(
                            children: [
                              AvatarWidget(
                                photoUrl: post.authorPhotoUrl,
                                name: post.displayNameOrUsername,
                                radius: 16,
                              ),
                              const SizedBox(width: DesignTokens.space2),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          post.displayNameOrUsername,
                                          style: theme.textTheme.bodyLarge
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                                color:
                                                    context.palette.textPrimary,
                                              ),
                                        ),
                                        const SizedBox(width: 4),
                                        if (post.authorIsVerified)
                                          Icon(
                                            Icons.verified_rounded,
                                            color: context.palette.brand,
                                            size: 14,
                                          ),
                                      ],
                                    ),
                                    if (post.authorUsername.isNotEmpty)
                                      Text(
                                        '@${post.authorUsername}',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color:
                                                  context.palette.textSecondary,
                                            ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: DesignTokens.space2),
                              Icon(
                                Icons.more_vert_rounded,
                                color: context.palette.textMuted,
                                size: 20,
                              ),
                            ],
                          ),

                          const SizedBox(height: DesignTokens.space3),

                          // Post content
                          Text(
                            post.content,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: context.palette.textPrimary,
                              fontSize: 15,
                              height: 1.5,
                            ),
                          ),

                          const SizedBox(height: DesignTokens.space2),

                          // Time
                          Text(
                            'Just now',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: context.palette.textMuted,
                            ),
                          ),

                          const SizedBox(height: DesignTokens.space3),

                          // Post media preview (shown only when media exists)
                          if (post.mediaUrls.isNotEmpty ||
                              (post.videoUrl != null && post.videoUrl!.isNotEmpty))
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(
                                  DesignTokens.radiusMd,
                                ),
                                image: post.mediaUrls.isEmpty
                                    ? null
                                    : DecorationImage(
                                        image: NetworkImage(post.mediaUrls.first),
                                        fit: BoxFit.cover,
                                      ),
                                color: post.mediaUrls.isEmpty
                                    ? const Color(0xFFEDE6FB)
                                    : null,
                              ),
                              height: 200,
                              width: double.infinity,
                              child: (post.videoUrl != null &&
                                      post.videoUrl!.isNotEmpty)
                                  ? Center(
                                      child: Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: context.palette.brand,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.play_arrow_rounded,
                                          color: Colors.white,
                                          size: 24,
                                        ),
                                      ),
                                    )
                                  : null,
                            ),

                          const SizedBox(height: DesignTokens.space3),

                          // Engagement
                          Row(
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    color: context.palette.textSecondary,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${post.commentsCount}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: context.palette.textSecondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: DesignTokens.space4),
                              Row(
                                children: [
                                  Icon(
                                    Icons.favorite_border_rounded,
                                    color: context.palette.textSecondary,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${post.likesCount}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: context.palette.textSecondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              Icon(
                                Icons.more_vert_rounded,
                                color: context.palette.textMuted,
                                size: 20,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: DesignTokens.space6),

                    // View Post Button
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          // Navigate to the published post
                          context.push('/post/${post.id}');
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: context.palette.brand,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            vertical: DesignTokens.space4,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              DesignTokens.radiusFull,
                            ),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.remove_red_eye_outlined, size: 20),
                            SizedBox(width: 8),
                            Text(
                              'View Post',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: DesignTokens.space3),

                    // Share Post Button
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => _sharePost(context),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: context.palette.brand.withValues(
                            alpha: 0.1,
                          ),
                          foregroundColor: context.palette.brand,
                          padding: const EdgeInsets.symmetric(
                            vertical: DesignTokens.space4,
                          ),
                          side: BorderSide(
                            color: context.palette.brand,
                            width: 1,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              DesignTokens.radiusFull,
                            ),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.share_rounded, size: 20),
                            SizedBox(width: 8),
                            Text(
                              'Share Post',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: DesignTokens.space3),

                    // Return to Home Button
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => context.go('/home'),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: context.palette.surface,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(
                            vertical: DesignTokens.space4,
                          ),
                          side: BorderSide(
                            color: context.palette.border,
                            width: 1,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              DesignTokens.radiusFull,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.home_outlined,
                              size: 20,
                              color: context.palette.textPrimary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Return to Home',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                                color: context.palette.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: DesignTokens.space4),
                  ],
                ),
              ),

              const SizedBox(height: DesignTokens.space8),
            ],
          ),
        ),
      ),
    );
  }
}
