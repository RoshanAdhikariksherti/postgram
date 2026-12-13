import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:postgram/features/live/repositories/live_stream_repository.dart';

/// Renders each newly sent live emoji as a floating three-second reaction.
class LiveEmojiRain extends StatefulWidget {
  const LiveEmojiRain({super.key, required this.messages});

  final List<LiveChatMessage> messages;

  @override
  State<LiveEmojiRain> createState() => _LiveEmojiRainState();
}

class _LiveEmojiRainState extends State<LiveEmojiRain> {
  final _seenIds = <String>{};
  final _bursts = <_EmojiBurstData>[];
  final _random = math.Random();
  final _mountedAt = DateTime.now();
  int _nextId = 0;

  @override
  void initState() {
    super.initState();
    _ingest(widget.messages);
  }

  @override
  void didUpdateWidget(covariant LiveEmojiRain oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ingest(widget.messages);
  }

  void _ingest(List<LiveChatMessage> messages) {
    final incoming = <_EmojiBurstData>[];
    for (final message in messages.reversed) {
      if (message.kind != 'emoji' || !_seenIds.add(message.id)) continue;
      if (message.sentAt.isBefore(
        _mountedAt.subtract(const Duration(seconds: 1)),
      )) {
        continue;
      }
      final emoji = message.text.trim();
      if (emoji.isEmpty) continue;
      incoming.add(
        _EmojiBurstData(
          id: _nextId++,
          emoji: emoji,
          left: 0.12 + _random.nextDouble() * 0.76,
          drift: -34 + _random.nextDouble() * 68,
          size: 32 + _random.nextDouble() * 28,
        ),
      );
    }
    if (mounted && incoming.isNotEmpty) {
      setState(() {
        _bursts.addAll(incoming);
        if (_bursts.length > 10) {
          _bursts.removeRange(0, _bursts.length - 10);
        }
      });
    }
  }

  void _remove(int id) {
    if (!mounted) return;
    setState(() => _bursts.removeWhere((burst) => burst.id == id));
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: LayoutBuilder(
      builder: (context, constraints) => Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          for (final burst in _bursts)
            _EmojiBurst(
              key: ValueKey(burst.id),
              data: burst,
              height: constraints.maxHeight,
              onDone: () => _remove(burst.id),
            ),
        ],
      ),
    ),
  );
}

class _EmojiBurstData {
  const _EmojiBurstData({
    required this.id,
    required this.emoji,
    required this.left,
    required this.drift,
    required this.size,
  });

  final int id;
  final String emoji;
  final double left;
  final double drift;
  final double size;
}

class _EmojiBurst extends StatefulWidget {
  const _EmojiBurst({
    super.key,
    required this.data,
    required this.height,
    required this.onDone,
  });

  final _EmojiBurstData data;
  final double height;
  final VoidCallback onDone;

  @override
  State<_EmojiBurst> createState() => _EmojiBurstState();
}

class _EmojiBurstState extends State<_EmojiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (_, __) {
      final progress = _controller.value;
      final fadeIn = (progress / 0.12).clamp(0.0, 1.0);
      final fadeOut = ((1 - progress) / 0.3).clamp(0.0, 1.0);
      final opacity = math.min(fadeIn, fadeOut);
      final scale = progress < 0.14
          ? 0.5 + progress / 0.14 * 0.7
          : 1.2 - (progress - 0.14) * 0.15;
      return Positioned(
        left: widget.data.left * MediaQuery.sizeOf(context).width,
        top: widget.height * (0.82 - progress * 0.62),
        child: Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(
              math.sin(progress * math.pi * 2) * 10 +
                  widget.data.drift * progress,
              0,
            ),
            child: Transform.rotate(
              angle: math.sin(progress * math.pi * 2) * 0.16,
              child: Transform.scale(
                scale: scale,
                child: Text(
                  widget.data.emoji,
                  style: TextStyle(
                    fontSize: widget.data.size,
                    shadows: const [
                      Shadow(color: Colors.black54, blurRadius: 12),
                      Shadow(color: Color(0x99FF4F94), blurRadius: 20),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
