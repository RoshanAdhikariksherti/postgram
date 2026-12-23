import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/authentication/widgets/auth_ui.dart';
import 'package:postgram/features/onboarding/repositories/onboarding_preferences_repository.dart';

/// Account verification hub: email verification, SMS phone verification,
/// and verified creator/badge request backed by Firebase Auth + Firestore.
class VerifyAccountScreen extends ConsumerStatefulWidget {
  const VerifyAccountScreen({super.key});

  @override
  ConsumerState<VerifyAccountScreen> createState() =>
      _VerifyAccountScreenState();
}

class _VerifyAccountScreenState extends ConsumerState<VerifyAccountScreen> {
  final _fullNameController = TextEditingController();
  final _linkController = TextEditingController();
  final _notesController = TextEditingController();
  String _category = 'Creator';

  AccountVerificationSnapshot? _snapshot;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _linkController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final snap = await ref
          .read(onboardingPreferencesRepositoryProvider)
          .loadVerificationStatus();
      if (!mounted) return;
      setState(() {
        _snapshot = snap;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _sendVerificationEmail() async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;
    setState(() => _busy = true);
    try {
      await user.sendEmailVerification();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Verification email sent to ${user.email}.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not send email: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitBadgeRequest() async {
    if (_fullNameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your full legal or public name.')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(onboardingPreferencesRepositoryProvider)
          .submitVerificationRequest(
            category: _category,
            fullName: _fullNameController.text,
            referenceLink: _linkController.text,
            notes: _notesController.text,
          );
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Verification request submitted for review.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not submit request: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final snap = _snapshot;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        elevation: 0,
        leading: AuthBackButton(
          onTap: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: const AppBarTitleWithLogo(child: Text('Verify Account')),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh status',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : snap == null || !snap.isSignedIn
              ? Center(
                  child: FilledButton(
                    onPressed: () => context.go('/login'),
                    child: const Text('Sign in to verify account'),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    _statusCard(
                      palette: palette,
                      icon: Icons.mark_email_read_outlined,
                      title: 'Email Verification',
                      subtitle: snap.email.isEmpty
                          ? 'No email linked'
                          : snap.email,
                      verified: snap.emailVerified,
                      actionLabel: snap.emailVerified
                          ? 'Verified'
                          : 'Send Verification Email',
                      onAction: snap.emailVerified || _busy
                          ? null
                          : _sendVerificationEmail,
                    ),
                    const SizedBox(height: 12),
                    _statusCard(
                      palette: palette,
                      icon: Icons.sms_outlined,
                      title: 'Phone SMS Verification',
                      subtitle: snap.phoneNumber.isEmpty
                          ? 'No phone number verified'
                          : snap.phoneNumber,
                      verified: snap.phoneNumber.isNotEmpty,
                      actionLabel: snap.phoneNumber.isNotEmpty
                          ? 'Verified'
                          : 'Verify Phone',
                      onAction: snap.phoneNumber.isNotEmpty || _busy
                          ? null
                          : () async {
                              await context.push('/sms-verify');
                              if (mounted) _load();
                            },
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: palette.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.verified_rounded,
                                  color: palette.brand),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Verified Badge Request',
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              Chip(
                                label: Text(
                                  snap.isVerifiedBadge
                                      ? 'Verified'
                                      : snap.verificationStatus.toUpperCase(),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            value: _category,
                            decoration: const InputDecoration(
                              labelText: 'Category',
                              border: OutlineInputBorder(),
                            ),
                            items: const [
                              DropdownMenuItem(
                                  value: 'Creator', child: Text('Creator')),
                              DropdownMenuItem(
                                  value: 'Athlete', child: Text('Athlete')),
                              DropdownMenuItem(
                                  value: 'Brand', child: Text('Brand / Org')),
                              DropdownMenuItem(
                                  value: 'Public Figure',
                                  child: Text('Public Figure')),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => _category = v);
                            },
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _fullNameController,
                            decoration: const InputDecoration(
                              labelText: 'Full / Public Name',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _linkController,
                            decoration: const InputDecoration(
                              labelText: 'Official Website or Reference URL',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _notesController,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Additional Notes (optional)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: FilledButton(
                              onPressed: _busy ||
                                      snap.isVerifiedBadge ||
                                      snap.verificationStatus == 'pending'
                                  ? null
                                  : _submitBadgeRequest,
                              child: Text(
                                snap.isVerifiedBadge
                                    ? 'Account Verified'
                                    : snap.verificationStatus == 'pending'
                                        ? 'Request Pending Review'
                                        : 'Submit Verification Request',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _statusCard({
    required dynamic palette,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool verified,
    required String actionLabel,
    required VoidCallback? onAction,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Icon(icon, color: verified ? palette.positive : palette.brand),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
                ),
              ],
            ),
          ),
          if (verified)
            Icon(Icons.check_circle_rounded, color: palette.positive)
          else
            TextButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    );
  }
}
