import 'dart:async';

import 'package:flutter/material.dart';
import 'package:postgram/features/live/repositories/live_stream_repository.dart';

/// Short on-screen animation for a gift received by every live viewer.
class LiveGiftBurst extends StatefulWidget {
  const LiveGiftBurst({super.key, required this.gift});

  final LiveGiftEvent? gift;

  @override
  State<LiveGiftBurst> createState() => _LiveGiftBurstState();
}

class _LiveGiftBurstState extends State<LiveGiftBurst> {
  Timer? _hideTimer;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _showForLatestGift();
  }

  @override
  void didUpdateWidget(covariant LiveGiftBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.gift?.id != widget.gift?.id) _showForLatestGift();
  }

  void _showForLatestGift() {
    _hideTimer?.cancel();
    final gift = widget.gift;
    if (gift == null ||
        DateTime.now().difference(gift.sentAt) > const Duration(seconds: 8)) {
      _visible = false;
      return;
    }
    _visible = true;
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _visible = false);
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gift = widget.gift;
    return IgnorePointer(
      child: Align(
        alignment: const Alignment(0.35, -0.32),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutBack,
              ),
              child: child,
            ),
          ),
          child: !_visible || gift == null
              ? const SizedBox.shrink(key: ValueKey('hidden'))
              : ConstrainedBox(
                  // Cap the width so a long username can never stretch the
                  // banner across the whole screen.
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.6,
                  ),
                  child: Container(
                    key: ValueKey(gift.id),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.68),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white24),
                      boxShadow: const [
                        BoxShadow(color: Color(0x669B6DFF), blurRadius: 18),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(gift.emoji, style: const TextStyle(fontSize: 28)),
                        const SizedBox(width: 9),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                gift.username,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'sent ${gift.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
