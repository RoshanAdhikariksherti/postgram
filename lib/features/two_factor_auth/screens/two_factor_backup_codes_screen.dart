import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/core/widgets/app_scaffold.dart';
import 'package:postgram/features/two_factor_auth/cubits/two_factor_auth_cubit.dart';
import 'package:postgram/features/two_factor_auth/models/two_factor_auth_model.dart';
import 'package:postgram/features/two_factor_auth/widgets/two_factor_app_bar.dart';

/// Two-Factor Backup Codes Screen - Display and manage backup codes
class TwoFactorBackupCodesScreen extends StatefulWidget {
  final List<String> backupCodes;
  final TwoFactorSetupStep step;

  const TwoFactorBackupCodesScreen({
    super.key,
    required this.backupCodes,
    required this.step,
  });

  static const String routeName = '/settings/two-factor/backup-codes';

  @override
  State<TwoFactorBackupCodesScreen> createState() =>
      _TwoFactorBackupCodesScreenState();
}

class _TwoFactorBackupCodesScreenState
    extends State<TwoFactorBackupCodesScreen> {
  final _cubit = TwoFactorAuthCubit();
  bool _codesCopied = false;
  bool _codesSaved = false;

  @override
  void initState() {
    super.initState();
    _cubit.initialize();
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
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
            showBackButton: false,
            title: 'Backup Codes',
          ),
          body: _buildBackupCodesScreen(),
        ),
      ),
    );
  }

  Widget _buildBackupCodesScreen() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Description
            _buildDescriptionCard(),

            const SizedBox(height: AppSpacing.lg),

            // Warning
            _buildWarningCard(),

            const SizedBox(height: AppSpacing.lg),

            // Backup Codes
            _buildBackupCodesCard(),

            const SizedBox(height: AppSpacing.lg),

            // Actions
            _buildActions(),

            const SizedBox(height: AppSpacing.md),
          ],
        ),
      ),
    );
  }

  Widget _buildDescriptionCard() {
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.key,
                  color: Theme.of(context).colorScheme.primary,
                  size: 24,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Backup Codes',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Backup codes are one-time use codes that you can use to access your account '
              'if you lose your device or can\'t receive verification codes.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWarningCard() {
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Icon(
              Icons.warning,
              color: Theme.of(context).colorScheme.error,
              size: 24,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Store these codes in a safe place. Each code can only be used once.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBackupCodesCard() {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your Backup Codes',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '${widget.backupCodes.length} codes available',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.secondary,
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Codes Grid
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 2.5,
              crossAxisSpacing: AppSpacing.sm,
              mainAxisSpacing: AppSpacing.sm,
              children: widget.backupCodes
                  .asMap()
                  .entries
                  .map((entry) => _buildCodeItem(entry.key + 1, entry.value))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCodeItem(int index, String code) {
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$index',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.secondary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              code,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontFamily: 'monospace',
                letterSpacing: 1,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActions() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: _copyCodes,
                style: FilledButton.styleFrom(
                  backgroundColor: _codesCopied
                      ? Theme.of(context).colorScheme.primaryContainer
                      : null,
                  foregroundColor: _codesCopied
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(_codesCopied ? Icons.check : Icons.content_copy),
                    const SizedBox(width: AppSpacing.xs),
                    Text(_codesCopied ? 'Copied!' : 'Copy All Codes'),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        CheckboxListTile(
          title: const Text('I have saved my backup codes in a safe place'),
          value: _codesSaved,
          onChanged: (value) {
            setState(() {
              _codesSaved = value ?? false;
            });
          },
          controlAffinity: ListTileControlAffinity.leading,
          secondary: Icon(
            _codesSaved ? Icons.check_circle : Icons.radio_button_unchecked,
            color: _codesSaved
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).disabledColor,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Center(
          child: FilledButton(
            onPressed: _codesSaved ? _completeSetup : null,
            style: FilledButton.styleFrom(minimumSize: const Size(200, 50)),
            child: const Text('Complete Setup'),
          ),
        ),
      ],
    );
  }

  Future<void> _copyCodes() async {
    await Clipboard.setData(ClipboardData(text: widget.backupCodes.join('\n')));
    if (!mounted) return;

    setState(() {
      _codesCopied = true;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Backup codes copied to clipboard')),
    );

    // Reset copied state after 2 seconds
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _codesCopied = false;
        });
      }
    });
  }

  Future<void> _completeSetup() async {
    await _cubit.completeSetupWithBackupCodes();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Two-Factor Authentication setup complete!'),
      ),
    );
    context.go('/settings/two-factor/manage');
  }
}
