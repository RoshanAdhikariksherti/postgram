import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/icons.dart';
import 'package:postgram/core/design_system/typography.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// POSTGRAM EMPTY STATE COMPONENTS
/// ============================================================================
///
/// Empty state components for Postgram social networking app.
/// Inspired by: Telegram, WhatsApp, Instagram, Material Design 3
///
/// ============================================================================

/// Empty state type
enum PostgramEmptyStateType {
  messages,
  posts,
  friends,
  notifications,
  search,
  bookmarks,
  profile,
  generic,
}

/// Base empty state widget
class PostgramEmptyState extends StatelessWidget {
  final PostgramEmptyStateType type;
  final String? title;
  final String? message;
  final IconData? icon;
  final Widget? illustration;
  final Widget? action;
  final bool showBackground;

  const PostgramEmptyState({
    super.key,
    this.type = PostgramEmptyStateType.generic,
    this.title,
    this.message,
    this.icon,
    this.illustration,
    this.action,
    this.showBackground = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final effectiveTitle = title ?? _getTitle(type);
    final effectiveMessage = message ?? _getMessage(type);
    final effectiveIcon = icon ?? _getIcon(type);
    final effectiveColor = palette.textMuted;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(PostgramSpacing.space8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (illustration != null) illustration!,
            if (illustration != null)
              const SizedBox(height: PostgramSpacing.space4),
            Icon(effectiveIcon, size: PostgramIcons.xl, color: effectiveColor),
            const SizedBox(height: PostgramSpacing.space4),
            Text(
              effectiveTitle,
              style: PostgramTypography.heading3Style(context),
              textAlign: TextAlign.center,
            ),
            if (effectiveMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: PostgramSpacing.space2),
                child: Text(
                  effectiveMessage,
                  style: PostgramTypography.bodySmallStyle(context),
                  textAlign: TextAlign.center,
                ),
              ),
            if (action != null)
              Padding(
                padding: const EdgeInsets.only(top: PostgramSpacing.space6),
                child: action!,
              ),
          ],
        ),
      ),
    );
  }

  String _getTitle(PostgramEmptyStateType type) {
    switch (type) {
      case PostgramEmptyStateType.messages:
        return 'No messages yet';
      case PostgramEmptyStateType.posts:
        return 'No posts yet';
      case PostgramEmptyStateType.friends:
        return 'No friends yet';
      case PostgramEmptyStateType.notifications:
        return 'No notifications';
      case PostgramEmptyStateType.search:
        return 'No results found';
      case PostgramEmptyStateType.bookmarks:
        return 'No bookmarks';
      case PostgramEmptyStateType.profile:
        return 'Empty profile';
      case PostgramEmptyStateType.generic:
        return 'Nothing here yet';
    }
  }

  String _getMessage(PostgramEmptyStateType type) {
    switch (type) {
      case PostgramEmptyStateType.messages:
        return 'Start a conversation to see your messages here';
      case PostgramEmptyStateType.posts:
        return 'Share your first post to get started';
      case PostgramEmptyStateType.friends:
        return 'Find and add friends to connect';
      case PostgramEmptyStateType.notifications:
        return 'You will see notifications here';
      case PostgramEmptyStateType.search:
        return 'Try a different search term';
      case PostgramEmptyStateType.bookmarks:
        return 'Save posts to see them here';
      case PostgramEmptyStateType.profile:
        return 'Add information to your profile';
      case PostgramEmptyStateType.generic:
        return 'Content will appear here soon';
    }
  }

  IconData _getIcon(PostgramEmptyStateType type) {
    switch (type) {
      case PostgramEmptyStateType.messages:
        return Icons.chat_bubble_outline_rounded;
      case PostgramEmptyStateType.posts:
        return Icons.post_add_rounded;
      case PostgramEmptyStateType.friends:
        return Icons.person_add_alt_rounded;
      case PostgramEmptyStateType.notifications:
        return Icons.notifications_none_rounded;
      case PostgramEmptyStateType.search:
        return Icons.search_rounded;
      case PostgramEmptyStateType.bookmarks:
        return Icons.bookmark_border_rounded;
      case PostgramEmptyStateType.profile:
        return Icons.person_outline_rounded;
      case PostgramEmptyStateType.generic:
        return Icons.inbox_outlined;
    }
  }
}

/// Message empty state
class PostgramEmptyMessages extends StatelessWidget {
  final Widget? action;

  const PostgramEmptyMessages({super.key, this.action});

  @override
  Widget build(BuildContext context) {
    return PostgramEmptyState(
      type: PostgramEmptyStateType.messages,
      action: action,
    );
  }
}

/// Posts empty state
class PostgramEmptyPosts extends StatelessWidget {
  final Widget? action;

  const PostgramEmptyPosts({super.key, this.action});

  @override
  Widget build(BuildContext context) {
    return PostgramEmptyState(
      type: PostgramEmptyStateType.posts,
      action: action,
    );
  }
}

/// Friends empty state
class PostgramEmptyFriends extends StatelessWidget {
  final Widget? action;

  const PostgramEmptyFriends({super.key, this.action});

  @override
  Widget build(BuildContext context) {
    return PostgramEmptyState(
      type: PostgramEmptyStateType.friends,
      action: action,
    );
  }
}

/// Notifications empty state
class PostgramEmptyNotifications extends StatelessWidget {
  final Widget? action;

  const PostgramEmptyNotifications({super.key, this.action});

  @override
  Widget build(BuildContext context) {
    return PostgramEmptyState(
      type: PostgramEmptyStateType.notifications,
      action: action,
    );
  }
}

/// Search empty state
class PostgramEmptySearch extends StatelessWidget {
  final String? query;
  final Widget? action;

  const PostgramEmptySearch({super.key, this.query, this.action});

  @override
  Widget build(BuildContext context) {
    return PostgramEmptyState(
      type: PostgramEmptyStateType.search,
      title: query != null ? 'No results for "$query"' : null,
      action: action,
    );
  }
}

/// Bookmarks empty state
class PostgramEmptyBookmarks extends StatelessWidget {
  final Widget? action;

  const PostgramEmptyBookmarks({super.key, this.action});

  @override
  Widget build(BuildContext context) {
    return PostgramEmptyState(
      type: PostgramEmptyStateType.bookmarks,
      action: action,
    );
  }
}

/// Profile empty state
class PostgramEmptyProfile extends StatelessWidget {
  final Widget? action;

  const PostgramEmptyProfile({super.key, this.action});

  @override
  Widget build(BuildContext context) {
    return PostgramEmptyState(
      type: PostgramEmptyStateType.profile,
      action: action,
    );
  }
}

/// Loading state (for when content is loading)
class PostgramLoadingState extends StatelessWidget {
  final String? message;

  const PostgramLoadingState({super.key, this.message});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(PostgramSpacing.space8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(palette.brand),
            ),
            if (message != null)
              Padding(
                padding: const EdgeInsets.only(top: PostgramSpacing.space4),
                child: Text(
                  message!,
                  style: PostgramTypography.bodySmallStyle(context),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Error state
class PostgramErrorState extends StatelessWidget {
  final String? title;
  final String? message;
  final Widget? action;

  /// Shortcut for a retry button, used when [action] is not supplied.
  final VoidCallback? onRetry;

  const PostgramErrorState({
    super.key,
    this.title,
    this.message,
    this.action,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final effectiveAction =
        action ??
        (onRetry == null
            ? null
            : FilledButton(onPressed: onRetry, child: const Text('Retry')));
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(PostgramSpacing.space8),
        child: SingleChildScrollView(
          child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: PostgramIcons.xl,
              color: palette.negative,
            ),
            const SizedBox(height: PostgramSpacing.space4),
            Text(
              title ?? 'Something went wrong',
              style: PostgramTypography.heading3Style(context),
              textAlign: TextAlign.center,
            ),
            if (message != null)
              Padding(
                padding: const EdgeInsets.only(top: PostgramSpacing.space2),
                child: Text(
                  message!,
                  style: PostgramTypography.bodySmallStyle(context),
                  textAlign: TextAlign.center,
                ),
              ),
            if (effectiveAction != null)
              Padding(
                padding: const EdgeInsets.only(top: PostgramSpacing.space6),
                child: effectiveAction,
              ),
          ],
        ),
        ),
      ),
    );
  }
}

/// Legacy compatibility
abstract final class PEmpty {
  static Widget generic() => const PostgramEmptyState();
  static Widget messages() => const PostgramEmptyMessages();
  static Widget posts() => const PostgramEmptyPosts();
  static Widget friends() => const PostgramEmptyFriends();
  static Widget notifications() => const PostgramEmptyNotifications();
  static Widget search({String? query}) => PostgramEmptySearch(query: query);
  static Widget bookmarks() => const PostgramEmptyBookmarks();
  static Widget loading({String? message}) =>
      PostgramLoadingState(message: message);
  static Widget error({String? title, String? message, Widget? action}) =>
      PostgramErrorState(title: title, message: message, action: action);
}
