import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/calls/repositories/call_repository.dart';
import 'package:postgram/features/calls/repositories/call_settings_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/features/video_calling/screens/one_to_one_call_screen.dart';
import 'package:postgram/features/voice_calling/services/call_ringtone_service.dart';
import 'package:postgram/features/voice_calling/services/signaling_client.dart';
import 'package:postgram/shared/models/user_profile.dart';

/// Incoming-call screen styled after UIUX `x (21).png` and `x (34).png`.
/// Accept and decline actions control the authenticated signaling session.
/// Colors come from the active theme palette so it follows light/dark mode.
class IncomingCallScreen extends ConsumerStatefulWidget {
  const IncomingCallScreen({
    super.key,
    required this.callId,
    required this.callerUid,
    this.isVideo = true,
  });

  final String callId;
  final String callerUid;
  final bool isVideo;

  @override
  ConsumerState<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends ConsumerState<IncomingCallScreen> {
  static const _acceptColor = Color(0xFF22C55E);
  static const _declineColor = Color(0xFFEF4444);
  final _signal = SignalingClient.instance;
  late final Future<UserProfile?> _callerProfile;
  bool _busy = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _callerProfile = ref
        .read(profileRepositoryProvider)
        .getUserProfile(widget.callerUid);
    _signal.onCallEnded = _handleRemoteEnd;
    _signal.onCallMissed = _handleRemoteMissed;
    _signal.onCallBusy = _handleRemoteBusy;
    _signal.onDisconnected = _handleDisconnected;
    unawaited(_configureIncomingCall());
  }

  Future<void> _configureIncomingCall() async {
    final settings = ref.read(callSettingsRepositoryProvider);
    try {
      final calleeUid = FirebaseAuth.instance.currentUser?.uid ?? '';
      final allowed = await settings.isCallerAllowed(
        calleeUid: calleeUid,
        callerUid: widget.callerUid,
      );
      if (!allowed) {
        await _decline();
        return;
      }
    } catch (_) {
      // Firestore call-create rules remain the authoritative privacy check.
    }

    var preferences = CallSettingsRepository.defaults;
    try {
      preferences = await settings.load();
    } catch (_) {}
    if (!mounted || _finished) return;

    if (preferences['incomingNotifications'] ?? true) {
      CallRingtoneService.instance.startIncomingRing();
    } else {
      await CallRingtoneService.instance.stop();
    }

    if (preferences['autoAnswer'] == true) {
      final caller = await _callerProfile;
      if (mounted && !_finished) _accept(caller);
    }
  }

  void _handleRemoteEnd(String callId) {
    if (callId == widget.callId) _closeIncoming('Call ended');
  }

  void _handleRemoteMissed(String callId) {
    if (callId != widget.callId) return;
    unawaited(
      ref.read(callRepositoryProvider).markMissed(callId).catchError((_) {}),
    );
    _closeIncoming('Call missed');
  }

  void _handleRemoteBusy(String callId) {
    if (callId != widget.callId) return;
    unawaited(
      ref.read(callRepositoryProvider).markDeclined(callId).catchError((_) {}),
    );
    _closeIncoming('Caller is busy');
  }

  void _handleDisconnected() => _closeIncoming('Signaling disconnected');

  void _closeIncoming(String message) {
    if (_finished || !mounted) return;
    _finished = true;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
    if (context.canPop()) context.pop();
  }

  Future<void> _decline() async {
    if (_busy || _finished) return;
    await CallRingtoneService.instance.stop();
    if (!mounted) return;
    setState(() => _busy = true);
    _signal.rejectCall(widget.callId);
    try {
      await FirebaseFirestore.instance
          .collection('calls')
          .doc(widget.callId)
          .collection('signals')
          .doc('session')
          .set({'status': 'declined'}, SetOptions(merge: true));
    } catch (_) {}
    try {
      await ref.read(callRepositoryProvider).markDeclined(widget.callId);
    } catch (_) {
      // Signaling still declines the call if the history record is unavailable.
    }
    if (!mounted) return;
    _finished = true;
    context.pop();
  }

  Future<void> _accept(UserProfile? caller) async {
    if (_busy || _finished) return;
    CallRingtoneService.instance.stop();
    final name = caller?.displayName ?? widget.callerUid;
    final photo = caller?.photoUrl;
    _finished = true;
    _signal.acceptCall(widget.callId);
    FirebaseFirestore.instance
        .collection('calls')
        .doc(widget.callId)
        .collection('signals')
        .doc('session')
        .set({'status': 'accepted'}, SetOptions(merge: true))
        .catchError((_) {});
    try {
      final callSnap = await FirebaseFirestore.instance
          .collection('calls')
          .doc(widget.callId)
          .get();
      final callData = callSnap.data();
      final isGroup = callData?['isGroupCall'] == true;
      final roomId = callData?['roomId']?.toString() ?? '';
      if (isGroup && roomId.isNotEmpty && mounted) {
        context.pushReplacement(
          '/calls/group',
          extra: {
            'roomId': roomId,
            'name': callData?['groupName']?.toString() ?? 'Group call',
            'video': widget.isVideo,
          },
        );
        return;
      }
    } catch (_) {}
    if (!mounted) return;
    context.pushReplacement(
      '/call/${Uri.encodeComponent(widget.callId)}',
      extra: {
        'targetUid': widget.callerUid,
        'targetName': name,
        'targetPhotoUrl': photo,
        'isVideo': widget.isVideo,
        'isIncoming': true,
      },
    );
  }

  @override
  void dispose() {
    CallRingtoneService.instance.stop();
    if (!_finished) {
      _signal.onCallEnded = null;
      _signal.onCallMissed = null;
      _signal.onCallBusy = null;
      _signal.onDisconnected = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final avatarRadius = (MediaQuery.sizeOf(context).height * 0.11).clamp(
      48.0,
      78.0,
    );

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: palette.background,
        body: SafeArea(
          child: FutureBuilder<UserProfile?>(
            future: _callerProfile,
            builder: (context, snapshot) {
              final caller = snapshot.data;
              final name = caller?.displayName ?? 'Postgram user';
              final photo = caller?.photoUrl;
              return Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.15),
                    radius: 0.9,
                    colors: [palette.brandSoft, palette.background],
                  ),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(
                            Icons.lock_outline_rounded,
                            color: palette.textSecondary,
                            size: 17,
                          ),
                          const SizedBox(width: 7),
                          Text(
                            'Postgram call',
                            style: TextStyle(color: palette.textSecondary),
                          ),
                          const Spacer(),
                          Icon(
                            widget.isVideo
                                ? Icons.videocam_outlined
                                : Icons.call_outlined,
                            color: palette.textSecondary,
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Text(
                      widget.isVideo
                          ? 'Incoming video call'
                          : 'Incoming voice call',
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: palette.brand.withValues(alpha: 0.75),
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: palette.brand.withValues(alpha: 0.4),
                            blurRadius: 36,
                            spreadRadius: 6,
                          ),
                        ],
                      ),
                      child: CircleAvatar(
                        radius: avatarRadius,
                        backgroundColor: palette.subtle,
                        backgroundImage: photo == null || photo.isEmpty
                            ? null
                            : NetworkImage(photo),
                        child: photo == null || photo.isEmpty
                            ? Icon(
                                Icons.person_rounded,
                                color: palette.textSecondary,
                                size: avatarRadius * 0.85,
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        name,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(32, 0, 32, 36),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _action(
                            context,
                            icon: Icons.call_end_rounded,
                            color: _declineColor,
                            label: 'Decline',
                            onTap: _busy ? null : _decline,
                          ),
                          _action(
                            context,
                            icon: widget.isVideo
                                ? Icons.videocam_rounded
                                : Icons.call_rounded,
                            color: _acceptColor,
                            label: 'Accept',
                            onTap: _busy ? null : () => _accept(caller),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _action(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback? onTap,
  }) => Column(
    children: [
      GestureDetector(
        onTap: onTap,
        child: Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: onTap == null ? color.withValues(alpha: 0.5) : color,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.35),
                blurRadius: 18,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Icon(icon, color: context.palette.onBrand, size: 32),
        ),
      ),
      const SizedBox(height: 10),
      Text(
        label,
        style: TextStyle(color: context.palette.textPrimary, fontSize: 13),
      ),
    ],
  );
}

/// Active-call route used by the legacy `/calls/active` deep link. All actual
/// media and controls are delegated to the WebRTC-backed call screen.
class ActiveCallScreen extends StatelessWidget {
  const ActiveCallScreen({
    super.key,
    required this.callId,
    required this.targetUid,
    required this.name,
    this.photo,
    this.isVideo = false,
    this.isIncoming = false,
  });

  final String callId;
  final String targetUid;
  final String name;
  final String? photo;
  final bool isVideo;
  final bool isIncoming;

  @override
  Widget build(BuildContext context) {
    if (callId.isEmpty || targetUid.isEmpty) {
      return const Scaffold(
        body: Center(
          child: Text('This call is missing its participant details.'),
        ),
      );
    }
    return OneToOneCallScreen(
      callId: callId,
      targetUid: targetUid,
      targetName: name,
      targetPhotoUrl: photo,
      isVideo: isVideo,
      isIncoming: isIncoming,
    );
  }
}
