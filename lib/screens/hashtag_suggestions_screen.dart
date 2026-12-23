import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/hashtags/models/hashtag_model.dart';
import 'package:postgram/features/hashtags/repositories/hashtag_repository.dart';
import 'package:postgram/core/theme/design_tokens.dart';

const Color _ink = Color(0xFF181233);
const Color _muted = Color(0xFF8C86A3);
const Color _line = Color(0xFFEAE4F6);
const Color _page = Color(0xFFF7F5FC);

final _trendingHashtagsProvider =
    FutureProvider.autoDispose<List<HashtagModel>>((ref) async {
  return ref.watch(hashtagRepositoryProvider).getTrendingHashtags(limit: 30);
});

/// Hashtag picker backed by the Firestore hashtag catalogue.
class HashtagSuggestionsScreen extends ConsumerStatefulWidget {
  const HashtagSuggestionsScreen({super.key});

  @override
  ConsumerState<HashtagSuggestionsScreen> createState() =>
      _HashtagSuggestionsScreenState();
}

class _HashtagSuggestionsScreenState
    extends ConsumerState<HashtagSuggestionsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final List<String> _selectedHashtags = [];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggle(String name) {
    setState(() {
      if (_selectedHashtags.contains(name)) {
        _selectedHashtags.remove(name);
      } else {
        _selectedHashtags.add(name);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final asyncHashtags = ref.watch(_trendingHashtagsProvider);
    final query =
        _searchController.text.trim().replaceAll('#', '').toLowerCase();

    return Scaffold(
      backgroundColor: _page,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: _ink, size: 24),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: AppBarTitleWithLogo(child: const Text(
          'Hashtag Suggestions',
          style:
              TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _ink),
        )),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _line),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Container(
              // minHeight instead of a fixed height: a TextField grows past a
              // hard 42px box (default content padding + line height, and any
              // system text scaling), which overflowed the Row on the bottom.
              // Letting it expand keeps the pill shape and kills the overflow.
              constraints: const BoxConstraints(minHeight: 42),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _line),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded, size: 18, color: _muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(fontSize: 13, color: _ink),
                      decoration: const InputDecoration(
                        hintText: 'Search for hashtags...',
                        hintStyle: TextStyle(fontSize: 13, color: _muted),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                  if (_searchController.text.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        setState(() {});
                      },
                      child: const Icon(Icons.close_rounded,
                          size: 16, color: _muted),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: asyncHashtags.when(
              loading: () => Center(
                child: CircularProgressIndicator(
                    color: context.palette.brand),
              ),
              error: (error, _) => _message(
                'Hashtags load हुन सकेन',
                'फेरि प्रयास गर्नुहोस्',
                onRetry: () => ref.invalidate(_trendingHashtagsProvider),
              ),
              data: (hashtags) {
                final filtered = query.isEmpty
                    ? hashtags
                    : hashtags
                        .where((h) => h.name.toLowerCase().contains(query))
                        .toList();
                if (filtered.isEmpty) {
                  return _message(
                    query.isEmpty
                        ? 'No hashtags yet'
                        : 'No matches for #$query',
                    query.isEmpty
                        ? 'Hashtags appear once people start tagging posts.'
                        : 'Try a different keyword.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: filtered.length + 1,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return const Padding(
                        padding: EdgeInsets.only(bottom: 4),
                        child: Text(
                          'Suggested Hashtags',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: _ink,
                          ),
                        ),
                      );
                    }
                    return _hashtagTile(filtered[index - 1]);
                  },
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        decoration: BoxDecoration(
          color: context.palette.surface,
          border: const Border(top: BorderSide(color: _line)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 46,
            child: ElevatedButton(
              onPressed: _selectedHashtags.isEmpty
                  ? null
                  : () {
                      if (context.canPop()) {
                        context.pop(List<String>.from(_selectedHashtags));
                      } else {
                        context.go('/home');
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: context.palette.brand,
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFFDCD5EE),
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(
                _selectedHashtags.isEmpty
                    ? 'Add Selected'
                    : 'Add Selected (${_selectedHashtags.length})',
                style: const TextStyle(
                    fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _hashtagTile(HashtagModel hashtag) {
    final selected = _selectedHashtags.contains(hashtag.name);
    return GestureDetector(
      onTap: () => _toggle(hashtag.name),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? context.palette.brand : _line,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: const Color(0xFFF1ECFC),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.tag_rounded,
                  size: 17, color: context.palette.brand),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '#${hashtag.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: _ink),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '${_compact(hashtag.postCount)} posts',
                    style: const TextStyle(fontSize: 11, color: _muted),
                  ),
                ],
              ),
            ),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: selected
                    ? context.palette.brand
                    : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? context.palette.brand : _line,
                ),
              ),
              child: selected
                  ? const Icon(Icons.check_rounded,
                      size: 14, color: Colors.white)
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _message(String title, String subtitle, {VoidCallback? onRetry}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w700, color: _ink),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: _muted),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              TextButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ],
        ),
      ),
    );
  }

  static String _compact(int value) {
    if (value >= 1000000) {
      final v = value / 1000000;
      return '${v.toStringAsFixed(v >= 10 ? 0 : 1)}M';
    }
    if (value >= 1000) {
      final v = value / 1000;
      return '${v.toStringAsFixed(v >= 10 ? 0 : 1)}K';
    }
    return '$value';
  }
}
