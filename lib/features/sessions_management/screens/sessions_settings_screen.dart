import 'package:flutter/material.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/core/widgets/app_scaffold.dart';
import 'package:postgram/features/sessions_management/services/sessions_service.dart';
import 'package:postgram/features/sessions_management/widgets/session_app_bar.dart';

/// Settings and supported maintenance actions for session records.
class SessionsSettingsScreen extends StatefulWidget {
  const SessionsSettingsScreen({super.key});

  static const String routeName = '/settings/sessions/settings';

  @override
  State<SessionsSettingsScreen> createState() => _SessionsSettingsScreenState();
}

class _SessionsSettingsScreenState extends State<SessionsSettingsScreen> {
  final _service = SessionsService();
  bool _isClearing = false;

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const SessionsAppBar(
          showBackButton: true,
          title: 'Session Settings',
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            _buildInfoCard(
              context,
              icon: Icons.timer_outlined,
              title: 'Session timeout',
              body:
                  'Custom inactivity timeouts are not enforced by this app. Firebase Auth controls token lifetime.',
            ),
            const SizedBox(height: AppSpacing.md),
            _buildInfoCard(
              context,
              icon: Icons.security_outlined,
              title: 'Trusted devices',
              body:
                  'The trusted flag is stored as record metadata. It does not bypass two-factor checks or change sign-in behavior.',
            ),
            const SizedBox(height: AppSpacing.md),
            _buildInfoCard(
              context,
              icon: Icons.notifications_outlined,
              title: 'Session notifications',
              body:
                  'New-session and session-ended notification preferences are not connected yet.',
            ),
            const SizedBox(height: AppSpacing.md),
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Record maintenance',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Remove records whose stored expiration time has passed. This does not sign out or affect any device.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FilledButton.icon(
                      onPressed: _isClearing ? null : _clearExpiredRecords,
                      icon: _isClearing
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.delete_sweep_outlined),
                      label: Text(
                        _isClearing ? 'Clearing…' : 'Clear Expired Records',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String body,
  }) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(body, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _clearExpiredRecords() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear expired records?'),
        content: const Text(
          'This permanently removes session records whose saved expiry has passed. It does not sign out any device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Clear Records'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isClearing = true);
    try {
      final count = await _service.deleteExpiredSessions();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Removed $count expired session record(s).')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not clear expired records: $error')),
      );
    } finally {
      if (mounted) setState(() => _isClearing = false);
    }
  }
}
