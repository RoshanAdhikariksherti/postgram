import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Add a Sticker matching UIUX `x (55).png`.
///
/// Small controls: search box, category tab chips (All, Emoji, GIFs,
/// Interactive, Location, Music, Hashtag, Poll, Question, Countdown),
/// interactive sticker tiles and a trending sticker strip.

const _violet = Color(0xFF7C3AED);

class StickerPickerScreen extends StatefulWidget {
  const StickerPickerScreen({super.key});

  @override
  State<StickerPickerScreen> createState() => _StickerPickerScreenState();
}

class _StickerPickerScreenState extends State<StickerPickerScreen> {
  final _categories = [
    'All',
    'Emoji',
    'GIFs',
    'Interactive',
    'Location',
    'Music',
    'Hashtag',
    'Poll',
    'Question',
    'Countdown',
    'Mention',
    'Quiz',
    'Link',
  ];

  int _selectedCategory = 0;

  static const _trending = <(String, Color)>[
    ('GOOD VIBES', Color(0xFFEC4899)),
    ('', Color(0xFFF97316)),
    ('', Color(0xFFEF4444)),
    ('', Color(0xFF6425ED)),
    ('', Color(0xFF22C55E)),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF12101F),
      body: SafeArea(
        child: Column(
          children: [
            // Header with search.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 42,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1D1A2E),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF2C2742)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.search_rounded,
                              color: context.palette.textMuted, size: 20),
                          const SizedBox(width: 8),
                          Text('Search stickers...',
                              style: TextStyle(
                                  color: context.palette.textMuted, fontSize: 13)),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => context.pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),

            // Category chips.
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final selected = _selectedCategory == i;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedCategory = i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 15),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected ? _violet : const Color(0xFF1D1A2E),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color:
                                selected ? _violet : const Color(0xFF2C2742)),
                      ),
                      child: Text(
                        _categories[i],
                        style: TextStyle(
                          color:
                              selected ? Colors.white : context.palette.textMuted,
                          fontSize: 12,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 12),

            // Interactive sticker tiles grid.
            Expanded(
              child: GridView.count(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                crossAxisCount: 3,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.05,
                children: [
                  _tile('Emoji', '😀', const Color(0xFFF97316)),
                  _tile('Location', '📍', const Color(0xFF3B82F6)),
                  _tile('Mention', '@', const Color(0xFFEC4899)),
                  _tile('Hashtag', '#', const Color(0xFF22C55E)),
                  _tile('Link', '🔗', const Color(0xFF6425ED)),
                  _tile('Music', '🎵', const Color(0xFFF59E0B)),
                  _tile('Question', '?', const Color(0xFF8B5CF6)),
                  _tile('Poll', '📊', const Color(0xFF14B8A6)),
                  _tile('Quiz', '❓', const Color(0xFFEF4444)),
                  _tile('Countdown', '⏱️', const Color(0xFF6366F1)),
                  _tile('GIF', 'GIF', const Color(0xFFEC4899)),
                  _tile('Weather', '⛅', const Color(0xFF0EA5E9)),
                ],
              ),
            ),

            // Trending stickers strip.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Text('Trending Stickers',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14)),
                    ],
                  ),
                  SizedBox(
                    height: 62,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _trending.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, i) {
                        final t = _trending[i];
                        return Container(
                          width: 62,
                          decoration: BoxDecoration(
                            color: t.$2,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          alignment: Alignment.center,
                          child: t.$1.isEmpty
                              ? const Text('😂', style: TextStyle(fontSize: 28))
                              : Text(
                                  t.$1,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 9,
                                  ),
                                ),
                        );
                      },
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

  Widget _tile(String label, String emoji, Color color) => Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1D1A2E),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF2C2742)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: Text(emoji, style: const TextStyle(fontSize: 22)),
            ),
            const SizedBox(height: 6),
            Text(label,
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      );
}
