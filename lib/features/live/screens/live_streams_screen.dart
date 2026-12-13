import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/live/models/live_stream_model.dart';
import 'package:postgram/features/live/providers/live_stream_providers.dart';

const Color _bgDark = Color(0xFF0A0812);
const Color _surface = Color(0xFF16121F);
const Color _accentViolet = Color(0xFF7C3AED);
const Color _accentPink = Color(0xFFEC4899);
const Color _liveRed = Color(0xFFEF4444);
const Color _textWhite = Color(0xFFF5F2FF);
const Color _textDim = Color(0xFF9C94B4);

/// Live discovery screen backed by real Firestore streams ([liveNowProvider]).
/// Shows a category bar and a full-screen vertical feed of live cards.
/// Routes used: /live/go, /live/schedule, /live/:id, /search.
class LiveStreamsScreen extends ConsumerStatefulWidget {
  const LiveStreamsScreen({super.key});

  @override
  ConsumerState<LiveStreamsScreen> createState() => _LiveStreamsScreenState();
}

class _LiveStreamsScreenState extends ConsumerState<LiveStreamsScreen>
    with SingleTickerProviderStateMixin {
  LiveStreamCategory _selected = LiveStreamCategory.forYou;
  int _page = 0;
  final math.Random _random = math.Random();
  Set<String> _randomizedStreamIds = {};
  List<String> _randomStreamOrder = [];
  late final AnimationController _pulseController;
  late final Animation<double> _pulseScale;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _pulseScale = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  List<LiveStreamModel> _applyFilter(List<LiveStreamModel> list) {
    if (_selected == LiveStreamCategory.forYou) return list;
    return list.where((s) => s.category == _selected).toList();
  }

  List<LiveStreamModel> _randomizeStreams(List<LiveStreamModel> streams) {
    final ids = streams.map((stream) => stream.id).toList();
    final nextIds = ids.toSet();
    if (nextIds.length != _randomizedStreamIds.length ||
        !nextIds.containsAll(_randomizedStreamIds)) {
      _randomizedStreamIds = nextIds;
      _randomStreamOrder = [...ids]..shuffle(_random);
    }
    final byId = {for (final stream in streams) stream.id: stream};
    return [
      for (final id in _randomStreamOrder)
        if (byId[id] case final stream?) stream,
    ];
  }

  void _selectCategory(LiveStreamCategory category) {
    if (category == _selected) return;
    setState(() {
      _selected = category;
      _page = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final liveAsync = ref.watch(liveNowProvider);

    return Scaffold(
      backgroundColor: _bgDark,
      appBar: AppBar(
        backgroundColor: _bgDark,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Row(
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
        actions: [
          IconButton(
            tooltip: 'Search',
            onPressed: () => context.push('/search'),
            icon: const Icon(Icons.search_rounded, color: _textWhite),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Center(
              child: ScaleTransition(
                scale: _pulseScale,
                child: _GoLiveButton(onTap: () => context.push('/live/go')),
              ),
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
      body: Column(
        children: [
          _CategoryBar(selected: _selected, onSelected: _selectCategory),
          Expanded(
            child: liveAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: _accentViolet),
              ),
              error: (_, __) =>
                  _LiveError(onRetry: () => ref.invalidate(liveNowProvider)),
              data: (streams) {
                // Randomize when streams join or leave. Viewer-count updates
                // keep the current order so the active page does not jump.
                final live = _applyFilter(_randomizeStreams(streams));
                if (live.isEmpty) {
                  return const _EmptyLive();
                }
                final current = _page.clamp(0, live.length - 1);
                return Stack(
                  children: [
                    PageView.builder(
                      scrollDirection: Axis.vertical,
                      itemCount: live.length,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (context, index) => _LiveHeroCard(
                        stream: live[index],
                        viewerLabel: _fmtViewers(live[index].viewerCount),
                        isTop: index == 0 && live[index].viewerCount > 0,
                        onJoin: () => context.push('/live/${live[index].id}'),
                      ),
                    ),
                    if (live.length > 1)
                      Positioned(
                        right: 6,
                        top: 0,
                        bottom: 0,
                        child: _PageDots(count: live.length, current: current),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _fmtViewers(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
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
                color: _liveRed.withValues(alpha: 0.5),
                blurRadius: 12,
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

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({required this.selected, required this.onSelected});

  final LiveStreamCategory selected;
  final ValueChanged<LiveStreamCategory> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        scrollDirection: Axis.horizontal,
        itemCount: LiveStreamCategoryFilter.all.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = LiveStreamCategoryFilter.all[index];
          final isSelected = selected == item.category;
          return GestureDetector(
            onTap: () => onSelected(item.category),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: isSelected
                    ? const LinearGradient(colors: [_accentViolet, _accentPink])
                    : null,
                color: isSelected ? null : _surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? Colors.transparent : Colors.white12,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    item.icon,
                    size: 15,
                    color: isSelected ? Colors.white : _textDim,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    item.displayName,
                    style: TextStyle(
                      color: isSelected ? Colors.white : _textDim,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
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
    // Show at most 7 dots so long lists stay compact.
    final shown = count > 7 ? 7 : count;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < shown; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(vertical: 3),
              width: 4,
              height: i == current ? 18 : 6,
              decoration: BoxDecoration(
                color: i == current ? Colors.white : Colors.white38,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }
}

class _LiveHeroCard extends StatelessWidget {
  const _LiveHeroCard({
    required this.stream,
    required this.viewerLabel,
    required this.onJoin,
    this.isTop = false,
  });

  final LiveStreamModel stream;
  final String viewerLabel;
  final VoidCallback onJoin;
  final bool isTop;

  @override
  Widget build(BuildContext context) {
    final bgImage = stream.thumbnailUrl ?? stream.hostPhotoUrl;
    final hasImage = bgImage != null && bgImage.isNotEmpty;
    final name = stream.hostDisplayName.isNotEmpty
        ? stream.hostDisplayName
        : stream.hostUsername;

    return GestureDetector(
      onTap: onJoin,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 28, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          color: _surface,
          boxShadow: [
            BoxShadow(
              color: _accentViolet.withValues(alpha: 0.25),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasImage)
              Image.network(
                bgImage,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const _FallbackBackdrop(),
              )
            else
              const _FallbackBackdrop(),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x80000000),
                    Color(0x00000000),
                    Color(0xE6000000),
                  ],
                  stops: [0.0, 0.4, 1.0],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const _LiveBadge(),
                      const SizedBox(width: 8),
                      _GlassChip(
                        icon: Icons.remove_red_eye_rounded,
                        label: viewerLabel,
                      ),
                      if (isTop) ...[
                        const SizedBox(width: 8),
                        const _GlassChip(
                          icon: Icons.local_fire_department_rounded,
                          label: 'Top',
                        ),
                      ],
                      const Spacer(),
                      _GlassChip(
                        icon: Icons.category_rounded,
                        label: _categoryName(stream.category),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [_accentPink, _accentViolet],
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 21,
                          backgroundColor: _accentViolet,
                          backgroundImage:
                              hasImage &&
                                  stream.hostPhotoUrl != null &&
                                  stream.hostPhotoUrl!.isNotEmpty
                              ? NetworkImage(stream.hostPhotoUrl!)
                              : null,
                          child:
                              stream.hostPhotoUrl == null ||
                                  stream.hostPhotoUrl!.isEmpty
                              ? const Icon(Icons.person, color: Colors.white)
                              : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    stream.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                  if (stream.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      stream.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: onJoin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _liveRed,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 20),
                      label: const Text(
                        'Watch live',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _categoryName(LiveStreamCategory category) {
    for (final item in LiveStreamCategoryFilter.all) {
      if (item.category == category) return item.displayName;
    }
    return 'Live';
  }
}

class _FallbackBackdrop extends StatelessWidget {
  const _FallbackBackdrop();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3B1F7A), Color(0xFF16121F), Color(0xFF0A0812)],
        ),
      ),
      child: Center(
        child: Icon(Icons.podcasts_rounded, size: 72, color: Colors.white24),
      ),
    );
  }
}

class _LiveBadge extends StatefulWidget {
  const _LiveBadge();

  @override
  State<_LiveBadge> createState() => _LiveBadgeState();
}

class _LiveBadgeState extends State<_LiveBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _liveRed,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: Tween<double>(begin: 0.3, end: 1).animate(_controller),
            child: Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 6),
          const Text(
            'LIVE',
            style: TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassChip extends StatelessWidget {
  const _GlassChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 13),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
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
              'Be the first to go live in this category.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _textDim, fontSize: 13),
            ),
            const SizedBox(height: 20),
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
          ],
        ),
      ),
    );
  }
}
