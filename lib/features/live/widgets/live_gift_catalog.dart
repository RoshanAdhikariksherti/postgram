import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';

class LiveGiftOption {
  const LiveGiftOption(this.name, this.emoji, this.points, this.color);

  final String name;
  final String emoji;
  final int points;
  final Color color;
}

const liveGiftCatalog = <LiveGiftOption>[
  LiveGiftOption('Rose', '🌹', 10, Color(0xFFFF6B9A)),
  LiveGiftOption('Heart', '💖', 20, Color(0xFFFF4F81)),
  LiveGiftOption('Coffee', '☕', 30, Color(0xFFC88A5B)),
  LiveGiftOption('Clap', '👏', 40, Color(0xFFFFBD4A)),
  LiveGiftOption('Love', '💝', 60, Color(0xFFFF5AA5)),
  LiveGiftOption('Fire', '🔥', 80, Color(0xFFFF7547)),
  LiveGiftOption('Music', '🎵', 100, Color(0xFF9E87FF)),
  LiveGiftOption('Confetti', '🎉', 150, Color(0xFFFFC857)),
  LiveGiftOption('Trophy', '🏆', 250, Color(0xFFFFD166)),
  LiveGiftOption('Crown', '👑', 400, Color(0xFFFFD54F)),
  LiveGiftOption('Rocket', '🚀', 700, Color(0xFF76D7FF)),
  LiveGiftOption('Diamond', '💎', 1200, Color(0xFF69D9FF)),
  LiveGiftOption('Unicorn', '🦄', 2500, Color(0xFFEF89FF)),
  LiveGiftOption('Castle', '🏰', 5000, Color(0xFFB99AFF)),
  LiveGiftOption('Lion', '🦁', 10000, Color(0xFFFF9B54)),
  LiveGiftOption('Star Shower', '🌟', 25000, Color(0xFFFFDF70)),
];

Future<LiveGiftOption?> showLiveGiftPicker(BuildContext context) {
  final palette = context.palette;
  return showModalBottomSheet<LiveGiftOption>(
    context: context,
    isScrollControlled: true,
    backgroundColor: palette.elevated,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (sheetContext) {
      final height = MediaQuery.sizeOf(sheetContext).height;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Send a gift',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Icon(Icons.auto_awesome_rounded, color: palette.brand),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Choose a virtual gift to animate it for everyone watching.',
                style: TextStyle(color: palette.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: (height * 0.18).clamp(116.0, 148.0),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: liveGiftCatalog.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, index) {
                    final gift = liveGiftCatalog[index];
                    return Material(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(18),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => Navigator.of(sheetContext).pop(gift),
                        child: Container(
                          width: 96,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: palette.border),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0.9, end: 1),
                                duration: Duration(
                                  milliseconds: 420 + (index % 4) * 80,
                                ),
                                curve: Curves.easeOutBack,
                                builder: (_, scale, child) =>
                                    Transform.scale(scale: scale, child: child),
                                child: Text(
                                  gift.emoji,
                                  style: const TextStyle(fontSize: 34),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                gift.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.circle,
                                    size: 9,
                                    color: gift.color,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${gift.points}',
                                    style: TextStyle(
                                      color: palette.textSecondary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
