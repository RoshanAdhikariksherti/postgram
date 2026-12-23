import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Add a Sticker matching UIUX `x (55).png`.
///
/// Interactive search box, category filtering, sticker tiles, and trending strip
/// that return the selected sticker (`Map<String, String>`) to the caller.

const _violet = Color(0xFF7C3AED);

class StickerPickerScreen extends StatefulWidget {
  const StickerPickerScreen({super.key});

  @override
  State<StickerPickerScreen> createState() => _StickerPickerScreenState();
}

class _StickerPickerScreenState extends State<StickerPickerScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  int _selectedCategory = 0;

  final _categories = const [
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

  static const _allStickers = <({String label, String emoji, Color color, String category})>[
    (label: 'Emoji', emoji: '😀', color: Color(0xFFF97316), category: 'Emoji'),
    (label: 'Location', emoji: '📍', color: Color(0xFF3B82F6), category: 'Location'),
    (label: 'Mention', emoji: '@', color: Color(0xFFEC4899), category: 'Mention'),
    (label: 'Hashtag', emoji: '#', color: Color(0xFF22C55E), category: 'Hashtag'),
    (label: 'Link', emoji: '🔗', color: Color(0xFF6425ED), category: 'Link'),
    (label: 'Music', emoji: '🎵', color: Color(0xFFF59E0B), category: 'Music'),
    (label: 'Question', emoji: '?', color: Color(0xFF8B5CF6), category: 'Question'),
    (label: 'Poll', emoji: '📊', color: Color(0xFF14B8A6), category: 'Poll'),
    (label: 'Quiz', emoji: '❓', color: Color(0xFFEF4444), category: 'Quiz'),
    (label: 'Countdown', emoji: '⏱️', color: Color(0xFF6366F1), category: 'Countdown'),
    (label: 'GIF', emoji: 'GIF', color: Color(0xFFEC4899), category: 'GIFs'),
    (label: 'Weather', emoji: '⛅', color: Color(0xFF0EA5E9), category: 'Interactive'),
  ];

  static const _trending = <(String, String, Color)>[
    ('GOOD VIBES', '✨', Color(0xFFEC4899)),
    ('LOL', '😂', Color(0xFFF97316)),
    ('LOVE', '❤️', Color(0xFFEF4444)),
    ('FIRE', '🔥', Color(0xFF6425ED)),
    ('CHILL', '😎', Color(0xFF22C55E)),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _selectSticker(String label, String emoji) {
    context.pop({'label': label, 'emoji': emoji});
  }

  @override
  Widget build(BuildContext context) {
    final activeCategory = _categories[_selectedCategory];
    final filtered = _allStickers.where((s) {
      final matchesCat = activeCategory == 'All' ||
          s.category == activeCategory ||
          (activeCategory == 'Interactive' &&
              (s.label == 'Poll' ||
                  s.label == 'Question' ||
                  s.label == 'Quiz' ||
                  s.label == 'Countdown' ||
                  s.label == 'Weather'));
      final matchesQuery =
          _query.isEmpty || s.label.toLowerCase().contains(_query);
      return matchesCat && matchesQuery;
    }).toList();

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
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              onChanged: (v) =>
                                  setState(() => _query = v.trim().toLowerCase()),
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 13),
                              decoration: InputDecoration(
                                hintText: 'Search stickers...',
                                hintStyle: TextStyle(
                                    color: context.palette.textMuted,
                                    fontSize: 13),
                                border: InputBorder.none,
                                isDense: true,
                              ),
                            ),
                          ),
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
                          color: selected
                              ? Colors.white
                              : context.palette.textMuted,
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
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        'No stickers match "$_query"',
                        style: TextStyle(
                            color: context.palette.textMuted, fontSize: 13),
                      ),
                    )
                  : GridView.count(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      crossAxisCount: 3,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 1.05,
                      children: [
                        for (final item in filtered)
                          _tile(item.label, item.emoji, item.color),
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
                      Flexible(
                        child: Text('Trending Stickers',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 14)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 62,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _trending.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, i) {
                        final t = _trending[i];
                        return GestureDetector(
                          onTap: () => _selectSticker(t.$1, t.$2),
                          child: Container(
                            width: 62,
                            decoration: BoxDecoration(
                              color: t.$3,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            alignment: Alignment.center,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(t.$2,
                                        style: const TextStyle(fontSize: 22)),
                                  ),
                                ),
                                Text(
                                  t.$1,
                                  maxLines: 1,
                                  textAlign: TextAlign.center,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 8.5,
                                  ),
                                ),
                              ],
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

  Widget _tile(String label, String emoji, Color color) => GestureDetector(
        onTap: () => _selectSticker(label, emoji),
        child: Container(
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
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(emoji, style: const TextStyle(fontSize: 22)),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      );
}
