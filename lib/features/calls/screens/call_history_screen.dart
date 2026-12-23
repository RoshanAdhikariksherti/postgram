import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/features/calls/models/call_model.dart';
import 'package:postgram/features/calls/screens/calls_hub_screen.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Call history matching UIUX `x (3).png`:
/// All / Missed / Incoming / Outgoing tabs with a date-range header.
/// Colors come from the active theme palette so it follows light/dark mode.
class CallHistoryScreen extends ConsumerStatefulWidget {
  const CallHistoryScreen({super.key});

  @override
  ConsumerState<CallHistoryScreen> createState() => _CallHistoryScreenState();
}

class _CallHistoryScreenState extends ConsumerState<CallHistoryScreen> {
  static const _missedColor = Color(0xFFEF4444);

  int _filter = 0; // 0 all, 1 missed, 2 incoming, 3 outgoing
  DateTimeRange? _dateRange;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final history = ref.watch(callHistoryProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        elevation: 0,
        foregroundColor: palette.textPrimary,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(Icons.arrow_back_rounded, color: palette.textPrimary),
        ),
        title: AppBarTitleWithLogo(
            child: Text('Call History',
                style: TextStyle(
                    color: palette.textPrimary, fontWeight: FontWeight.w700))),
        actions: [
          IconButton(
            onPressed: () => _showDateRangePicker(),
            icon: Icon(Icons.date_range_rounded, color: palette.textPrimary),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: Row(
              children: [
                Icon(Icons.calendar_today_outlined,
                    color: palette.textMuted, size: 15),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _dateRange == null
                        ? 'All time'
                        : '${DateFormat('MMM d').format(_dateRange!.start)} – ${DateFormat('MMM d').format(_dateRange!.end)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textMuted,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => _showDateRangePicker(),
                  child: Text('Date range',
                      style: TextStyle(color: palette.brand, fontSize: 12)),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: 4,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                const labels = ['All', 'Missed', 'Incoming', 'Outgoing'];
                final selected = _filter == i;
                return ChoiceChip(
                  label: Text(labels[i]),
                  selected: selected,
                  selectedColor: palette.brand,
                  backgroundColor: palette.card,
                  side: BorderSide(color: palette.border),
                  labelStyle: TextStyle(
                    color: selected ? palette.onBrand : palette.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected: (_) => setState(() => _filter = i),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: history.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Could not load call history: $e',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: palette.textMuted)),
                ),
              ),
              data: (calls) {
                final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
                final filtered = calls.where((c) {
                  if (_dateRange != null) {
                    final d = c.startedAt;
                    final endExclusive = DateTime(
                      _dateRange!.end.year,
                      _dateRange!.end.month,
                      _dateRange!.end.day + 1,
                    );
                    if (d.isBefore(_dateRange!.start) ||
                        !d.isBefore(endExclusive)) {
                      return false;
                    }
                  }
                  switch (_filter) {
                    case 1:
                      return c.status == CallStatus.missed;
                    case 2:
                      return c.directionFor(uid) == CallDirection.incoming;
                    case 3:
                      return c.directionFor(uid) == CallDirection.outgoing;
                    default:
                      return true;
                  }
                }).toList();
                if (filtered.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: SingleChildScrollView(
                        child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.call_outlined,
                              color: palette.brand, size: 44),
                          const SizedBox(height: 10),
                          Text('No calls in this range',
                              style: TextStyle(
                                  color: palette.textPrimary,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text(
                              'Choose a different date range or filter, or start a call.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                   color: palette.textMuted, fontSize: 12)),
                         ],
                       ),
                     ),
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                  itemCount: filtered.length,
                  itemBuilder: (context, i) => _row(context, ref, filtered[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, WidgetRef ref, CallModel call) {
    final palette = context.palette;
    final missed = call.status == CallStatus.missed;
    final statusLabel = switch (call.status) {
      CallStatus.missed => 'Missed',
      CallStatus.declined => 'Declined',
      CallStatus.ongoing => 'Ongoing',
      _ => call.durationLabel,
    };
    final video = call.type == CallType.video;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final peerUid = call.isGroupCall ? '' : call.peerUidFor(uid);
    final peerProfile = peerUid.isEmpty
        ? null
        : ref.watch(profileStreamProvider(peerUid)).valueOrNull;
    final profileName = peerProfile?.displayName.trim();
    final peerName =
        profileName?.isNotEmpty == true ? profileName! : call.peerNameFor(uid);
    final profilePhoto = peerProfile?.photoUrl;
    final peerPhoto = profilePhoto?.isNotEmpty == true
        ? profilePhoto
        : call.peerPhotoFor(uid);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
          color: palette.card,
          border: Border.all(color: palette.border),
          borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: palette.subtle,
            backgroundImage:
                (peerPhoto ?? '').isNotEmpty ? NetworkImage(peerPhoto!) : null,
            child: (peerPhoto ?? '').isEmpty
                ? Icon(Icons.person, color: palette.textSecondary, size: 20)
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(peerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 14)),
                const SizedBox(height: 2),
                Text(
                  '${DateFormat('MMM d, h:mm a').format(call.startedAt)} · $statusLabel',
                  style: TextStyle(
                      color: missed ? _missedColor : palette.textMuted,
                      fontSize: 11.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
                color: palette.subtle,
                borderRadius: BorderRadius.circular(8)),
            child: Text(video ? 'Video' : 'Voice',
                style: TextStyle(color: palette.textMuted, fontSize: 10.5)),
          ),
          IconButton(
            onPressed: () => redialCall(context, ref, call),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            icon: Icon(video ? Icons.videocam_rounded : Icons.call_rounded,
                color: palette.brand, size: 20),
          ),
        ],
      ),
    );
  }

  Future<void> _showDateRangePicker() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      initialDateRange: _dateRange,
    );
    if (picked != null && mounted) {
      setState(() => _dateRange = picked);
    }
  }
}
