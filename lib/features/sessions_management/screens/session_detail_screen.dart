import 'package:postgram/core/theme/design_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/core/widgets/app_scaffold.dart';
import 'package:postgram/core/widgets/loading_indicator.dart';
import 'package:postgram/features/sessions_management/cubits/sessions_cubit.dart';
import 'package:postgram/features/sessions_management/models/session_model.dart';
import 'package:postgram/features/sessions_management/widgets/session_app_bar.dart';

/// Session Detail Screen - Detailed view of a single session
class SessionDetailScreen extends StatefulWidget {
  const SessionDetailScreen({super.key, this.session});

  final SessionModel? session;

  static const String routeName = '/settings/sessions/detail';

  @override
  State<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<SessionDetailScreen> {
  final _cubit = SessionsCubit();
  SessionModel? _session;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _loadSession() async {
    setState(() => _isLoading = true);

    if (widget.session != null) {
      setState(() {
        _session = widget.session;
        _isLoading = false;
      });
      return;
    }

    // If no session in arguments, try to get current session
    _session = await _cubit.getCurrentSession();
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => _cubit,
      child: AppScaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: const SessionsAppBar(
            showBackButton: true,
            title: 'Session Details',
          ),
          body: _isLoading
              ? const PostgramLoadingIndicator()
              : _session == null
              ? _buildEmptyState()
              : _buildContent(),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.device_unknown,
            size: 64,
            color: context.palette.textMuted,
          ),
          const SizedBox(height: AppSpacing.md),
          const Text('Session Not Found'),
        ],
      ),
    );
  }

  Widget _buildContent() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeaderCard(),
          const SizedBox(height: AppSpacing.md),
          _buildDeviceInfoCard(),
          const SizedBox(height: AppSpacing.md),
          _buildSessionInfoCard(),
          const SizedBox(height: AppSpacing.md),
          _buildSecurityInfoCard(),
          const SizedBox(height: AppSpacing.md),
          _buildActionsCard(),
        ],
      ),
    );
  }

  Widget _buildHeaderCard() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  _getDeviceIcon(_session!.deviceType),
                  size: 40,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _session!.deviceName,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        _session!.platform,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).disabledColor,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_session!.isCurrent)
                  Chip(
                    label: const Text('Current'),
                    backgroundColor: context.palette.positive.withValues(
                      alpha: 0.2,
                    ),
                    labelStyle: TextStyle(color: context.palette.positive),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceInfoCard() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoSectionTitle('Device Information'),
            const SizedBox(height: AppSpacing.sm),
            _buildInfoRow(
              Icons.device_unknown,
              'Device ID',
              _session!.deviceId,
            ),
            _buildInfoRow(Icons.computer, 'Device Type', _session!.deviceType),
            _buildInfoRow(Icons.phone_iphone, 'Platform', _session!.platform),
            _buildInfoRow(Icons.devices, 'User Agent', _session!.userAgent),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionInfoCard() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoSectionTitle('Session Information'),
            const SizedBox(height: AppSpacing.sm),
            _buildInfoRow(Icons.person, 'User', _session!.userDisplayName),
            _buildInfoRow(Icons.email, 'Email', _session!.userEmail),
            _buildInfoRow(
              Icons.calendar_today,
              'Created',
              _formatDate(_session!.createdAt),
            ),
            _buildInfoRow(
              Icons.update,
              'Last Active',
              _formatDate(_session!.lastActiveAt),
            ),
            if (_session!.expiresAt != null)
              _buildInfoRow(
                Icons.timer,
                'Expires',
                _formatDate(_session!.expiresAt!),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSecurityInfoCard() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoSectionTitle('Session Metadata'),
            const SizedBox(height: AppSpacing.sm),
            _buildInfoRow(
              Icons.security,
              'Trusted flag',
              _session!.isTrusted ? 'Set (metadata only)' : 'Not set',
            ),
            _buildInfoRow(
              Icons.history,
              'Record status',
              _session!.isRevoked
                  ? 'Ended'
                  : _session!.isExpiredAt(DateTime.now())
                  ? 'Expired'
                  : 'Active record',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionsCard() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoSectionTitle('Actions'),
            const SizedBox(height: AppSpacing.sm),

            ListTile(
              leading: Icon(
                Icons.edit_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: const Text('Rename Device Record'),
              subtitle: const Text('Update the display label for this device'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: _onRenameTap,
            ),

            const Divider(height: 0),

            // Trust/Untrust action
            ListTile(
              leading: Icon(
                _session!.isTrusted ? Icons.security : Icons.lock_open,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(
                _session!.isTrusted ? 'Clear Trusted Flag' : 'Set Trusted Flag',
              ),
              subtitle: const Text(
                'Metadata only. This flag does not change sign-in or 2FA enforcement.',
              ),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => _onTrustTap(),
            ),

            const Divider(height: 0),

            // This marks the app's session record; Firebase Auth cannot revoke
            // a single remote refresh session from this client.
            ListTile(
              leading: Icon(Icons.delete, color: context.palette.negative),
              title: Text(
                'Mark Record Ended',
                style: TextStyle(color: context.palette.negative),
              ),
              subtitle: const Text(
                'Updates this record only; it does not sign out the device.',
              ),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => _onRevokeTap(),
            ),

            // Sign out action
            if (_session!.isCurrent)
              Column(
                children: [
                  const Divider(height: 0),
                  ListTile(
                    leading: Icon(Icons.logout, color: context.palette.caution),
                    title: Text(
                      'Sign Out',
                      style: TextStyle(color: context.palette.caution),
                    ),
                    subtitle: const Text('Sign out from this device'),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    onTap: () => _onSignOutTap(),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoSectionTitle(String title) {
    return Text(
      title,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Theme.of(context).disabledColor),
          const SizedBox(width: AppSpacing.md),
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).disabledColor,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium,
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }

  IconData _getDeviceIcon(String deviceType) {
    switch (deviceType) {
      case 'mobile':
        return Icons.phone_iphone;
      case 'tablet':
        return Icons.tablet;
      case 'desktop':
        return Icons.desktop_windows;
      case 'web':
        return Icons.language;
      default:
        return Icons.device_unknown;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} '
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}:${date.second.toString().padLeft(2, '0')}';
  }

  Future<void> _onRenameTap() async {
    final current = _session;
    if (current == null) return;
    final controller = TextEditingController(text: current.deviceName);
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rename device record'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(labelText: 'Device name'),
          textCapitalization: TextCapitalization.words,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    final trimmed = newName?.trim() ?? '';
    if (trimmed.isEmpty || trimmed == current.deviceName || !mounted) return;
    try {
      final updated = current.copyWith(deviceName: trimmed);
      await _cubit.updateSession(updated);
      if (mounted) {
        setState(() => _session = updated);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Device record renamed')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not rename device record: $error')),
        );
      }
    }
  }

  void _onTrustTap() {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            _session!.isTrusted ? 'Clear Trusted Flag' : 'Set Trusted Flag',
          ),
          content: const Text(
            'This changes metadata on the session record only. Login and two-factor enforcement do not read this flag.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.of(context).pop();
                await _cubit.trustDevice(
                  _session!.id,
                  trusted: !_session!.isTrusted,
                );

                // Update local session state
                setState(() {
                  _session = _session!.copyWith(
                    isTrusted: !_session!.isTrusted,
                  );
                });
              },
              child: Text(_session!.isTrusted ? 'Clear flag' : 'Set flag'),
            ),
          ],
        );
      },
    );
  }

  void _onRevokeTap() {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Mark Record Ended'),
          content: Text(
            _session!.isCurrent
                ? 'Use Sign Out to close the Firebase Auth session on this device.'
                : 'This only ends the stored record. The remote device may remain signed in.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            if (!_session!.isCurrent)
              FilledButton(
                onPressed: () async {
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  await _cubit.revokeSession(_session!.id);
                  if (!mounted) return;
                  navigator.pop(); // Go back
                },
                style: FilledButton.styleFrom(
                  backgroundColor: context.palette.negative,
                  foregroundColor: context.palette.onBrand,
                ),
                child: const Text('Mark Ended'),
              ),
          ],
        );
      },
    );
  }

  void _onSignOutTap() {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Sign Out'),
          content: const Text(
            'Are you sure you want to sign out from this device? You will need to sign in again.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final router = GoRouter.of(context);
                final messenger = ScaffoldMessenger.of(context);
                Navigator.of(context).pop();
                try {
                  await AuthRepository(null).signOut();
                  router.go('/login');
                } catch (_) {
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Could not sign out from this device.'),
                    ),
                  );
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: context.palette.negative,
                foregroundColor: context.palette.onBrand,
              ),
              child: const Text('Sign Out'),
            ),
          ],
        );
      },
    );
  }
}
