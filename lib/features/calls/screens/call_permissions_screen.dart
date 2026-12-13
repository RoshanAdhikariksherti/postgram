import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Call permissions: Microphone / Camera / Notifications / Bluetooth access.
/// Colours come from the active palette so light, dark and OLED all work.
class CallPermissionsScreen extends StatefulWidget {
  const CallPermissionsScreen({super.key});

  @override
  State<CallPermissionsScreen> createState() => _CallPermissionsScreenState();
}

class _CallPermissionsScreenState extends State<CallPermissionsScreen> {
  bool _mic = false;
  bool _cam = false;
  bool _notifications = false;
  bool _bluetooth = false;

  @override
  void initState() {
    super.initState();
    _loadInitialStatuses();
  }

  Future<void> _loadInitialStatuses() async {
    try {
      final results = await Future.wait([
        Permission.microphone.status,
        Permission.camera.status,
        Permission.notification.status,
        Permission.bluetoothConnect.status,
      ]);
      if (!mounted) return;
      setState(() {
        _mic = results[0].isGranted || results[0].isLimited;
        _cam = results[1].isGranted || results[1].isLimited;
        _notifications = results[2].isGranted || results[2].isLimited;
        _bluetooth = results[3].isGranted || results[3].isLimited;
      });
    } catch (_) {
      // Keep defaults on platforms without permission_handler support.
    }
  }

  Future<void> _request(
      Permission permission, ValueChanged<bool> update) async {
    try {
      final result = await permission.request();
      if (mounted) update(result.isGranted || result.isLimited);
    } catch (_) {
      if (mounted) update(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(Icons.arrow_back_rounded, color: p.textPrimary),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Call Permissions',
            style: TextStyle(
              color: p.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              _hero(context),
              const SizedBox(height: 18),
              _permissionTile(
                context,
                icon: Icons.mic_rounded,
                title: 'Microphone Access',
                subtitle: 'Required to speak during voice and video calls',
                granted: _mic,
                onEnable: () => _request(Permission.microphone, (value) {
                  setState(() => _mic = value);
                }),
              ),
              _permissionTile(
                context,
                icon: Icons.videocam_rounded,
                title: 'Camera Access',
                subtitle: 'Required for video calling',
                granted: _cam,
                onEnable: () => _request(Permission.camera, (value) {
                  setState(() => _cam = value);
                }),
              ),
              _permissionTile(
                context,
                icon: Icons.notifications_rounded,
                title: 'Notifications',
                subtitle: 'Receive incoming call alerts',
                granted: _notifications,
                onEnable: () => _request(Permission.notification, (value) {
                  setState(() => _notifications = value);
                }),
              ),
              _permissionTile(
                context,
                icon: Icons.bluetooth_rounded,
                title: 'Bluetooth Access',
                subtitle: 'Connect to audio devices where supported',
                granted: _bluetooth,
                onEnable: () =>
                    _request(Permission.bluetoothConnect, (value) {
                  setState(() => _bluetooth = value);
                }),
              ),
              const SizedBox(height: 16),
              _privacyNote(context),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    if (!_mic) {
                      await _request(Permission.microphone, (value) {
                        setState(() => _mic = value);
                      });
                    }
                    if (!_cam) {
                      await _request(Permission.camera, (value) {
                        setState(() => _cam = value);
                      });
                    }
                    if (context.mounted && _mic) context.pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: p.brand,
                    foregroundColor: p.onBrand,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Continue',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hero(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [p.brand, p.brandContainer],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Icon(Icons.mic_rounded, color: p.onBrand, size: 42),
          const SizedBox(height: 12),
          Text(
            'Set up your calling experience',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: p.onBrand,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Grant the permissions below so you can make and receive calls and connect with your friends and community on Postgram.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: p.onBrand.withValues(alpha: 0.85),
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _privacyNote(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.brandSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.shield_rounded, color: p.brand, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Your Privacy Matters. Permissions are used only for their intended calling features and never access your data for other purposes.',
              style: TextStyle(color: p.textSecondary, fontSize: 11.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _permissionTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool granted,
    required VoidCallback onEnable,
  }) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: p.brandSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: p.brand, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(color: p.textSecondary, fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (granted)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: p.positiveSoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_rounded, color: p.positive, size: 14),
                  const SizedBox(width: 4),
                  Text(
                    'Granted',
                    style: TextStyle(
                      color: p.positive,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            )
          else
            TextButton(
              onPressed: onEnable,
              style: TextButton.styleFrom(
                backgroundColor: p.brandSoft,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                'Enable',
                style: TextStyle(
                  color: p.brand,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
