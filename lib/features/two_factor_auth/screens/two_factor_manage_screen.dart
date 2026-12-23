import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/core/widgets/app_scaffold.dart';
import 'package:postgram/core/widgets/loading_indicator.dart';
import 'package:postgram/core/design_system/components/empty_states.dart';
import 'package:postgram/core/widgets/settings_tile.dart';
import 'package:postgram/features/two_factor_auth/cubits/two_factor_auth_cubit.dart';
import 'package:postgram/features/two_factor_auth/models/two_factor_auth_model.dart';
import 'package:postgram/features/two_factor_auth/widgets/two_factor_app_bar.dart';

/// Two-Factor Manage Screen - Manage 2FA settings
class TwoFactorManageScreen extends StatefulWidget {
  const TwoFactorManageScreen({super.key});

  static const String routeName = '/settings/two-factor/manage';

  @override
  State<TwoFactorManageScreen> createState() => _TwoFactorManageScreenState();
}

class _TwoFactorManageScreenState extends State<TwoFactorManageScreen> {
  final _cubit = TwoFactorAuthCubit();
  TwoFactorAuthModel? _twoFactor;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _loadData() async {
    await _cubit.initialize();
    _twoFactor = await _cubit.getTwoFactorAuth();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => _cubit,
      child: AppScaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: const TwoFactorAppBar(
            showBackButton: true,
            title: 'Manage Two-Factor Authentication',
          ),
          body: BlocConsumer<TwoFactorAuthCubit, TwoFactorAuthState>(
            listener: (context, state) {
              if (state is TwoFactorAuthError) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(state.message)));
              }
            },
            builder: (context, state) {
              if (state is TwoFactorAuthLoading && _twoFactor == null) {
                return const PostgramLoadingIndicator();
              }

              if (state is TwoFactorAuthError && _twoFactor == null) {
                return PostgramErrorState(
                  message: state.message,
                  onRetry: _loadData,
                );
              }

              return _buildManageScreen();
            },
          ),
        ),
      ),
    );
  }

  Widget _buildManageScreen() {
    final isEnabled =
        _twoFactor?.isEnabled == true ||
        (_twoFactor?.status == TwoFactorStatus.locked &&
            _twoFactor?.enabledAt != null);
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Two-Factor Authentication',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Add another layer of security to your Postgram account.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            _buildSecurityStatusCard(isEnabled),
            _buildSectionHeader('Authentication Methods'),
            _buildMethodSection(isEnabled),
            _buildSectionHeader('Authenticator App Setup'),
            _buildSetupCard(isEnabled),
            _buildSectionHeader('Backup Codes'),
            _buildBackupCodesSection(),
            _buildSectionHeader('Recovery Instructions'),
            _buildRecoveryCard(),
            if (isEnabled) ...[
              _buildSectionHeader('Actions'),
              _buildActionsSection(),
            ],
            _buildSafetyBanner(),
          ],
        ),
      ),
    );
  }

  Widget _buildSecurityStatusCard(bool isEnabled) {
    final color = isEnabled ? Colors.green : Theme.of(context).disabledColor;
    final status = _twoFactor?.isLocked == true
        ? 'Temporarily locked'
        : isEnabled
        ? '2FA enabled'
        : '2FA not enabled';
    return Container(
      margin: const EdgeInsets.all(AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: .45),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: Theme.of(
              context,
            ).colorScheme.primary.withValues(alpha: .12),
            child: Icon(
              Icons.shield_outlined,
              size: 32,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SECURITY STATUS',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .6,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        status,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      isEnabled ? Icons.check_circle : Icons.info_outline,
                      size: 18,
                      color: color,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  isEnabled
                      ? 'Authenticator app is protecting this account.'
                      : 'Set up an authenticator app to protect this account.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildMethodSection(bool isEnabled) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      elevation: 0,
      child: Column(
        children: [
          _buildMethodTile(
            icon: Icons.qr_code_2,
            title: 'Authenticator App',
            description:
                'Use Google Authenticator, Authy, or another TOTP app.',
            status: _twoFactor?.isLocked == true
                ? 'Locked'
                : isEnabled
                ? 'Enabled'
                : 'Not set up',
            action: isEnabled ? null : 'Configure',
            onPressed: isEnabled
                ? null
                : () => context.push('/settings/two-factor/setup'),
          ),
          const Divider(height: 1, indent: 68),
          _buildMethodTile(
            icon: Icons.sms_outlined,
            title: 'SMS Verification',
            description: 'SMS code delivery is not configured in this build.',
            status: 'Unavailable',
          ),
          const Divider(height: 1, indent: 68),
          _buildMethodTile(
            icon: Icons.email_outlined,
            title: 'Email Verification',
            description: 'Email code delivery is not configured in this build.',
            status: 'Unavailable',
          ),
        ],
      ),
    );
  }

  Widget _buildMethodTile({
    required IconData icon,
    required String title,
    required String description,
    required String status,
    String? action,
    VoidCallback? onPressed,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 14,
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            child: Icon(icon, color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(description, style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 5),
                Text(
                  status,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: status == 'Enabled'
                        ? Colors.green
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (action != null)
            TextButton(onPressed: onPressed, child: Text(action)),
        ],
      ),
    );
  }

  Widget _buildSetupCard(bool isEnabled) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      elevation: 0,
      child: SettingsTile(
        leading: const Icon(Icons.phone_android),
        title: const Text('Authenticator App Setup'),
        subtitle: Text(
          isEnabled
              ? 'Authenticator app is configured for this account.'
              : 'Scan a QR code or enter a setup key manually.',
        ),
        trailing: isEnabled
            ? const Icon(Icons.verified, color: Colors.green)
            : FilledButton(
                onPressed: () => context.push('/settings/two-factor/setup'),
                child: const Text('Configure'),
              ),
        onTap: isEnabled
            ? null
            : () => context.push('/settings/two-factor/setup'),
      ),
    );
  }

  Widget _buildBackupCodesSection() {
    return FutureBuilder<int>(
      future: _cubit.getRemainingBackupCodesCount(),
      builder: (context, snapshot) {
        final remainingCount = snapshot.data ?? 0;
        final canManageCodes =
            _twoFactor?.status == TwoFactorStatus.enabled ||
            (_twoFactor?.status == TwoFactorStatus.locked &&
                _twoFactor?.enabledAt != null);
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          elevation: 0,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    const Icon(Icons.key),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Backup Codes',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '$remainingCount codes remaining',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: canManageCodes
                          ? () => _showRegenerateBackupCodesDialog()
                          : () => context.push('/settings/two-factor/setup'),
                      child: Text(
                        canManageCodes ? 'Generate new' : 'Configure',
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Text(
                  'Codes are shown only when generated. Save them privately; they cannot be viewed again.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRecoveryCard() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      elevation: 0,
      child: SettingsTile(
        leading: const Icon(Icons.shield_outlined),
        title: const Text('Recovery Instructions'),
        subtitle: const Text(
          'Self-service 2FA recovery is not configured yet.',
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: () => showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Recovering your account'),
            content: const Text(
              'Save backup codes somewhere private. Email/SMS recovery and account recovery are not connected yet. If you lose your authenticator, contact account support before signing out.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Got it'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSafetyBanner() {
    return Container(
      margin: const EdgeInsets.all(AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: .5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.info, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Keep your account safe. Store backup codes in a private place and never share them.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionsSection() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      elevation: 0,
      child: Column(
        children: [
          SettingsTile(
            leading: const Icon(Icons.delete, color: Colors.orange),
            title: const Text(
              'Disable 2FA',
              style: TextStyle(color: Colors.orange),
            ),
            subtitle: const Text('Remove two-factor authentication'),
            onTap: () => _showDisableDialog(),
          ),
        ],
      ),
    );
  }

  Future<String?> _promptForAuthenticatorCode({
    required String title,
    required String message,
    required String actionLabel,
  }) async {
    final controller = TextEditingController();
    try {
      return await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(message),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Authenticator code',
                  hintText: '000000',
                  counterText: '',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final code = controller.text.trim();
                if (RegExp(r'^\d{6}$').hasMatch(code)) {
                  Navigator.of(dialogContext).pop(code);
                }
              },
              child: Text(actionLabel),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _showRegenerateBackupCodesDialog() async {
    final code = await _promptForAuthenticatorCode(
      title: 'Regenerate Backup Codes',
      message:
          'Enter your current authenticator code. Existing backup codes will be invalidated.',
      actionLabel: 'Regenerate',
    );
    if (code != null) await _regenerateBackupCodes(code);
  }

  Future<void> _regenerateBackupCodes(String code) async {
    try {
      final newCodes = await _cubit.regenerateBackupCodes(code: code);

      if (!mounted) return;
      if (newCodes.isNotEmpty) {
        // Navigate to backup codes screen
        context.push(
          '/settings/two-factor/backup-codes',
          extra: {
            'backupCodes': newCodes,
            'step': TwoFactorSetupStep.saveBackupCodes,
          },
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to regenerate backup codes: $e')),
      );
    }
  }

  Future<void> _showDisableDialog() async {
    final code = await _promptForAuthenticatorCode(
      title: 'Disable Two-Factor Authentication',
      message: 'Enter your authenticator code to confirm disabling 2FA.',
      actionLabel: 'Disable 2FA',
    );
    if (code != null) await _disableTwoFactor(code);
  }

  Future<void> _disableTwoFactor(String code) async {
    try {
      await _cubit.disableTwoFactorAuth(code: code);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Two-Factor Authentication disabled')),
      );

      // Reset to the 2FA setup screen after disabling.
      context.go('/settings/two-factor/setup');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to disable 2FA: $e')));
    }
  }
}
