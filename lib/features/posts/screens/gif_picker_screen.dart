import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/posts/repositories/gif_repository.dart';

/// Searches GIPHY through the Postgram backend and returns the chosen GIF URL
/// to the composer (`context.push<String>('/gif-picker')`).
class GifPickerScreen extends StatefulWidget {
  const GifPickerScreen({super.key, GifRepository? repository})
      : _repository = repository;

  final GifRepository? _repository;

  @override
  State<GifPickerScreen> createState() => _GifPickerScreenState();
}

class _GifPickerScreenState extends State<GifPickerScreen> {
  static const _pageSize = 24;
  static const _categories = <_GifCategory>[
    _GifCategory('Reactions', 'reaction', Icons.favorite_border),
    _GifCategory('Funny', 'funny', Icons.sentiment_satisfied_alt),
    _GifCategory('Celebrations', 'celebrate', Icons.celebration_outlined),
    _GifCategory('Animals', 'animals', Icons.pets_outlined),
    _GifCategory('Love', 'love', Icons.favorite),
  ];

  late final GifRepository _repository =
      widget._repository ?? GifRepository();
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _debounce;

  List<GifResult> _gifs = [];
  // Recent = GIFs the user actually picked in this session.
  final List<GifResult> _recent = [];
  String _query = '';
  String? _activeCategory;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _nextOffset = 0;
  String? _error;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _load(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_hasMore || _loadingMore || _loading) return;
    if (_scrollController.position.extentAfter < 300) _load(reset: false);
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      final query = value.trim();
      if (query == _query && _activeCategory == null) return;
      _activeCategory = null;
      _query = query;
      _load(reset: true);
    });
  }

  void _selectCategory(_GifCategory category) {
    _searchController.clear();
    setState(() {
      _activeCategory = category.id;
      _query = category.term;
    });
    _load(reset: true);
  }

  void _clearFilters() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() {
      _activeCategory = null;
      _query = '';
    });
    _load(reset: true);
  }

  Future<void> _load({required bool reset}) async {
    final requestId = ++_requestId;
    final offset = reset ? 0 : _nextOffset;
    setState(() {
      if (reset) {
        _loading = true;
        _error = null;
      } else {
        _loadingMore = true;
      }
    });

    try {
      final page = _query.isEmpty
          ? await _repository.trending(limit: _pageSize, offset: offset)
          : await _repository.search(_query,
              limit: _pageSize, offset: offset);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _gifs = reset ? page.gifs : [..._gifs, ...page.gifs];
        _nextOffset = page.nextOffset;
        _hasMore = page.hasMore && page.gifs.isNotEmpty;
        _loading = false;
        _loadingMore = false;
      });
    } on GifRepositoryException catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = e.message;
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  void _pick(GifResult gif) {
    _recent.removeWhere((g) => g.id == gif.id);
    _recent.insert(0, gif);
    if (_recent.length > 12) _recent.removeLast();
    context.pop(gif.imageUrl);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.arrow_back, color: palette.textPrimary),
                    tooltip: 'Back',
                    onPressed: () => context.pop(),
                  ),
                  Expanded(
                    child: Text(
                      'Choose a GIF',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onChanged: _onSearchChanged,
                onSubmitted: (value) {
                  _debounce?.cancel();
                  _activeCategory = null;
                  _query = value.trim();
                  _load(reset: true);
                },
                decoration: InputDecoration(
                  hintText: 'Search GIFs',
                  prefixIcon: Icon(Icons.search, color: palette.textSecondary),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          tooltip: 'Clear search',
                          onPressed: _clearFilters,
                        ),
                  filled: true,
                  fillColor: palette.surface,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final category = _categories[index];
                  final selected = _activeCategory == category.id;
                  return ChoiceChip(
                    avatar: Icon(category.icon, size: 16),
                    label: Text(category.label),
                    selected: selected,
                    onSelected: (_) => selected
                        ? _clearFilters()
                        : _selectCategory(category),
                  );
                },
              ),
            ),
            Expanded(child: _buildBody(palette)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(Palette palette) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.wifi_off_rounded, color: palette.textMuted, size: 40),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => _load(reset: true),
                child: const Text('Try again'),
              ),
            ],
          ),
          ),
        ),
      );
    }
    if (_gifs.isEmpty) {
      return Center(
        child: Text(
          _query.isEmpty ? 'No GIFs available right now.' : 'No GIFs found for "$_query".',
          style: TextStyle(color: palette.textMuted),
        ),
      );
    }

    return CustomScrollView(
      controller: _scrollController,
      slivers: [
        if (_recent.isNotEmpty && _query.isEmpty) ...[
          SliverToBoxAdapter(child: _sectionTitle('Recent', palette)),
          SliverToBoxAdapter(child: _recentStrip(palette)),
        ],
        SliverToBoxAdapter(
          child: _sectionTitle(
            _query.isEmpty ? 'Trending GIFs' : 'Results',
            palette,
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.2,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) => _gifTile(_gifs[index], palette),
              childCount: _gifs.length,
            ),
          ),
        ),
        if (_loadingMore)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
      ],
    );
  }

  Widget _sectionTitle(String text, Palette palette) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Text(
          text,
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      );

  Widget _recentStrip(Palette palette) => SizedBox(
        height: 80,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: _recent.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, index) => SizedBox(
            width: 100,
            child: _gifTile(_recent[index], palette),
          ),
        ),
      );

  Widget _gifTile(GifResult gif, Palette palette) => Semantics(
        button: true,
        label: gif.title.isEmpty ? 'GIF' : gif.title,
        child: GestureDetector(
          onTap: () => _pick(gif),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              gif.thumbnailUrl.isNotEmpty ? gif.thumbnailUrl : gif.imageUrl,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : ColoredBox(color: palette.surface),
              errorBuilder: (_, __, ___) => ColoredBox(
                color: palette.surface,
                child: Icon(Icons.gif_box_outlined, color: palette.textMuted),
              ),
            ),
          ),
        ),
      );
}

class _GifCategory {
  const _GifCategory(this.label, this.term, this.icon);

  final String label;
  final String term;
  final IconData icon;

  String get id => term;
}
