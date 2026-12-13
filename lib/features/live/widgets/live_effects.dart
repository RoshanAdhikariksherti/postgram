import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Pure Flutter overlays and color treatments. Nothing calls an AI service.
enum LiveVisualEffect {
  original('Original', Icons.videocam_outlined),
  floatingHearts('Floating Hearts', Icons.favorite_rounded),
  likePulse('Like Pulse', Icons.favorite_border_rounded),
  giftShower('Gift Shower', Icons.card_giftcard_rounded),
  emojiRain('Emoji Rain', Icons.emoji_emotions_rounded),
  followAlert('Follow Alert', Icons.person_add_alt_1_rounded),
  subscriberAlert('Subscriber Alert', Icons.workspace_premium_rounded),
  superChat('Super Chat Glow', Icons.chat_bubble_rounded),
  chatBubbles('Chat Bubbles', Icons.chat_bubble_outline_rounded),
  roseShower('Rose Shower', Icons.local_florist_rounded),
  coinBurst('Coin Burst', Icons.monetization_on_rounded),
  confetti('Confetti', Icons.celebration_rounded),
  fireworks('Fireworks', Icons.celebration_outlined),
  leaderboard('Leaderboard', Icons.leaderboard_rounded),
  webcamFrame('Webcam Frame', Icons.crop_free_rounded),
  neonFrame('Neon Frame', Icons.crop_rounded),
  animatedBorder('Animated Border', Icons.border_color_rounded),
  aurora('Aurora Glow', Icons.flare_rounded),
  bubbles('Floating Bubbles', Icons.bubble_chart_rounded),
  crown('Crown Spotlight', Icons.workspace_premium_rounded),
  snow('Snow Fall', Icons.ac_unit_rounded),
  glitch('Glitch Pulse', Icons.bolt_rounded),
  // Kept for older Firestore records; hidden from the effect picker.
  beauty('Beauty', Icons.face_retouching_natural_rounded),
  warm('Warm', Icons.wb_sunny_outlined),
  cool('Cool', Icons.ac_unit_rounded),
  dream('Dream', Icons.auto_awesome_rounded),
  hearts('Hearts', Icons.favorite_rounded),
  sparkle('Sparkle', Icons.auto_awesome_rounded);

  const LiveVisualEffect(this.label, this.icon);

  final String label;
  final IconData icon;
  String get id => name;

  static const options = <LiveVisualEffect>[
    original,
    floatingHearts,
    likePulse,
    giftShower,
    emojiRain,
    followAlert,
    subscriberAlert,
    superChat,
    chatBubbles,
    roseShower,
    coinBurst,
    confetti,
    fireworks,
    leaderboard,
    webcamFrame,
    neonFrame,
    animatedBorder,
    aurora,
    bubbles,
    crown,
    snow,
    glitch,
  ];

  static LiveVisualEffect fromId(String? id) {
    return switch (id) {
      'hearts' => floatingHearts,
      'sparkle' || 'dream' => aurora,
      'warm' || 'cool' => original,
      _ => LiveVisualEffect.values.firstWhere(
        (effect) => effect.name == id,
        orElse: () => original,
      ),
    };
  }

  String? get particle => switch (this) {
    floatingHearts || likePulse || hearts => '💖',
    giftShower => '🎁',
    emojiRain => '😍',
    followAlert => '👋',
    subscriberAlert => '⭐',
    superChat || chatBubbles => '💬',
    roseShower => '🌹',
    coinBurst => '🪙',
    leaderboard => '🏆',
    confetti => '🎉',
    fireworks => '✨',
    bubbles => '🫧',
    snow => '❄️',
    crown => '👑',
    sparkle => '✨',
    _ => null,
  };

  Color? get frameColor => switch (this) {
    neonFrame => const Color(0xFF43F5FF),
    webcamFrame => const Color(0xFF7C3AED),
    animatedBorder => const Color(0xFFE879F9),
    crown => const Color(0xFFFFD166),
    _ => null,
  };

  ColorFilter? get colorFilter => switch (this) {
    aurora || sparkle || dream => const ColorFilter.matrix(<double>[
      1.04,
      0,
      0,
      0,
      5,
      0,
      1.02,
      0,
      0,
      2,
      0,
      0,
      1.08,
      0,
      7,
      0,
      0,
      0,
      1,
      0,
    ]),
    glitch => const ColorFilter.matrix(<double>[
      1.1,
      0,
      0,
      0,
      5,
      0,
      0.96,
      0,
      0,
      0,
      0,
      0,
      1.1,
      0,
      5,
      0,
      0,
      0,
      1,
      0,
    ]),
    beauty => const ColorFilter.matrix(<double>[
      1.04,
      0,
      0,
      0,
      5,
      0,
      1.03,
      0,
      0,
      4,
      0,
      0,
      1.02,
      0,
      2,
      0,
      0,
      0,
      1,
      0,
    ]),
    warm => const ColorFilter.matrix(<double>[
      1.08,
      0,
      0,
      0,
      4,
      0,
      1.02,
      0,
      0,
      1,
      0,
      0,
      0.91,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ]),
    cool => const ColorFilter.matrix(<double>[
      0.93,
      0,
      0,
      0,
      0,
      0,
      1.01,
      0,
      0,
      1,
      0,
      0,
      1.10,
      0,
      4,
      0,
      0,
      0,
      1,
      0,
    ]),
    _ => null,
  };
}

Future<LiveVisualEffect?> showLiveEffectPicker(
  BuildContext context,
  LiveVisualEffect selected,
) {
  final palette = context.palette;
  return showModalBottomSheet<LiveVisualEffect>(
    context: context,
    backgroundColor: palette.elevated,
    showDragHandle: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 0, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Live effects',
              style: TextStyle(
                color: palette.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 19,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Tap an effect to show it to everyone watching.',
              style: TextStyle(color: palette.textSecondary, fontSize: 12),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 112,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(right: 18, bottom: 2),
                itemCount: LiveVisualEffect.options.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, index) {
                  final effect = LiveVisualEffect.options[index];
                  final isSelected = effect == selected;
                  final accent = effect.frameColor ?? palette.brand;
                  return Material(
                    color: isSelected
                        ? accent.withValues(alpha: 0.2)
                        : palette.surface,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      onTap: () => Navigator.of(sheetContext).pop(effect),
                      borderRadius: BorderRadius.circular(18),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 104,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isSelected ? accent : palette.border,
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: accent.withValues(alpha: 0.18),
                                boxShadow: isSelected
                                    ? [
                                        BoxShadow(
                                          color: accent.withValues(alpha: 0.34),
                                          blurRadius: 18,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Icon(effect.icon, color: accent, size: 24),
                            ),
                            const SizedBox(height: 8),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                              ),
                              child: Text(
                                effect.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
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
    ),
  );
}

/// Applies a lightweight color look and animated frame/particle overlays.
class LiveEffectLayer extends StatelessWidget {
  const LiveEffectLayer({super.key, required this.effect, required this.child});

  final LiveVisualEffect effect;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final filter = effect.colorFilter;
    final video = filter == null
        ? child
        : ColorFiltered(colorFilter: filter, child: child);
    final glyph = effect.particle;
    final frame = effect.frameColor;
    if (glyph == null && frame == null) return video;

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(child: video),
        if (glyph != null)
          Positioned.fill(
            child: Opacity(
              opacity: 0.28,
              child: _AmbientParticles(glyph: glyph),
            ),
          ),
        if (frame != null)
          Positioned.fill(
            child: Opacity(
              opacity: 0.42,
              child: _AnimatedEffectFrame(color: frame),
            ),
          ),
      ],
    );
  }
}

class _AnimatedEffectFrame extends StatefulWidget {
  const _AnimatedEffectFrame({required this.color});

  final Color color;

  @override
  State<_AnimatedEffectFrame> createState() => _AnimatedEffectFrameState();
}

class _AnimatedEffectFrameState extends State<_AnimatedEffectFrame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        final pulse = 0.55 + math.sin(_controller.value * math.pi * 2) * 0.35;
        return Container(
          margin: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: widget.color.withValues(alpha: pulse),
              width: 3,
            ),
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: pulse * 0.55),
                blurRadius: 20,
                spreadRadius: 1,
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _AmbientParticles extends StatefulWidget {
  const _AmbientParticles({required this.glyph});

  final String glyph;

  @override
  State<_AmbientParticles> createState() => _AmbientParticlesState();
}

class _AmbientParticlesState extends State<_AmbientParticles>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: LayoutBuilder(
      builder: (context, constraints) => AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            for (var i = 0; i < 13; i++)
              _particle(i, constraints.maxWidth, constraints.maxHeight),
          ],
        ),
      ),
    ),
  );

  Widget _particle(int index, double width, double height) {
    final phase = (_controller.value + index / 13) % 1;
    final left = ((index * 43) % 97) / 100 * width;
    final drift = math.sin((phase + index) * math.pi * 2) * 13;
    final top = widget.glyph == '❄️' ? phase * height : (1 - phase) * height;
    final opacity = (math.sin(phase * math.pi) * 0.32).clamp(0.0, 0.32);
    final size = 17.0 + (index % 3) * 5;
    return Positioned(
      left: left,
      top: top,
      child: Opacity(
        opacity: opacity,
        child: Transform.translate(
          offset: Offset(drift, 0),
          child: Text(
            widget.glyph,
            style: TextStyle(
              fontSize: size,
              shadows: const [Shadow(color: Colors.black38, blurRadius: 6)],
            ),
          ),
        ),
      ),
    );
  }
}
