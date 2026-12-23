import 'dart:async';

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
import 'package:url_launcher/url_launcher.dart';

class _SystemStateScaffold extends StatelessWidget {
  const _SystemStateScaffold({
    required this.icon,
    required this.title,
    required this.message,
    this.accentColor,
    this.primaryLabel,
    this.onPrimary,
    this.primaryBusy = false,
    this.secondaryLabel,
    this.onSecondary,
    this.badge,
    this.extra,
  });

  final IconData icon;
  final String title;
  final String message;
  final Color? accentColor;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final bool primaryBusy;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final Widget? badge;
  final Widget? extra;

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
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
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
                      if (extra != null) ...[
                        const SizedBox(height: 14),
                        extra!,
                      ],
                      if (primaryLabel != null &&
                          (onPrimary != null || primaryBusy)) ...[
                        const SizedBox(height: 22),
                        SizedBox(
                          width: double.infinity,
                          child: PressScale(
                            child: FilledButton(
                              onPressed: primaryBusy ? null : onPrimary,
                              child: primaryBusy
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(primaryLabel!),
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
class NoInternetScreen extends StatefulWidget {
  const NoInternetScreen({super.key, this.onRetry, this.repository});
  final VoidCallback? onRetry;
  final SystemStatusRepository? repository;

  @override
  State<NoInternetScreen> createState() => _NoInternetScreenState();
}

class _NoInternetScreenState extends State<NoInternetScreen> {
  bool _checking = false;

  Future<void> _handleRetry() async {
    if (_checking) return;
    if (widget.onRetry != null) {
      widget.onRetry!();
      return;
    }
    setState(() => _checking = true);
    final online =
        await (widget.repository ?? SystemStatusRepository()).checkConnection();
    if (!mounted) return;
    setState(() => _checking = false);
    if (online) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/home');
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Still offline. Please check your network connection.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return _SystemStateScaffold(
      icon: Icons.wifi_off_rounded,
      accentColor: context.palette.caution,
      title: 'No Internet Connection',
      message:
          'Check your Wi-Fi or mobile data connection. Cached posts and conversations remain available.',
      primaryLabel: _checking ? 'Checking…' : 'Try Again',
      primaryBusy: _checking,
      onPrimary: _handleRetry,
      secondaryLabel: 'Go Back',
      onSecondary: () =>
          context.canPop() ? context.pop() : context.go('/home'),
    );
  }
}

/// #270 Connection Lost Screen
class ConnectionLostScreen extends StatefulWidget {
  const ConnectionLostScreen({super.key, this.onReconnect, this.repository});
  final VoidCallback? onReconnect;
  final SystemStatusRepository? repository;

  @override
  State<ConnectionLostScreen> createState() => _ConnectionLostScreenState();
}

class _ConnectionLostScreenState extends State<ConnectionLostScreen> {
  Timer? _autoTimer;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _autoTimer = Timer.periodic(
      const Duration(seconds: 8),
      (_) => _checkAndReconnect(silent: true),
    );
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkAndReconnect({bool silent = false}) async {
    if (_checking) return;
    if (!silent && widget.onReconnect != null) {
      widget.onReconnect!();
      return;
    }
    if (!silent && mounted) setState(() => _checking = true);
    final online =
        await (widget.repository ?? SystemStatusRepository()).checkConnection();
    if (!mounted) return;
    if (!silent) setState(() => _checking = false);
    if (online) {
      _autoTimer?.cancel();
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/home');
      }
    } else if (!silent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Servers are still unreachable. Retrying shortly.'),
        ),
      );
    }
  }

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
          Flexible(
            child: Text(
              _checking ? 'Checking connection...' : 'Reconnecting...',
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: context.palette.caution,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
      primaryLabel: 'Reconnect Now',
      primaryBusy: _checking,
      onPrimary: () => _checkAndReconnect(silent: false),
      secondaryLabel: 'Service Status',
      onSecondary: () => context.push('/system/status'),
    );
  }
}

/// #271 Maintenance Screen
class MaintenanceScreen extends StatefulWidget {
  const MaintenanceScreen({super.key, this.repository});
  final SystemStatusRepository? repository;

  @override
  State<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends State<MaintenanceScreen> {
  late final SystemStatusRepository _repo =
      widget.repository ?? SystemStatusRepository();
  bool _checking = false;

  Future<void> _refreshStatus() async {
    setState(() => _checking = true);
    final status = await _repo.fetchStatusOnce();
    if (!mounted) return;
    setState(() => _checking = false);
    if (!status.maintenanceMode) {
      context.go('/home');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maintenance is still in progress.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<SystemStatus>(
      initialData: const SystemStatus(),
      stream: _repo.streamStatus(),
      builder: (context, snapshot) {
        final status = snapshot.data ?? const SystemStatus();
        return _SystemStateScaffold(
          icon: Icons.build_circle_outlined,
          title: 'Scheduled Maintenance',
          message: status.maintenanceMessage,
          primaryLabel:
              status.maintenanceMode ? 'Refresh Status' : 'Return to Postgram',
          primaryBusy: _checking,
          onPrimary: status.maintenanceMode
              ? _refreshStatus
              : () => context.go('/home'),
          secondaryLabel: 'Check Service Status',
          onSecondary: () => context.push('/system/status'),
        );
      },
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
      secondaryLabel: context.canPop() ? 'Go Back' : null,
      onSecondary: context.canPop() ? () => context.pop() : null,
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
    this.message =
        'When new activity or content arrives, it will appear right here.',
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
      secondaryLabel: context.canPop() ? 'Go Back' : null,
      onSecondary: context.canPop() ? () => context.pop() : null,
    );
  }
}

/// #277 Retry Screen
class SystemRetryScreen extends StatefulWidget {
  const SystemRetryScreen({super.key, this.onRetry, this.repository});
  final VoidCallback? onRetry;
  final SystemStatusRepository? repository;

  @override
  State<SystemRetryScreen> createState() => _SystemRetryScreenState();
}

class _SystemRetryScreenState extends State<SystemRetryScreen> {
  bool _busy = false;

  Future<void> _handleRetry() async {
    if (_busy) return;
    if (widget.onRetry != null) {
      widget.onRetry!();
      return;
    }
    setState(() => _busy = true);
    final online =
        await (widget.repository ?? SystemStatusRepository()).checkConnection();
    if (!mounted) return;
    setState(() => _busy = false);
    if (online) {
      if (context.canPop()) {
        context.pop(true);
      } else {
        context.go('/home');
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not reach Postgram servers. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return _SystemStateScaffold(
      icon: Icons.refresh_rounded,
      title: 'Action Could Not Complete',
      message: 'Tap Retry to run this operation again.',
      primaryLabel: 'Retry',
      primaryBusy: _busy,
      onPrimary: _handleRetry,
      secondaryLabel: 'Cancel',
      onSecondary: () =>
          context.canPop() ? context.pop() : context.go('/home'),
    );
  }
}

/// #278 Force Update Screen
class ForceUpdateScreen extends StatefulWidget {
  const ForceUpdateScreen({super.key, this.repository});
  final SystemStatusRepository? repository;

  @override
  State<ForceUpdateScreen> createState() => _ForceUpdateScreenState();
}

class _ForceUpdateScreenState extends State<ForceUpdateScreen> {
  late final SystemStatusRepository _repo =
      widget.repository ?? SystemStatusRepository();

  Future<void> _launchUpdate(SystemStatus status) async {
    final url = status.platformUpdateUrl;
    if (url == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Update to v${status.minRequiredVersion} from your app store.',
          ),
        ),
      );
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the update link.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<SystemStatus>(
      initialData: const SystemStatus(),
      stream: _repo.streamStatus(),
      builder: (context, snapshot) {
        final status = snapshot.data ?? const SystemStatus();
        final releaseText = status.releaseNotes.isNotEmpty
            ? '\n\n${status.releaseNotes}'
            : '';
        return _SystemStateScaffold(
          icon: Icons.system_update_rounded,
          title: 'Update Required',
          message:
              'Postgram v${status.minRequiredVersion} or newer is required to continue safely.$releaseText',
          primaryLabel: 'Update Now',
          onPrimary: () => _launchUpdate(status),
          secondaryLabel: 'Check Service Status',
          onSecondary: () => context.push('/system/status'),
        );
      },
    );
  }
}

/// #279 App Update Available Screen
class AppUpdateAvailableScreen extends StatefulWidget {
  const AppUpdateAvailableScreen({super.key, this.repository});
  final SystemStatusRepository? repository;

  @override
  State<AppUpdateAvailableScreen> createState() =>
      _AppUpdateAvailableScreenState();
}

class _AppUpdateAvailableScreenState extends State<AppUpdateAvailableScreen> {
  late final SystemStatusRepository _repo =
      widget.repository ?? SystemStatusRepository();

  Future<void> _launchUpdate(SystemStatus status) async {
    final url = status.platformUpdateUrl;
    if (url == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Postgram v${status.latestVersion} is available in your app store.',
          ),
        ),
      );
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the update link.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<SystemStatus>(
      initialData: const SystemStatus(),
      stream: _repo.streamStatus(),
      builder: (context, snapshot) {
        final status = snapshot.data ?? const SystemStatus();
        final notes = status.releaseNotes.isNotEmpty
            ? '\n\n${status.releaseNotes}'
            : '';
        return _SystemStateScaffold(
          icon: Icons.new_releases_outlined,
          title: 'Update Available (v${status.latestVersion})',
          message:
              'A new Postgram update is available with faster media delivery and UI improvements.$notes',
          primaryLabel: 'Update Now',
          onPrimary: () => _launchUpdate(status),
          secondaryLabel: 'Later',
          onSecondary: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        );
      },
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
  bool _permanentlyDenied = false;
  bool _granted = false;

  @override
  void initState() {
    super.initState();
    _checkCurrent();
  }

  ({IconData icon, String title, String message, Permission? permission})
      get _meta {
    switch (widget.permissionType.toLowerCase()) {
      case 'camera':
        return (
          icon: Icons.camera_alt_outlined,
          title: 'Camera Access',
          message:
              'Allow camera access to capture photos, stories, reels, and join video calls.',
          permission: Permission.camera,
        );
      case 'microphone':
        return (
          icon: Icons.mic_none_rounded,
          title: 'Microphone Access',
          message:
              'Allow microphone access to record voice notes and join voice or video calls.',
          permission: Permission.microphone,
        );
      case 'notification':
      case 'notifications':
        return (
          icon: Icons.notifications_active_outlined,
          title: 'Notification Access',
          message:
              'Enable notifications for messages, mentions, live streams, and incoming calls.',
          permission: Permission.notification,
        );
      default:
        return (
          icon: Icons.folder_open_rounded,
          title: 'Storage & Media Access',
          message:
              'Allow media access so you can share photos and videos from your library.',
          permission: Permission.photos,
        );
    }
  }

  Future<void> _checkCurrent() async {
    if (kIsWeb) return;
    final permission = _meta.permission;
    if (permission == null) return;
    try {
      final status = await permission.status;
      if (!mounted) return;
      setState(() {
        _granted = status.isGranted;
        _permanentlyDenied = status.isPermanentlyDenied;
        if (_granted) {
          _statusText = 'Permission already granted!';
        } else if (_permanentlyDenied) {
          _statusText = 'Permanently denied. Enable it in system settings.';
        }
      });
    } catch (_) {
      // Platform may not support checking this permission.
    }
  }

  Future<void> _request() async {
    if (kIsWeb) {
      setState(() => _statusText = 'Managed by your browser permissions.');
      return;
    }
    if (_permanentlyDenied) {
      await openAppSettings();
      return;
    }
    if (_granted) {
      if (context.canPop()) {
        context.pop(true);
      } else {
        context.go('/home');
      }
      return;
    }
    final permission = _meta.permission;
    if (permission == null) return;
    final status = await permission.request();
    if (!mounted) return;
    setState(() {
      _granted = status.isGranted;
      _permanentlyDenied = status.isPermanentlyDenied;
      _statusText = status.isGranted
          ? 'Permission granted!'
          : status.isPermanentlyDenied
              ? 'Permanently denied. Enable it in system settings.'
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
      primaryLabel: _permanentlyDenied
          ? 'Open App Settings'
          : _granted
              ? 'Continue'
              : 'Allow Access',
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
    final resolved = SystemStatusRepository.resolveDeepLink(target);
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
class ServiceStatusScreen extends StatefulWidget {
  const ServiceStatusScreen({super.key, this.repository});
  final SystemStatusRepository? repository;

  @override
  State<ServiceStatusScreen> createState() => _ServiceStatusScreenState();
}

class _ServiceStatusScreenState extends State<ServiceStatusScreen> {
  late final SystemStatusRepository _repo =
      widget.repository ?? SystemStatusRepository();

  Future<void> _refresh() async {
    await _repo.fetchStatusOnce();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      appBar: AppBar(
        title: const AppBarTitleWithLogo(child: Text('Service Status')),
      ),
      body: StreamBuilder<SystemStatus>(
        initialData: const SystemStatus(),
        stream: _repo.streamStatus(),
        builder: (context, snapshot) {
          final status = snapshot.data ?? const SystemStatus();
          final entries = status.services.entries.toList();
          final overallOk = !status.maintenanceMode && !status.hasDegradedService;
          final overallColor =
              overallOk ? palette.positive : palette.caution;

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                DepthCard(
                  child: Row(
                    children: [
                      LivePulseIndicator(color: overallColor, size: 12),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              status.maintenanceMode
                                  ? 'Scheduled Maintenance'
                                  : overallOk
                                      ? 'All Systems Operational'
                                      : 'Partial Service Disruption',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Latest version: v${status.latestVersion} • Min required: v${status.minRequiredVersion}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: palette.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < entries.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  Builder(builder: (context) {
                    final entry = entries[i];
                    final low = entry.value.toLowerCase();
                    final isIssue = low.contains('down') ||
                        low.contains('degraded') ||
                        low.contains('outage') ||
                        low.contains('maintenance');
                    final dotColor =
                        isIssue ? palette.caution : palette.positive;
                    return DepthCard(
                      child: Row(
                        children: [
                          LivePulseIndicator(color: dotColor, size: 10),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              entry.key,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          Text(
                            entry.value,
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  color: dotColor,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
