import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/sessions_management/repositories/sessions_repository.dart';
import 'package:postgram/features/settings/providers/settings_providers.dart';
import 'package:postgram/features/settings/repositories/settings_repository.dart';
import 'package:postgram/features/two_factor_auth/services/two_factor_auth_service.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// SECURITY SUITE
/// ============================================================================
///
/// - [SecuritySettingsScreen] — live 2FA status, real password change and a
///   real security check over the account.
/// ============================================================================

class SecuritySettingsScreen extends ConsumerStatefulWidget {
  const SecuritySettingsScreen({super.key});

  @override
  ConsumerState<SecuritySettingsScreen> createState() =>
      _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState extends ConsumerState<SecuritySettingsScreen> {
  bool _loginAlerts = true;
  String? _loadError;
  bool _twoFactorEnabled = false;
  int _sessionCount = 0;
  int _trustedDeviceCount = 0;
  bool _checking = false;
  List<String> _checkResults = const [];

  @override
  void initState() {
    super.initState();
    _loadLoginAlerts();
  }

  Future<void> _loadLoginAlerts() async {
    try {
      final raw = await ref.read(settingsRepositoryProvider).loadRawSettings();
      final enabled = await TwoFactorAuthService().isTwoFactorEnabled();
      final sessions = await SessionsRepository().getAllSessions();
      if (!mounted) return;
      setState(() {
        _loginAlerts = raw['loginAlerts'] as bool? ?? true;
        _twoFactorEnabled = enabled;
        _sessionCount = sessions.length;
        _trustedDeviceCount = sessions.where((s) => s.isTrusted).length;
      });
    } catch (error) {
      if (mounted) setState(() => _loadError = error.toString());
    }
  }

  /// Runs a real security check over the account state.
  Future<void> _runSecurityCheck() async {
    setState(() {
      _checking = true;
      _checkResults = const [];
    });
    final results = <String>[];
    try {
      final user = ref.read(authRepositoryProvider).currentUser;
      final enabled = await TwoFactorAuthService().isTwoFactorEnabled();
      final sessions = await SessionsRepository().getAllSessions();
      results.add(user?.emailVerified == true
          ? '• Email address is verified.'
          : '• Email address is not verified yet.');
      results.add(enabled
          ? '• Two-factor authentication is enabled.'
          : '• Two-factor authentication is not enabled.');
      results.add('• ${sessions.length} active session(s) found.');
      results.add(
          '• ${sessions.where((s) => s.isTrusted).length} trusted device(s).');
      results.add(sessions.any((s) => s.revokedAt != null)
          ? '• Some sessions were revoked previously.'
          : '• No revoked sessions detected.');
    } catch (error) {
      results.add('• Security check failed: $error');
    }
    if (!mounted) return;
    setState(() {
      _checking = false;
      _checkResults = results;
    });
  }

  /// Real password change through Firebase Auth.
  Future<void> _changePassword() async {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    String? error;
    final changed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Change password'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: currentController,
                  obscureText: true,
                  decoration:
                      const InputDecoration(labelText: 'Current password'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: newController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'New password'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: confirmController,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: 'Confirm new password'),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!,
                      style: const TextStyle(color: Pk.red, fontSize: 12)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                if (newController.text != confirmController.text) {
                  setDialogState(
                      () => error = 'The new passwords do not match.');
                  return;
                }
                if (newController.text.length < 6) {
                  setDialogState(() => error = 'Use at least 6 characters.');
                  return;
                }
                try {
                  await ref.read(settingsRepositoryProvider).changePassword(
                        currentPassword: currentController.text,
                        newPassword: newController.text,
                      );
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop(true);
                  }
                } catch (e) {
                  setDialogState(() => error = e.toString());
                }
              },
              child: const Text('Update password'),
            ),
          ],
        ),
      ),
    );
    currentController.dispose();
    newController.dispose();
    confirmController.dispose();
    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password updated')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Pk.page(context: context, title: 'Security', children: [
      if (_loadError != null)
        InfoNote(
          text: 'Security settings could not be loaded: $_loadError',
          icon: Icons.cloud_off_outlined,
        ),
      Text(
        'Keep your account safe and in your control.',
        style: TextStyle(color: context.palette.textSecondary, fontSize: 13),
      ),
      const SizedBox(height: 14),
      NavRow(
        icon: Icons.password_rounded,
        title: 'Password',
        subtitle: 'Change your sign-in password.',
        trailing: const StatusPill(label: 'Change', color: Pk.violet),
        onTap: _changePassword,
      ),
      const SizedBox(height: 8),
      NavRow(
        icon: Icons.verified_user_rounded,
        title: 'Two-Factor Authentication',
        subtitle: 'Adds an extra layer of security to your account.',
        trailing: StatusPill(
          label: _twoFactorEnabled ? 'On' : 'Off',
          color: _twoFactorEnabled ? Pk.green : Pk.amber,
        ),
        onTap: () => context.push('/settings/two-factor/manage'),
      ),
      const SizedBox(height: 8),
      NavRow(
        icon: Icons.restore_rounded,
        title: 'Recovery Options',
        subtitle: 'Email, phone and backup codes.',
        onTap: () => context.push('/settings/two-factor/backup-codes'),
      ),
      const SizedBox(height: 8),
      ToggleRow(
        icon: Icons.notification_important_rounded,
        title: 'Login Alerts',
        subtitle:
            'Saved to your account. New sign-ins are listed under Login Activity.',
        value: _loginAlerts,
        onChanged: _saveLoginAlerts,
      ),
      const SizedBox(height: 8),
      NavRow(
        icon: Icons.devices_rounded,
        title: 'Trusted Devices',
        subtitle:
            '$_trustedDeviceCount trusted device(s) can access your account.',
        onTap: () => context.push('/settings/devices'),
      ),
      const SizedBox(height: 8),
      NavRow(
        icon: Icons.schedule_rounded,
        title: 'Active Sessions',
        subtitle: '$_sessionCount active session(s). View and manage them.',
        onTap: () => context.push('/settings/sessions'),
      ),
      const SizedBox(height: 8),
      NavRow(
        icon: Icons.history_rounded,
        title: 'Login Activity',
        subtitle: 'See where and when you signed in.',
        onTap: () => context.push('/settings/login-activity'),
      ),
      const SectionLabel('Security Recommendation'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.tips_and_updates_rounded, color: Pk.amber, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Enable two-factor authentication if you haven’t already. It significantly reduces the risk of unauthorized access.',
                    style: TextStyle(color: context.palette.textSecondary, fontSize: 12, height: 1.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: _twoFactorEnabled ? 'Manage 2FA' : 'Enable 2FA',
              icon: Icons.verified_user_rounded,
              onPressed: () => context.push('/settings/two-factor/setup'),
            ),
          ],
        ),
      ),
      const SectionLabel('Last Security Check'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.info_outline_rounded, color: context.palette.textMuted, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Run a live check of your account security.',
                    style: TextStyle(
                        color: context.palette.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _checkResults.isEmpty
                  ? 'Checks your email verification, 2FA status, sessions and trusted devices.'
                  : _checkResults.join('\n'),
              style: TextStyle(color: context.palette.textMuted, fontSize: 11, height: 1.5),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _checking ? null : _runSecurityCheck,
              style: OutlinedButton.styleFrom(
                foregroundColor: Pk.violet,
                side: const BorderSide(color: Pk.violet),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(_checking ? 'Checking…' : 'Run security check'),
            ),
          ],
        ),
      ),
    ]);
  }

  Future<void> _saveLoginAlerts(bool value) async {
    setState(() => _loginAlerts = value);
    try {
      await ref.read(settingsControllerProvider.notifier).update({
        'loginAlerts': value,
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loginAlerts = !value;
        _loadError = error.toString();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save login-alert preference: $error')),
      );
    }
  }
}
