import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:postgram/core/effects/animated_story_ring.dart';
import 'package:postgram/core/effects/aurora_background.dart';
import 'package:postgram/core/effects/depth_surface.dart';
import 'package:postgram/core/effects/press_scale.dart';
import 'package:postgram/core/effects/skeleton_shimmer.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/features/system/repositories/system_status_repository.dart';

class _SystemStateScaffold extends StatelessWidget {
  const _SystemStateScaffold({
    required this.icon,
    required this.title,
    required this.message,
    this.accentColor,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String message;
  final Color? accentColor;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final tt = Theme.of(context).textTheme;
    final accent = accentColor ?? palette.brand;

    return Scaffold(
      body: AuroraBackground(
        intensity: 0.14,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: DepthCard(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AppLogo(size: 36),
                      const SizedBox(height: 18),
                      Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, size: 34, color: accent),
                      ),
                      if (badge != null) ...[
                        const SizedBox(height: 12),
                        badge!,
                      ],
                      const SizedBox(height: 18),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: tt.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: tt.bodyMedium?.copyWith(
                          color: palette.textSecondary,
                          height: 1.45,
                        ),
                      ),
                      if (primaryLabel != null && onPrimary != null) ...[
                        const SizedBox(height: 22),
                        SizedBox(
                          width: double.infinity,
                          child: PressScale(
                            child: FilledButton(
                              onPressed: onPrimary,
                              child: Text(primaryLabel!),
                            ),
                          ),
                        ),
                      ],
                      if (secondaryLabel != null && onSecondary != null) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: TextButton(
                            onPressed: onSecondary,
                            child: Text(secondaryLabel!),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// #269 No Internet Screen
class NoInternetScreen extends StatelessWidget {
  const NoInternetScreen({super.key, this.onRetry});
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return _SystemStateScaffold(
      icon: Icons.wifi_off_rounded,
      accentColor: context.palette.caution,
      title: 'No Internet Connection',
      message:
          'Check your Wi-Fi or mobile data connection. Cached posts and conversations remain available.',
      primaryLabel: 'Try Again',
      onPrimary: onRetry ?? () => context.go('/home'),
      secondaryLabel: 'Go Back',
      onSecondary: () =>
          context.canPop() ? context.pop() : context.go('/home'),
    );
  }
}

/// #270 Connection Lost Screen
class ConnectionLostScreen extends StatelessWidget {
  const ConnectionLostScreen({super.key, this.onReconnect});
  final VoidCallback? onReconnect;

  @override
  Widget build(BuildContext context) {
    return _SystemStateScaffold(
      icon: Icons.sync_problem_rounded,
      accentColor: context.palette.caution,
      title: 'Connection Lost',
      message:
          'We lost connection to Postgram servers. Reconnecting automatically when your network stabilizes.',
      badge: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          LivePulseIndicator(color: context.palette.caution, size: 9),
          const SizedBox(width: 8),
          Text(
            'Reconnecting...',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: context.palette.caution,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
      primaryLabel: 'Reconnect Now',
      onPrimary: onReconnect ?? () => context.go('/home'),
    );
  }
}

/// #271 Maintenance Screen
class MaintenanceScreen extends StatelessWidget {
  const MaintenanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _SystemStateScaffold(
      icon: Icons.build_circle_outlined,
      title: 'Scheduled Maintenance',
      message:
          'Postgram is currently undergoing scheduled maintenance to improve speed and reliability. Please check back shortly.',
      primaryLabel: 'Check Service Status',
      onPrimary: () => context.push('/system/status'),
    );
  }
}

/// #272 Something Went Wrong Screen
class SomethingWentWrongScreen extends StatelessWidget {
  const SomethingWentWrongScreen({
    super.key,
    this.details,
    this.onRetry,
  });

  final String? details;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return _SystemStateScaffold(
      icon: Icons.error_outline_rounded,
      accentColor: context.palette.negative,
      title: 'Something Went Wrong',
      message: details?.trim().isNotEmpty == true
          ? details!
          : 'An unexpected error occurred. Please retry or return to the home feed.',
      primaryLabel: 'Retry',
      onPrimary: onRetry ?? () => context.go('/home'),
      secondaryLabel: 'Report a Problem',
      onSecondary: () => context.push('/settings/report-problem'),
    );
  }
}

/// #273 Page Not Found (404)
class PageNotFoundScreen extends StatelessWidget {
  const PageNotFoundScreen({super.key, this.location});
  final String? location;

  @override
  Widget build(BuildContext context) {
    return _SystemStateScaffold(
      icon: Icons.explore_off_outlined,
      title: 'Page Not Found (404)',
      message: location != null && location!.isNotEmpty
          ? 'The page "$location" does not exist or may have been moved.'
          : 'This page does not exist or may have been removed.',
      primaryLabel: 'Go to Home Feed',
      onPrimary: () => context.go('/home'),
      secondaryLabel: 'Go Back',
      onSecondary: () =>
          context.canPop() ? context.pop() : context.go('/home'),
    );
  }
}

/// #274 Access Denied Screen
class AccessDeniedScreen extends StatelessWidget {
  const AccessDeniedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _SystemStateScaffold(
      icon: Icons.lock_person_outlined,
      accentColor: context.palette.negative,
      title: 'Access Denied',
      message:
          'You do not have permission to view this content or perform this action.',
      primaryLabel: 'Return Home',
      onPrimary: () => context.go('/home'),
    );
  }
}

/// #275 Full-page Loading Screen
class SystemLoadingScreen extends StatelessWidget {
  const SystemLoadingScreen({super.key, this.label = 'Loading Postgram...'});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AuroraBackground(
        intensity: 0.12,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppLogo(size: 44),
                const SizedBox(height: 20),
                const SkeletonShimmer(width: 180, height: 12, borderRadius: 6),
                const SizedBox(height: 10),
                const SkeletonShimmer(width: 120, height: 10, borderRadius: 5),
                const SizedBox(height: 16),
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: context.palette.textSecondary,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// #276 Empty State Screen
class SystemEmptyStateScreen extends StatelessWidget {
  const SystemEmptyStateScreen({
    super.key,
    this.title = 'Nothing Here Yet',
    this.message = 'When new activity or content arrives, it will appear right here.',
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return _SystemStateScaffold(
      icon: Icons.inbox_outlined,
      title: title,
      message: message,
      primaryLabel: 'Explore Postgram',
      onPrimary: () => context.go('/home'),
    );
  }
}

/// #277 Retry Screen
class SystemRetryScreen extends StatelessWidget {
  const SystemRetryScreen({super.key, this.onRetry});
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return _SystemStateScaffold(
      icon: Icons.refresh_rounded,
      title: 'Action Could Not Complete',
      message: 'Tap Retry to run this operation again.',
      primaryLabel: 'Retry',
      onPrimary: onRetry ?? () => context.go('/home'),
      secondaryLabel: 'Cancel',
      onSecondary: () =>
          context.canPop() ? context.pop() : context.go('/home'),
    );
  }
}

/// #278 Force Update Screen
class ForceUpdateScreen extends StatelessWidget {
  const ForceUpdateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _SystemStateScaffold(
      icon: Icons.system_update_rounded,
      title: 'Update Required',
      message:
          'A newer version of Postgram is required to continue using all features safely.',
      primaryLabel: 'Update Now',
      onPrimary: () => context.go('/home'),
    );
  }
}

/// #279 App Update Available Screen
class AppUpdateAvailableScreen extends StatelessWidget {
  const AppUpdateAvailableScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _SystemStateScaffold(
      icon: Icons.new_releases_outlined,
      title: 'Update Available',
      message:
          'A new Postgram update is available with faster media delivery and UI improvements.',
      primaryLabel: 'Update Now',
      onPrimary: () => context.go('/home'),
      secondaryLabel: 'Later',
      onSecondary: () =>
          context.canPop() ? context.pop() : context.go('/home'),
    );
  }
}

/// #280 Unsupported Device Screen
class UnsupportedDeviceScreen extends StatelessWidget {
  const UnsupportedDeviceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _SystemStateScaffold(
      icon: Icons.devices_other_rounded,
      accentColor: context.palette.caution,
      title: 'Unsupported Device or Browser',
      message:
          'Some features may not be supported on this OS or browser version. Update your system for the best experience.',
      primaryLabel: 'Continue Anyway',
      onPrimary: () => context.go('/home'),
    );
  }
}

/// #281–#284 Storage, Camera, Microphone, and Notification Permission Screens
class SystemPermissionScreen extends StatefulWidget {
  const SystemPermissionScreen({super.key, required this.permissionType});
  final String permissionType;

  @override
  State<SystemPermissionScreen> createState() => _SystemPermissionScreenState();
}

class _SystemPermissionScreenState extends State<SystemPermissionScreen> {
  String? _statusText;

  ({IconData icon, String title, String message, Permission? permission})
      get _meta {
    switch (widget.permissionType.toLowerCase()) {
      case 'camera':
        return (
          icon: Icons.camera_alt_outlined,
          title: 'Camera Access',
          message: 'Allow camera access to capture photos, stories, reels, and join video calls.',
          permission: Permission.camera,
        );
      case 'microphone':
        return (
          icon: Icons.mic_none_rounded,
          title: 'Microphone Access',
          message: 'Allow microphone access to record voice notes and join voice or video calls.',
          permission: Permission.microphone,
        );
      case 'notification':
      case 'notifications':
        return (
          icon: Icons.notifications_active_outlined,
          title: 'Notification Access',
          message: 'Enable notifications for messages, mentions, live streams, and incoming calls.',
          permission: Permission.notification,
        );
      default:
        return (
          icon: Icons.folder_open_rounded,
          title: 'Storage & Media Access',
          message: 'Allow media access so you can share photos and videos from your library.',
          permission: Permission.photos,
        );
    }
  }

  Future<void> _request() async {
    if (kIsWeb) {
      setState(() => _statusText = 'Managed by your browser permissions.');
      return;
    }
    final permission = _meta.permission;
    if (permission == null) return;
    final status = await permission.request();
    if (!mounted) return;
    setState(() {
      _statusText = status.isGranted
          ? 'Permission granted!'
          : status.isPermanentlyDenied
              ? 'Permanently denied. Enable in system settings.'
              : 'Permission status: ${status.name}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final meta = _meta;
    return _SystemStateScaffold(
      icon: meta.icon,
      title: meta.title,
      message: _statusText ?? meta.message,
      primaryLabel: 'Allow Access',
      onPrimary: _request,
      secondaryLabel: 'Not Now',
      onSecondary: () =>
          context.canPop() ? context.pop() : context.go('/home'),
    );
  }
}

/// #285 Deep Link Handler Screen
class DeepLinkScreen extends StatelessWidget {
  const DeepLinkScreen({super.key, this.target});
  final String? target;

  @override
  Widget build(BuildContext context) {
    final resolved = (target != null && target!.startsWith('/'))
        ? target!
        : '/home';
    return _SystemStateScaffold(
      icon: Icons.link_rounded,
      title: 'Opening Shared Link',
      message: 'Ready to open destination: $resolved',
      primaryLabel: 'Open Content',
      onPrimary: () => context.go(resolved),
      secondaryLabel: 'Go Home',
      onSecondary: () => context.go('/home'),
    );
  }
}

/// #286 Service Status Screen
class ServiceStatusScreen extends StatelessWidget {
  const ServiceStatusScreen({super.key, this.repository});
  final SystemStatusRepository? repository;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    Stream<SystemStatus> stream;
    try {
      stream = (repository ?? SystemStatusRepository()).streamStatus();
    } catch (_) {
      stream = Stream.value(const SystemStatus());
    }

    return Scaffold(
      appBar: AppBar(title: const AppBarTitleWithLogo(child: Text('Service Status'))),
      body: StreamBuilder<SystemStatus>(
        initialData: const SystemStatus(),
        stream: stream,
        builder: (context, snapshot) {
          final entries =
              (snapshot.data ?? const SystemStatus()).services.entries.toList();
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: entries.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final entry = entries[index];
              final isIssue = entry.value.toLowerCase().contains('down') ||
                  entry.value.toLowerCase().contains('degraded');
              final dotColor = isIssue ? palette.caution : palette.positive;
              return DepthCard(
                child: Row(
                  children: [
                    LivePulseIndicator(color: dotColor, size: 10),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        entry.key,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                    Text(
                      entry.value,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: dotColor,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
