import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/core/design_system/components/postgram_nav_bar.dart';
import 'package:postgram/core/services/permissions/app_permissions_service.dart';
import 'package:postgram/features/calls/models/call_model.dart';
import 'package:postgram/features/calls/repositories/call_repository.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';

/// Calls hub: voice/video entry points, live recent calls and quick dial.
/// Every colour comes from the active [Palette] so light, dark and OLED work.
class CallsHubScreen extends ConsumerWidget {
  const CallsHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final history = ref.watch(callHistoryProvider);

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: AppBarTitleWithLogo(
          child: Text(
            'Calls',
            style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w800),
          ),
        ),
        actions: [
          IconButton(
            onPressed: () => context.push('/calls/history'),
            icon: Icon(Icons.history_rounded, color: p.textPrimary),
            tooltip: 'Call history',
          ),
          IconButton(
            onPressed: () => context.push('/calls/settings'),
            icon: Icon(Icons.settings_outlined, color: p.textPrimary),
            tooltip: 'Call settings',
          ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              _startCards(context),
              const SizedBox(height: 22),
              Text(
                'Recent Calls',
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              history.when(
                loading: () => Padding(
                  padding: const EdgeInsets.all(28),
                  child: Center(
                    child: CircularProgressIndicator(color: p.brand),
                  ),
                ),
                error: (_, _) => _empty(
                  context,
                  icon: Icons.cloud_off_outlined,
                  title: 'Could not load calls',
                  subtitle: 'Check your connection and try again.',
                ),
                data: (calls) {
                  if (calls.isEmpty) {
                    return _empty(
                      context,
                      icon: Icons.call_outlined,
                      title: 'No calls yet',
                      subtitle: 'Start a voice or video call to see it here.',
                    );
                  }
                  return Column(
                    children: [
                      for (final call in calls) _callTile(context, ref, call),
                    ],
                  );
                },
              ),
              const SizedBox(height: 22),
              _quickDial(context),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const PostgramNavHost(activeIndex: 3),
    );
  }

  Widget _startCards(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _actionCard(
            context,
            icon: Icons.call_rounded,
            label: 'Voice Call',
            sub: 'Talk face to face',
            isVideo: false,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _actionCard(
            context,
            icon: Icons.videocam_rounded,
            label: 'Video Call',
            sub: 'See each other',
            isVideo: true,
          ),
        ),
      ],
    );
  }

  Widget _actionCard(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String sub,
    required bool isVideo,
  }) {
    final p = context.palette;
    return Material(
      color: p.card,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => context.push('/calls/new', extra: isVideo),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: p.brand,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: p.onBrand, size: 22),
              ),
              const SizedBox(height: 12),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: p.textMuted, fontSize: 11.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _callTile(BuildContext context, WidgetRef ref, CallModel call) {
    final p = context.palette;
    final isMissed = call.status == CallStatus.missed;
    final statusLabel = switch (call.status) {
      CallStatus.missed => 'Missed',
      CallStatus.declined => 'Declined',
      CallStatus.ongoing => 'Ongoing',
      _ => call.durationLabel,
    };
    final isVideo = call.type == CallType.video;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final peerUid = call.isGroupCall ? '' : call.peerUidFor(uid);
    final peerProfile = peerUid.isEmpty
        ? null
        : ref.watch(profileStreamProvider(peerUid)).valueOrNull;
    final profileName = peerProfile?.displayName.trim();
    final peerName = profileName?.isNotEmpty == true
        ? profileName!
        : call.peerNameFor(uid);
    final profilePhoto = peerProfile?.photoUrl;
    final peerPhoto = profilePhoto?.isNotEmpty == true
        ? profilePhoto
        : call.peerPhotoFor(uid);
    final hasPhoto = (peerPhoto ?? '').isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: p.brandSoft,
            backgroundImage: hasPhoto ? NetworkImage(peerPhoto!) : null,
            child: hasPhoto
                ? null
                : Text(
                    peerName.isEmpty ? '?' : peerName[0].toUpperCase(),
                    style: TextStyle(
                      color: p.brand,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  peerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(
                      call.directionFor(uid) == CallDirection.outgoing
                          ? Icons.call_made_rounded
                          : Icons.call_received_rounded,
                      size: 13,
                      color: isMissed ? p.negative : p.brand,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '$statusLabel · ${isVideo ? 'Video' : 'Voice'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.textMuted, fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: isVideo ? 'Video call back' : 'Call back',
            onPressed: () => redialCall(context, ref, call),
            icon: Icon(
              isVideo ? Icons.videocam_rounded : Icons.call_rounded,
              color: p.brand,
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickDial(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Start a New Call',
          style: TextStyle(
            color: p.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Reach out to people in your contacts instantly',
          style: TextStyle(color: p.textMuted, fontSize: 11.5),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => context.push('/calls/new'),
            style: ElevatedButton.styleFrom(
              backgroundColor: p.brand,
              foregroundColor: p.onBrand,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.add_ic_call_rounded),
            label: const Text('New Call'),
          ),
        ),
      ],
    );
  }

  Widget _empty(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 18),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: [
          Icon(icon, color: p.brand, size: 40),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(color: p.textMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

Future<void> redialCall(
  BuildContext context,
  WidgetRef ref,
  CallModel call,
) async {
  if (call.isGroupCall && (call.roomId?.isNotEmpty ?? false)) {
    context.push(
      '/calls/group',
      extra: {
        'roomId': call.roomId,
        'name': call.groupName ?? call.calleeName,
        'video': call.type == CallType.video,
      },
    );
    return;
  }
  final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
  final peerUid = call.peerUidFor(uid);
  if (peerUid.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('This call has no available participant.')),
    );
    return;
  }
  final isVideo = call.type == CallType.video;
  final permitted =
      await AppPermissionsService.ensureCallPermissions(isVideo: isVideo);
  if (!permitted) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isVideo
              ? 'Camera and microphone permissions are required for video calls.'
              : 'Microphone permission is required for audio calls.',
        ),
      ),
    );
    return;
  }
  try {
    final callId = await ref
        .read(callRepositoryProvider)
        .startCall(
          calleeUid: peerUid,
          calleeName: call.peerNameFor(uid),
          calleePhoto: call.peerPhotoFor(uid),
          type: call.type,
        );
    if (!context.mounted) return;
    context.push(
      '/call/${Uri.encodeComponent(callId)}',
      extra: {
        'targetUid': peerUid,
        'targetName': call.peerNameFor(uid),
        'targetPhotoUrl': call.peerPhotoFor(uid),
        'isVideo': call.type == CallType.video,
      },
    );
  } catch (error) {
    if (!context.mounted) return;
    final message = error is StateError
        ? error.message.toString()
        : 'Could not start the call. Check call permissions and try again.';
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

/// Live call history stream used by the hub and the history screen.
final callHistoryProvider = StreamProvider.autoDispose<List<CallModel>>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null || user.uid.isEmpty) return Stream.value([]);
  return ref.watch(callRepositoryProvider).streamCallHistory(userId: user.uid);
});
