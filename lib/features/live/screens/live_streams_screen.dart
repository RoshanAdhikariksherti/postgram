import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/live/models/live_stream_model.dart';
import 'package:postgram/features/live/providers/live_stream_providers.dart';
import 'package:postgram/features/live/screens/live_stream_viewer_screen.dart';

const Color _bgDark = Color(0xFF0A0812);
const Color _surface = Color(0xFF16121F);
const Color _accentViolet = Color(0xFF7C3AED);
const Color _accentPink = Color(0xFFEC4899);
const Color _liveRed = Color(0xFFEF4444);
const Color _textWhite = Color(0xFFF5F2FF);
const Color _textDim = Color(0xFF9C94B4);

/// Live tab root: directly joins a live stream without asking, prioritizing
/// followed hosts first and falling back to random live hosts. Supports
/// vertical scrolling to switch between live streams.
class LiveStreamsScreen extends ConsumerStatefulWidget {
  const LiveStreamsScreen({super.key});

  @override
  ConsumerState<LiveStreamsScreen> createState() => _LiveStreamsScreenState();
}

class _LiveStreamsScreenState extends ConsumerState<LiveStreamsScreen> {
  final math.Random _random = math.Random();
  final PageController _pageController = PageController();
  int _page = 0;
  List<String> _orderedStreamIds = [];
  bool _hasInitializedOrder = false;
  bool _followingWaitExpired = false;
  Timer? _followingWaitTimer;

  @override
  void initState() {
    super.initState();
    // The following set only *prioritizes* ordering — never block the whole
    // tab on it. Proceed without it after a short bounded wait.
    _followingWaitTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted && !_hasInitializedOrder) {
        setState(() => _followingWaitExpired = true);
      }
    });
  }

  @override
  void dispose() {
    _followingWaitTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  /// Maintains a stable vertical feed order while scrolling:
  /// - First load: followed live hosts first (shuffled), then random live hosts.
  /// - Subsequent updates: drops ended streams and appends newly-started ones
  ///   so viewer-count updates never jump the active page.
  List<LiveStreamModel> _resolveOrderedStreams(
    List<LiveStreamModel> streams,
    Set<String> followingUids,
    String? currentUid,
  ) {
    final byId = {for (final s in streams) s.id: s};
    if (!_hasInitializedOrder || _orderedStreamIds.isEmpty) {
      final prioritized = prioritizeLiveStreams(
        streams: streams,
        followingUids: followingUids,
        currentUid: currentUid,
        random: _random,
      );
      _orderedStreamIds = prioritized.map((s) => s.id).toList();
      _hasInitializedOrder = true;
      return prioritized;
    }

    // Keep existing streams in their current order, remove ended ones.
    final keptIds = _orderedStreamIds.where(byId.containsKey).toList();
    final keptSet = keptIds.toSet();

    // Append any newly started streams (followed first, then random).
    final added = streams.where((s) => !keptSet.contains(s.id)).toList();
    if (added.isNotEmpty) {
      final prioritizedNew = prioritizeLiveStreams(
        streams: added,
        followingUids: followingUids,
        currentUid: currentUid,
        random: _random,
      );
      keptIds.addAll(prioritizedNew.map((s) => s.id));
    }

    _orderedStreamIds = keptIds;
    return [for (final id in _orderedStreamIds) byId[id]!];
  }

  void _goToNextLive(int totalCount) {
    if (totalCount <= 1 || !_pageController.hasClients) return;
    final nextPage = (_page + 1) % totalCount;
    _pageController.animateToPage(
      nextPage,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final liveAsync = ref.watch(liveNowProvider);
    final followingAsync = ref.watch(liveFollowingUidsProvider);
    final currentUid = ref.watch(authRepositoryProvider).currentUser?.uid;

    return liveAsync.when(
      loading: () => const Scaffold(
        backgroundColor: _bgDark,
        body: Center(
          child: CircularProgressIndicator(color: _accentViolet),
        ),
      ),
      error: (_, __) => _buildScaffoldShell(
        body: _LiveError(onRetry: () => ref.invalidate(liveNowProvider)),
      ),
      data: (streams) {
        if (streams.isEmpty) {
          _orderedStreamIds = [];
          _hasInitializedOrder = false;
          return _buildScaffoldShell(body: const _EmptyLive());
        }

        // Wait briefly for the initial following set so followed live hosts
        // always take first priority on initial tab open — but never longer
        // than the bounded timer in initState.
        if (followingAsync.isLoading &&
            !_hasInitializedOrder &&
            !_followingWaitExpired) {
          return const Scaffold(
            backgroundColor: _bgDark,
            body: Center(
              child: CircularProgressIndicator(color: _accentViolet),
            ),
          );
        }

        final followingUids = followingAsync.valueOrNull ?? const <String>{};
        final ordered = _resolveOrderedStreams(
          streams,
          followingUids,
          currentUid,
        );
        if (ordered.isEmpty) {
          return _buildScaffoldShell(body: const _EmptyLive());
        }

        final current = _page.clamp(0, ordered.length - 1);

        return Scaffold(
          backgroundColor: _bgDark,
          body: Stack(
            children: [
              PageView.builder(
                controller: _pageController,
                scrollDirection: Axis.vertical,
                itemCount: ordered.length,
                onPageChanged: (index) => setState(() => _page = index),
                itemBuilder: (context, index) {
                  final stream = ordered[index];
                  return LiveStreamViewerScreen(
                    key: ValueKey('live-tab-${stream.id}'),
                    streamId: stream.id,
                    hostUsername: stream.hostDisplayName.isNotEmpty
                        ? stream.hostDisplayName
                        : stream.hostUsername,
                    hostAvatar: stream.hostPhotoUrl,
                    isActive: index == current,
                    isTabRoot: true,
                    onNextLive: ordered.length > 1
                        ? () => _goToNextLive(ordered.length)
                        : null,
                  );
                },
              ),
              if (ordered.length > 1)
                Positioned(
                  right: 6,
                  top: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: _PageDots(
                      count: ordered.length,
                      current: current,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildScaffoldShell({required Widget body}) {
    return Scaffold(
      backgroundColor: _bgDark,
      appBar: AppBar(
        backgroundColor: _bgDark,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppLogo(size: 30),
              SizedBox(width: 10),
              Text(
                'Live',
                style: TextStyle(
                  color: _textWhite,
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Search',
            onPressed: () => context.push('/search'),
            icon: const Icon(Icons.search_rounded, color: _textWhite),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Center(
              child: _GoLiveButton(onTap: () => context.push('/live/go')),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'More live options',
            color: _surface,
            icon: const Icon(Icons.more_vert_rounded, color: _textWhite),
            onSelected: (value) {
              if (value == 'schedule') context.push('/live/schedule');
            },
            itemBuilder: (context) => const [
              PopupMenuItem<String>(
                value: 'schedule',
                child: Row(
                  children: [
                    Icon(Icons.event_rounded, color: _textWhite, size: 18),
                    SizedBox(width: 10),
                    Text('Live schedule', style: TextStyle(color: _textWhite)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: body,
    );
  }
}

class _GoLiveButton extends StatelessWidget {
  const _GoLiveButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: _liveRed,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: _liveRed.withValues(alpha: 0.45),
                blurRadius: 10,
                spreadRadius: 1,
              ),
            ],
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.podcasts_rounded, color: Colors.white, size: 16),
              SizedBox(width: 6),
              Text(
                'Go live',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final shown = count > 7 ? 7 : count;
    final activeDot = current % shown;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < shown; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(vertical: 3),
              width: 4,
              height: i == activeDot ? 18 : 6,
              decoration: BoxDecoration(
                color: i == activeDot ? Colors.white : Colors.white38,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }
}

class _LiveError extends StatelessWidget {
  const _LiveError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 48, color: _textDim),
            const SizedBox(height: 12),
            const Text(
              'Could not load live streams',
              style: TextStyle(
                color: _textWhite,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Check your connection and try again.',
              style: TextStyle(color: _textDim, fontSize: 12.5),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: _accentViolet,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyLive extends StatelessWidget {
  const _EmptyLive();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    _accentViolet.withValues(alpha: 0.35),
                    _accentPink.withValues(alpha: 0.15),
                  ],
                ),
              ),
              child: const Icon(
                Icons.videocam_rounded,
                size: 40,
                color: _textWhite,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'No live streams right now',
              style: TextStyle(
                color: _textWhite,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'When someone you follow or another creator goes live, you will join automatically.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _textDim, fontSize: 13),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: () => context.push('/live/go'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _liveRed,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 12,
                    ),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  icon: const Icon(Icons.podcasts_rounded, size: 18),
                  label: const Text(
                    'Go live',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.push('/live/schedule'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _textWhite,
                    side: const BorderSide(color: Colors.white24),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  icon: const Icon(Icons.event_rounded, size: 18),
                  label: const Text(
                    'Schedule',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
