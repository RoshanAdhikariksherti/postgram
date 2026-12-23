import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/core/widgets/app_scaffold.dart';
import 'package:postgram/core/widgets/loading_indicator.dart';
import 'package:postgram/core/design_system/components/empty_states.dart';
import 'package:postgram/features/two_factor_auth/cubits/two_factor_auth_cubit.dart';
import 'package:postgram/features/two_factor_auth/models/two_factor_auth_model.dart';
import 'package:postgram/features/two_factor_auth/widgets/two_factor_app_bar.dart';
import 'package:postgram/features/two_factor_auth/widgets/two_factor_method_selector.dart';

/// Two-Factor Setup Screen - Setup 2FA for the account
class TwoFactorSetupScreen extends StatefulWidget {
  const TwoFactorSetupScreen({super.key});

  static const String routeName = '/settings/two-factor/setup';

  @override
  State<TwoFactorSetupScreen> createState() => _TwoFactorSetupScreenState();
}

class _TwoFactorSetupScreenState extends State<TwoFactorSetupScreen> {
  final _cubit = TwoFactorAuthCubit();
  TwoFactorMethod? _selectedMethod;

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
            showBackButton: true,
            title: 'Setup Two-Factor Authentication',
          ),
          body: BlocConsumer<TwoFactorAuthCubit, TwoFactorAuthState>(
            listener: (context, state) {
              if (state is TwoFactorAuthSetupInProgress) {
                // Navigate to verification screen
                context.push(
                  '/settings/two-factor/verify',
                  extra: {'method': state.method, 'step': state.step},
                );
              } else if (state is TwoFactorAuthError) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(state.message)));
              }
            },
            builder: (context, state) {
              if (state is TwoFactorAuthLoading) {
                return const PostgramLoadingIndicator();
              }

              if (state is TwoFactorAuthEnabled) {
                return _buildAlreadyEnabledState();
              }

              if (state is TwoFactorAuthError) {
                return PostgramErrorState(
                  message: state.message,
                  onRetry: () => _cubit.initialize(),
                );
              }

              return _buildSetupScreen();
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSetupScreen() {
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

            // Method Selection
            Text(
              'Choose Verification Method',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: AppSpacing.sm),

            Text(
              'Select how you want to receive verification codes',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.secondary,
              ),
            ),

            const SizedBox(height: AppSpacing.md),

            // Method Selector
            FutureBuilder<List<TwoFactorMethod>>(
              future: _cubit.getAvailableMethods(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const PostgramLoadingIndicator();
                }

                if (snapshot.hasError) {
                  return PostgramErrorState(
                    message: 'Failed to load available methods',
                    onRetry: () => _cubit.initialize(),
                  );
                }

                final methods = snapshot.data ?? [];
                return TwoFactorMethodSelector(
                  selectedMethod: _selectedMethod,
                  methods: methods,
                  onMethodSelected: (method) {
                    setState(() {
                      _selectedMethod = method;
                    });
                  },
                );
              },
            ),

            const SizedBox(height: AppSpacing.lg),

            // Method Details
            if (_selectedMethod != null) ...[
              _buildMethodDetails(),
              const SizedBox(height: AppSpacing.lg),
            ],

            // Setup Button
            Center(
              child: FilledButton(
                onPressed: _selectedMethod == null ? null : _startSetup,
                style: FilledButton.styleFrom(minimumSize: const Size(200, 50)),
                child: const Text('Continue Setup'),
              ),
            ),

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
                  Icons.security,
                  color: Theme.of(context).colorScheme.primary,
                  size: 24,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'What is Two-Factor Authentication?',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Two-Factor Authentication (2FA) adds an extra layer of security to your account. '
              'In addition to your password, you\'ll need to provide a second form of verification.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'This helps protect your account even if your password is compromised.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMethodDetails() {
    if (_selectedMethod == null) return const SizedBox.shrink();

    final method = _selectedMethod!;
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
                  method.methodIcon,
                  color: Theme.of(context).colorScheme.primary,
                  size: 24,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  method.methodDisplayName,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              method.methodDescription,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            _buildMethodInstructions(method),
          ],
        ),
      ),
    );
  }

  Widget _buildMethodInstructions(TwoFactorMethod method) {
    switch (method) {
      case TwoFactorMethod.totp:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '1. Install an authenticator app (Google Authenticator, Authy, etc.)',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '2. Scan the QR code or enter the setup key',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '3. Enter the 6-digit code from the app to verify',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        );
      case TwoFactorMethod.sms:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '1. Enter your phone number',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '2. Receive a 6-digit code via SMS',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '3. Enter the code to verify your phone',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        );
      case TwoFactorMethod.email:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '1. Verify your email address',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '2. Receive a 6-digit code via email',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '3. Enter the code to verify',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        );
      case TwoFactorMethod.push:
        return Text(
          'Receive push notifications on your trusted devices',
          style: Theme.of(context).textTheme.bodySmall,
        );
      case TwoFactorMethod.backupCodes:
        return Text(
          'Use one-time backup codes for verification',
          style: Theme.of(context).textTheme.bodySmall,
        );
      case TwoFactorMethod.biometric:
        return Text(
          'Use biometric authentication (Face ID, Touch ID, Fingerprint)',
          style: Theme.of(context).textTheme.bodySmall,
        );
      case TwoFactorMethod.securityKey:
        return Text(
          'Use a hardware security key (WebAuthn)',
          style: Theme.of(context).textTheme.bodySmall,
        );
    }
  }

  void _startSetup() {
    if (_selectedMethod != null) {
      _cubit.startSetup(_selectedMethod!);
    }
  }

  Widget _buildAlreadyEnabledState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.check_circle,
            size: 64,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            '2FA Already Enabled',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Two-Factor Authentication is already enabled for your account',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.secondary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Back to Settings'),
              ),
              const SizedBox(width: AppSpacing.md),
              FilledButton(
                onPressed: () {
                  context.push('/settings/two-factor/manage');
                },
                child: const Text('Manage 2FA'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
