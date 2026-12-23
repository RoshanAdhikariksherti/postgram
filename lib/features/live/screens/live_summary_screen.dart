import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/live/models/live_stream_model.dart';
import 'package:postgram/features/live/repositories/live_stream_repository.dart';

/// Live end summary, based on UIUX `a (3).png` and populated from the ended
/// stream document plus its actual chat subcollection.
class LiveSummaryScreen extends ConsumerStatefulWidget {
  const LiveSummaryScreen({super.key, this.streamId});

  final String? streamId;

  @override
  ConsumerState<LiveSummaryScreen> createState() => _LiveSummaryScreenState();
}

class _LiveSummaryScreenState extends ConsumerState<LiveSummaryScreen> {
  static const _background = Color(0xFFF6F2FF);
  static const _ink = Color(0xFF171327);
  static const _muted = Color(0xFF666175);
  static const _violet = Color(0xFF6425ED);

  LiveStreamModel? _stream;
  int? _commentCount;
  int? _newFollowers;
  int? _giftPoints;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSummary();
  }

  Future<void> _loadSummary() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repository = ref.read(liveStreamRepositoryProvider);
      LiveStreamModel? stream;
      if (widget.streamId?.isNotEmpty == true) {
        stream = await repository.getStream(widget.streamId!);
      } else {
        final user = ref.read(authRepositoryProvider).currentUser;
        if (user != null) {
          final history = await repository.getHostHistory(user.uid);
          final ended = history
              .where((item) => item.status == LiveStreamStatus.ended)
              .toList();
          stream = ended.isEmpty ? null : ended.first;
        }
      }
      final comments = stream == null
          ? null
          : await repository.countChatMessages(stream.id);
      final followers = stream == null
          ? null
          : await repository.countNewFollowers(stream.id);
      final giftPoints = stream == null ? null : await repository.sumGiftPoints(stream.id);
      if (!mounted) return;
      setState(() {
        _stream = stream;
        _commentCount = comments;
        _newFollowers = followers;
        _giftPoints = giftPoints;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final stream = _stream;
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        elevation: 0,
        foregroundColor: _ink,
        centerTitle: true,
        title: AppBarTitleWithLogo(child: const Text('Live Summary',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
        actions: [
          IconButton(
            tooltip: 'Close',
            onPressed: () => context.pop(),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _violet))
          : _error != null
              ? _messageState(
                  'Could not load this live summary. Check your connection and try again.',
                  action: TextButton.icon(
                    onPressed: _loadSummary,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry'),
                  ),
                )
              : stream == null
                  ? _messageState('No ended live stream was found for this account.')
                  : _summary(stream),
    );
  }

  Widget _summary(LiveStreamModel stream) {
    final duration = _duration(stream);
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        Center(
          child: Container(
            width: 76,
            height: 76,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [_violet, Color(0xFFB12AF5)]),
            ),
            child: const Icon(Icons.podcasts_rounded,
                color: Colors.white, size: 40),
          ),
        ),
        const SizedBox(height: 15),
        const Text('Your live has ended!',
            textAlign: TextAlign.center,
            style: TextStyle(color: _ink, fontSize: 25, fontWeight: FontWeight.w800)),
        const SizedBox(height: 5),
        Text(stream.title.isEmpty ? 'Thanks for connecting with your audience.' : stream.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 14)),
        const SizedBox(height: 22),
        Row(children: [
          Expanded(
            child: _metric('Viewers at end', '${stream.viewerCount}',
                Icons.people_alt_rounded),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _metric('Comments', _commentCount?.toString() ?? '—',
                Icons.chat_bubble_rounded),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: _metric('Duration', duration, Icons.schedule_rounded),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _metric('New followers', _newFollowers?.toString() ?? '—',
                Icons.person_add_alt_1_rounded,
                compact: true),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: _metric('Gift points', _giftPoints?.toString() ?? '—',
                Icons.redeem_rounded),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _metric('Peak viewers', '${stream.peakViewers}',
                Icons.bar_chart_rounded),
          ),
        ]),
        const SizedBox(height: 16),
        _panel(
          title: 'Broadcast Information',
          icon: Icons.cell_tower_rounded,
          child: Row(children: [
            Expanded(child: _stat('Duration', duration, Icons.schedule_rounded)),
            const _VerticalDivider(),
            Expanded(
              child: _stat('Chat messages', _commentCount?.toString() ?? '—',
                  Icons.favorite_border_rounded),
            ),
            const _VerticalDivider(),
            Expanded(
              child: _stat('Peak viewers', '${stream.peakViewers}',
                  Icons.bar_chart_rounded),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        _panel(
          title: 'Replay',
          icon: Icons.video_library_outlined,
          child: Text(
            stream.saveReplay
                ? 'Replay was enabled for this broadcast. It will appear in your past lives once processed.'
                : 'Replay was disabled for this broadcast, so no recording was saved.',
            style: const TextStyle(color: _muted, fontSize: 13, height: 1.4),
          ),
        ),
        const SizedBox(height: 22),
        SizedBox(
          height: 54,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [_violet, Color(0xFFB12AF5)]),
              borderRadius: BorderRadius.circular(16),
            ),
            child: ElevatedButton(
              onPressed: () => context.pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: const Text('Done',
                  style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
            ),
          ),
        ),
        const SizedBox(height: 10),
        TextButton.icon(
          onPressed: _loadSummary,
          icon: const Icon(Icons.refresh_rounded, color: _violet),
          label: const Text('Refresh summary', style: TextStyle(color: _violet)),
        ),
      ],
    );
  }

  Widget _messageState(String message, {Widget? action}) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.analytics_outlined, color: _violet, size: 46),
            const SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _muted, fontSize: 14, height: 1.45)),
            if (action != null) action,
          ]),
        ),
      );

  Widget _metric(String label, String value, IconData icon, {bool compact = false}) =>
      Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE4D9FF)),
          boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 12, offset: Offset(0, 4))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: _violet, size: 21),
          const SizedBox(height: 9),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: _ink, fontSize: compact ? 14 : 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(label, style: const TextStyle(color: _muted, fontSize: 11.5)),
        ]),
      );

  Widget _panel({required String title, required IconData icon, required Widget child}) =>
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: const Color(0xFFE4D9FF)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(icon, color: _violet, size: 20), const SizedBox(width: 8), Text(title, style: const TextStyle(color: _ink, fontSize: 16, fontWeight: FontWeight.w800))]),
          const SizedBox(height: 16),
          child,
        ]),
      );

  static Widget _stat(String label, String value, IconData icon) => Column(
        children: [
          Icon(icon, color: _violet, size: 19),
          const SizedBox(height: 6),
          Text(value, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _ink, fontSize: 12, fontWeight: FontWeight.w800)),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(color: _muted, fontSize: 9.5)),
        ],
      );

  static String _duration(LiveStreamModel stream) {
    final end = stream.endedAt ?? DateTime.now();
    final elapsed = end.difference(stream.startedAt);
    final safe = elapsed.isNegative ? Duration.zero : elapsed;
    final hours = safe.inHours;
    final minutes = safe.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = safe.inSeconds.remainder(60).toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$minutes:$seconds' : '${safe.inMinutes}:$seconds';
  }
}

class _VerticalDivider extends StatelessWidget {
  const _VerticalDivider();

  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: 54,
        margin: const EdgeInsets.symmetric(horizontal: 8),
        color: const Color(0xFFE8E2F0),
      );
}
