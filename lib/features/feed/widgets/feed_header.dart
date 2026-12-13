import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/features/posts/screens/create_post_sheet.dart';

/// Feed header with Postgram branding and primary feed actions.
class FeedHeader extends StatelessWidget {
  const FeedHeader({
    super.key,
    this.onSearch,
    this.onCreate,
    this.onNotifications,
  });

  final VoidCallback? onSearch;
  final VoidCallback? onCreate;
  final VoidCallback? onNotifications;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      color: colors.surface,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // App logo
              const AppLogo(size: 32),

              const SizedBox(width: 10),

              // App name
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Home',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: colors.onSurface,
                    ),
                  ),
                ],
              ),

              const Spacer(),

              // Search Icon
              IconButton(
                onPressed: onSearch ?? () => context.push('/search'),
                icon: Icon(
                  Icons.search_rounded,
                  size: 26,
                  color: colors.onSurface,
                ),
                visualDensity: VisualDensity.compact,
              ),

              const SizedBox(width: 2),

              // Create Post Icon (between Search and Notification)
              IconButton(
                tooltip: 'Create',
                onPressed: onCreate ?? () => showCreatePostSheet(context),
                icon: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                    gradient: PostgramColors.primaryGradient,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
                visualDensity: VisualDensity.compact,
              ),

              const SizedBox(width: 2),

              // Notification Bell with Badge '3'
              Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    onPressed:
                        onNotifications ?? () => context.push('/notifications'),
                    icon: Icon(
                      Icons.notifications_none_rounded,
                      size: 26,
                      color: colors.onSurface,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Color(0xFFEF4444),
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      child: const Center(
                        child: Text(
                          '3',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
