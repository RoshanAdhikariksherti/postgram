import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/posts/repositories/post_repository.dart';
import 'package:postgram/features/posts/screens/post_detail_screen.dart';
import 'package:postgram/shared/models/post_model.dart';

final _postDeepLinkProvider =
    FutureProvider.autoDispose.family<PostModel?, String>((ref, postId) {
  return ref.watch(postRepositoryProvider).getSharedPost(postId);
});

/// Loads a post detail route when navigation did not supply a PostModel extra.
class PostDeepLinkRoute extends ConsumerWidget {
  final String postId;

  const PostDeepLinkRoute({super.key, required this.postId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postAsync = ref.watch(_postDeepLinkProvider(postId));

    return postAsync.when(
      data: (post) {
        if (post == null) {
          return const _PostRouteMessage(
            icon: Icons.article_outlined,
            title: 'Post not found',
            message:
                'This post may have been removed or is no longer available.',
          );
        }
        return PostDetailScreen(post: post);
      },
      loading: () => const _PostRouteScaffold(
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (error, stackTrace) => _PostRouteMessage(
        icon: Icons.error_outline,
        title: 'Unable to load post',
        message: error is PostRepositoryException
            ? error.message
            : 'Unable to load this post. Please try again.',
        onRetry: () => ref.invalidate(_postDeepLinkProvider(postId)),
      ),
    );
  }
}

class _PostRouteScaffold extends StatelessWidget {
  final Widget child;

  const _PostRouteScaffold({required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: AppBarTitleWithLogo(child: const Text('Post')),
      ),
      body: child,
    );
  }
}

class _PostRouteMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final VoidCallback? onRetry;

  const _PostRouteMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return _PostRouteScaffold(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text(
                title,
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              if (onRetry != null) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try again'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
