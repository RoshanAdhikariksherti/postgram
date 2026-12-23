import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:postgram/features/authentication/widgets/auth_ui.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// System permission priming screen shown once during onboarding.
class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen> {
  final Map<Permission, bool> _granted = {
    Permission.notification: false,
    Permission.camera: false,
    Permission.microphone: false,
  };

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    for (final permission in _granted.keys.toList()) {
      final status = await permission.status;
      if (!mounted) return;
      setState(() => _granted[permission] = status.isGranted);
    }
  }

  Future<void> _request(Permission permission) async {
    final status = await permission.request();
    if (!mounted) return;
    setState(() => _granted[permission] = status.isGranted);
    if (status.isPermanentlyDenied) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
              'Permission is disabled in system settings. Opening settings...'),
          action: SnackBarAction(
            label: 'Settings',
            onPressed: openAppSettings,
          ),
        ),
      );
      await openAppSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Make the Most of\nPostgram',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                  letterSpacing: -0.6,
                  color: context.palette.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Choose which optional features you want to enable. You can '
                'continue without granting any permissions. Photos and files '
                'open through the system picker, and location is not read here.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: context.palette.textSecondary,
                ),
              ),
              const SizedBox(height: 28),
              _PermissionCard(
                icon: Icons.contacts_rounded,
                title: 'Find friends from contacts',
                description:
                    'Optionally match phone numbers on this device with Postgram accounts. Contact names and numbers stay on your device.',
                granted: false,
                actionLabel: 'Find friends',
                onAllow: () => context.push('/contact-matches'),
              ),
              const SizedBox(height: 14),
              _PermissionCard(
                icon: Icons.notifications_active_rounded,
                title: 'Notifications',
                description:
                    'Receive messages, likes, comments, and community updates '
                    'instantly.',
                granted: _granted[Permission.notification] ?? false,
                onAllow: () => _request(Permission.notification),
              ),
              const SizedBox(height: 14),
              _PermissionCard(
                icon: Icons.photo_camera_rounded,
                title: 'Camera',
                description:
                    'Allow Postgram to use the camera when you record a photo '
                    'or video. Gallery media is selected through your device picker.',
                granted: _granted[Permission.camera] ?? false,
                onAllow: () => _request(Permission.camera),
              ),
              const SizedBox(height: 14),
              _PermissionCard(
                icon: Icons.mic_rounded,
                title: 'Microphone',
                description:
                    'Record voice messages, participate in voice chats, and '
                    'make high-quality calls.',
                granted: _granted[Permission.microphone] ?? false,
                onAllow: () => _request(Permission.microphone),
              ),
              const SizedBox(height: 24),
              AuthPrimaryButton(
                label: 'Continue',
                onPressed: () => context.go('/home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.granted,
    required this.onAllow,
    this.actionLabel = 'Allow',
  });

  final IconData icon;
  final String title;
  final String description;
  final bool granted;
  final String actionLabel;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.palette.border),
        boxShadow: authCardShadow,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFFF0EAFF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: context.palette.brand, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: context.palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12.8,
                    height: 1.45,
                    color: context.palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                // Action moves under the description so the row never has to
                // fit a long title, a long description and a 48px button side
                // by side on narrow screens or at large text scale.
                granted
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: context.palette.positiveSoft,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_rounded,
                              size: 15,
                              color: context.palette.positive,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Allowed',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: context.palette.positive,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 40),
                        child: ElevatedButton(
                          onPressed: onAllow,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: context.palette.brand,
                            foregroundColor: context.palette.onBrand,
                            elevation: 0,
                            minimumSize: const Size(88, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          child: Text(
                            actionLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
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
}
