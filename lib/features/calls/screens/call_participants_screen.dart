import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/calls/models/call_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Call participants list with live roles and a detail sheet.
/// All values come from the call document; colours come from the active palette.
class CallParticipantsScreen extends StatelessWidget {
  const CallParticipantsScreen({
    super.key,
    this.call,
    this.participants = const [],
    this.callTitle = 'Call',
  });

  final CallModel? call;
  final List<CallParticipant> participants;
  final String callTitle;

  @override
  Widget build(BuildContext context) {
    final activeCall = call;
    if (activeCall != null && participants.isEmpty) {
      return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('calls')
            .doc(activeCall.id)
            .snapshots(),
        builder: (context, snapshot) {
          final data = snapshot.data?.data();
          final liveParticipants = data != null && data['participants'] is List
              ? (data['participants'] as List)
                  .whereType<Map<String, dynamic>>()
                  .map(CallParticipant.fromMap)
                  .toList()
              : activeCall.participants;
          return _buildScaffold(context, liveParticipants);
        },
      );
    }

    final items = participants.isNotEmpty
        ? participants
        : (activeCall?.participants ?? <CallParticipant>[]);
    return _buildScaffold(context, items);
  }

  Widget _buildScaffold(BuildContext context, List<CallParticipant> items) {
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
            'Participants (${items.length})',
            style: TextStyle(
              color: p.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        actions: [
          IconButton(
            onPressed: () => context.push('/calls/invite', extra: callTitle),
            icon: Icon(Icons.person_add_alt_outlined, color: p.textPrimary),
            tooltip: 'Invite people',
          ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.people_outline_rounded,
                            color: p.brand, size: 46),
                        const SizedBox(height: 12),
                        Text(
                          'No participants yet',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Participants will appear here once people join the call.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: p.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                  itemCount: items.length + 1,
                  itemBuilder: (context, i) {
                    if (i == items.length) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => context.push('/calls/invite',
                                extra: callTitle),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: p.brand,
                              foregroundColor: p.onBrand,
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(Icons.person_add_alt_outlined),
                            label: const Text('Invite People'),
                          ),
                        ),
                      );
                    }
                    return _participantTile(context, items[i]);
                  },
                ),
        ),
      ),
    );
  }

  /// Role comes from the real call data: the caller is the host.
  String _roleFor(CallParticipant p) {
    return call != null && call!.callerUid == p.uid ? 'Host' : 'Participant';
  }

  Widget _participantTile(BuildContext context, CallParticipant p) {
    final c = context.palette;
    final role = _roleFor(p);
    final hasPhoto = (p.photoUrl ?? '').isNotEmpty;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 23,
            backgroundColor: c.brandSoft,
            backgroundImage: hasPhoto ? NetworkImage(p.photoUrl!) : null,
            child: hasPhoto
                ? null
                : Text(
                    p.name.isEmpty ? '?' : p.name[0].toUpperCase(),
                    style: TextStyle(
                      color: c.brand,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        p.name.isEmpty ? 'Unknown' : p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: c.brandSoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        role,
                        style: TextStyle(
                          color: c.brand,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Icon(
                      p.muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                      size: 13,
                      color: p.muted ? c.textMuted : c.positive,
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      p.cameraOn
                          ? Icons.videocam_rounded
                          : Icons.videocam_off_rounded,
                      size: 13,
                      color: p.cameraOn ? c.positive : c.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        p.muted ? 'Muted' : 'Listening',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.textMuted, fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Details',
            onPressed: () => _showDetail(context, p, role),
            icon: Icon(Icons.more_vert_rounded, color: c.textMuted, size: 20),
          ),
        ],
      ),
    );
  }

  void _showDetail(BuildContext context, CallParticipant p, String role) {
    final c = context.palette;
    final hasPhoto = (p.photoUrl ?? '').isNotEmpty;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.elevated,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 38,
                backgroundColor: c.brandSoft,
                backgroundImage: hasPhoto ? NetworkImage(p.photoUrl!) : null,
                child: hasPhoto
                    ? null
                    : Icon(Icons.person, color: c.brand, size: 34),
              ),
              const SizedBox(height: 12),
              Text(
                p.name.isEmpty ? 'Unknown' : p.name,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                role,
                style: TextStyle(color: c.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 18),
              if (call != null) ...[
                _infoRow(
                  context,
                  Icons.schedule_rounded,
                  'Started at',
                  _timeLabel(call!.startedAt),
                ),
                _infoRow(
                  context,
                  Icons.timer_outlined,
                  'Call duration',
                  call!.durationLabel,
                ),
              ],
              _infoRow(
                context,
                Icons.mic_rounded,
                'Microphone',
                p.muted ? 'Off' : 'On',
              ),
              _infoRow(
                context,
                Icons.videocam_rounded,
                'Camera',
                p.cameraOn ? 'On' : 'Off',
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.textPrimary,
                    side: BorderSide(color: c.borderStrong),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _timeLabel(DateTime t) {
    final local = t.toLocal();
    final h = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final m = local.minute.toString().padLeft(2, '0');
    final ampm = local.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $ampm';
  }

  Widget _infoRow(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    final c = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: c.brand, size: 18),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.textMuted, fontSize: 12.5),
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
