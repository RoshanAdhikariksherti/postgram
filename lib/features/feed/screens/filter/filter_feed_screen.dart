import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/app_colors.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/hashtags/repositories/hashtag_repository.dart';
import 'package:postgram/features/settings/repositories/feed_preferences_repository.dart';
import 'package:postgram/shared/models/user_profile.dart';
import 'models/feed_filter.dart';
import 'providers/feed_filter_provider.dart';

final _followingPeopleProvider = FutureProvider.autoDispose<List<UserProfile>>((
  ref,
) async {
  final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
  if (uid.isEmpty) return <UserProfile>[];
  return ref.watch(followRepositoryProvider).getFollowing(uid);
});

final _trendingTopicsProvider = FutureProvider.autoDispose<List<String>>((
  ref,
) async {
  final tags = await ref
      .watch(hashtagRepositoryProvider)
      .getTrendingHashtags(limit: 10);
  return tags.map((tag) => tag.name).toList();
});

/// Mockup #2 — Filter Your Feed.
class FilterFeedScreen extends ConsumerStatefulWidget {
  const FilterFeedScreen({super.key});

  @override
  ConsumerState<FilterFeedScreen> createState() => _FilterFeedScreenState();
}

class _FilterFeedScreenState extends ConsumerState<FilterFeedScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _topicController = TextEditingController();
  String _search = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      final next = _searchController.text.trim().toLowerCase();
      if (next != _search) setState(() => _search = next);
    });
    _restorePersistedFilter();
  }

  /// Seeds the provider with the last applied (persisted) filter so the
  /// screen opens showing the user's actual current filters.
  Future<void> _restorePersistedFilter() async {
    final repository = ref.read(feedPreferencesRepositoryProvider);
    final saved = await repository.getFeedFilter();
    if (saved == null || !mounted) return;
    try {
      final filter = FeedFilter.fromMap(saved);
      final current = ref.read(feedFilterProvider);
      if (current != filter && mounted) {
        ref.read(feedFilterProvider.notifier).applyFilter(filter);
      }
    } on ArgumentError {
      // Unknown enum names from older builds — ignore and keep defaults.
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _topicController.dispose();
    super.dispose();
  }

  Future<void> _applyFilters() async {
    final filter = ref.read(feedFilterProvider);
    try {
      await ref
          .read(feedPreferencesRepositoryProvider)
          .saveFeedFilter(filter.toMap());
      _snack('Filters applied to your feed.');
    } catch (_) {
      _snack('Could not save your filters. Check your connection.');
    }
    if (mounted) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/home');
      }
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _commitTopic(String raw) {
    final tag = raw.trim().replaceAll('#', '').replaceAll(RegExp(r'\s+'), '');
    _topicController.clear();
    FocusScope.of(context).unfocus();
    if (tag.isEmpty) return;
    HapticFeedback.selectionClick();
    ref.read(feedFilterProvider.notifier).selectHashtag(tag.toLowerCase());
  }

  List<_ActiveFilter> _activeFilters(FeedFilter filter) {
    final notifier = ref.read(feedFilterProvider.notifier);
    return [
      if (filter.contentType != ContentType.all)
        _ActiveFilter(
          filter.contentType.displayName,
          () => notifier.setContentType(ContentType.all),
        ),
      if (filter.dateRange != DateRange.anyTime)
        _ActiveFilter(
          filter.dateRange.displayName,
          () => notifier.setDateRange(DateRange.anyTime),
        ),
      for (final person in filter.selectedPeople)
        _ActiveFilter('@$person', () => notifier.deselectPerson(person)),
      for (final tag in filter.selectedHashtags)
        _ActiveFilter('#$tag', () => notifier.deselectHashtag(tag)),
      if (filter.mediaOnly)
        _ActiveFilter('Media only', () => notifier.setMediaOnly(false)),
      if (filter.followingOnly)
        _ActiveFilter('Following only', () => notifier.setFollowingOnly(false)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(feedFilterProvider);
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          physics: BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildTopBar(context),
              SizedBox(height: 18),
              _buildHero(context, filter),
              SizedBox(height: 22),
              _buildSearchBar(context),
              SizedBox(height: 22),
              _buildContentType(context, filter),
              SizedBox(height: 22),
              _buildDateRange(context, filter),
              SizedBox(height: 22),
              _buildPeopleSection(context, filter),
              SizedBox(height: 22),
              _buildTopicsSection(context, filter),
              SizedBox(height: 22),
              _buildToggles(context, filter),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _buildBottomBar(context, filter),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    final palette = context.palette;
    return Row(
      children: [
        if (context.canPop()) ...[
          _RoundIconButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Back',
            onTap: () => context.pop(),
          ),
          SizedBox(width: 10),
        ],
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: context.palette.brand.withValues(alpha: 0.28),
                blurRadius: 14,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Icon(
            Icons.send_rounded,
            color: context.palette.onMedia,
            size: 21,
          ),
        ),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Postgram',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: context.palette.brand,
                  letterSpacing: -0.5,
                ),
              ),
              Text(
                'Connect · Share · Belong',
                style: TextStyle(fontSize: 11.5, color: palette.textMuted),
              ),
            ],
          ),
        ),
        _RoundIconButton(
          icon: Icons.notifications_none_rounded,
          tooltip: 'Notifications',
          onTap: () => context.push('/notifications'),
        ),
        SizedBox(width: 8),
        _RoundIconButton(
          icon: Icons.edit_outlined,
          tooltip: 'Create post',
          onTap: () => context.push('/create-post'),
        ),
      ],
    );
  }

  Widget _buildHero(BuildContext context, FeedFilter filter) {
    final active = _activeFilters(filter);
    final count = active.length;
    return Container(
      padding: EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: context.palette.brand.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: context.palette.onMedia.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.tune_rounded,
                  color: context.palette.onMedia,
                  size: 22,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Filter your feed',
                      style: TextStyle(
                        color: context.palette.onMedia,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      count == 0
                          ? 'No filters active · showing everything'
                          : '$count active filter${count == 1 ? '' : 's'}',
                      style: TextStyle(
                        color: context.palette.onMedia.withValues(alpha: 0.85),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              if (count > 0)
                Material(
                  color: context.palette.onMedia,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(feedFilterProvider.notifier).clearAll();
                    },
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      child: Text(
                        'Reset',
                        style: TextStyle(
                          color: context.palette.brand,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (count > 0) ...[
            SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: active.map(_activeChip).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _activeChip(_ActiveFilter item) {
    return Container(
      padding: EdgeInsets.fromLTRB(12, 6, 4, 6),
      decoration: BoxDecoration(
        color: context.palette.onMedia.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            item.label,
            style: TextStyle(
              color: context.palette.onMedia,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(width: 2),
          InkWell(
            customBorder: CircleBorder(),
            onTap: () {
              HapticFeedback.selectionClick();
              item.onRemove();
            },
            child: Padding(
              padding: EdgeInsets.all(3),
              child: Icon(
                Icons.close_rounded,
                size: 15,
                color: context.palette.onMedia,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    final palette = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
        boxShadow: [
          BoxShadow(
            color: context.palette.shadow,
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        style: TextStyle(fontSize: 15.5, color: palette.textPrimary),
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: 'Search people or topics',
          hintStyle: TextStyle(fontSize: 15.5, color: palette.textMuted),
          contentPadding: EdgeInsets.symmetric(vertical: 16),
          prefixIcon: Icon(Icons.search_rounded, color: palette.textMuted),
          suffixIcon: _search.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear',
                  onPressed: _searchController.clear,
                  icon: Icon(Icons.close_rounded, color: palette.textMuted),
                ),
        ),
      ),
    );
  }

  Widget _sectionHeader(
    BuildContext context,
    String title, {
    String? caption,
    Widget? trailing,
  }) {
    final palette = context.palette;
    return Padding(
      padding: EdgeInsets.only(left: 4, right: 4, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
                if (caption != null)
                  Text(
                    caption,
                    style: TextStyle(fontSize: 12, color: palette.textMuted),
                  ),
              ],
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _buildContentType(BuildContext context, FeedFilter filter) {
    final notifier = ref.read(feedFilterProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          context,
          'Content type',
          caption: 'Choose the kind of posts you want to see',
        ),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.35,
          children: ContentType.values
              .map(
                (type) => _SelectTile(
                  icon: type.icon,
                  selectedIcon: type.filledIcon,
                  label: type.displayName,
                  selected: filter.contentType == type,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    notifier.setContentType(type);
                  },
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _buildDateRange(BuildContext context, FeedFilter filter) {
    final palette = context.palette;
    final notifier = ref.read(feedFilterProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          context,
          'Time range',
          caption: 'Only show posts from this period',
        ),
        Container(
          padding: EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: palette.subtle,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: DateRange.values.map((range) {
              final selected = filter.dateRange == range;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    notifier.setDateRange(range);
                  },
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    padding: EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? palette.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: context.palette.shadow,
                                blurRadius: 10,
                                offset: Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        range.displayName,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: selected
                              ? context.palette.brand
                              : palette.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildPeopleSection(BuildContext context, FeedFilter filter) {
    final peopleAsync = ref.watch(_followingPeopleProvider);
    final all = peopleAsync.valueOrNull ?? const <UserProfile>[];
    final visible = all
        .where(
          (p) =>
              _search.isEmpty ||
              p.displayName.toLowerCase().contains(_search) ||
              p.username.toLowerCase().contains(_search),
        )
        .take(12)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          context,
          'People',
          caption: filter.selectedPeople.isEmpty
              ? 'Posts from everyone you follow'
              : '${filter.selectedPeople.length} selected',
          trailing: TextButton.icon(
            onPressed: all.isEmpty ? null : () => _pickPeople(all),
            icon: Icon(Icons.tune_rounded, size: 16),
            label: Text('Manage'),
            style: TextButton.styleFrom(
              foregroundColor: context.palette.brand,
              textStyle: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        _Panel(
          padding: EdgeInsets.symmetric(vertical: 14),
          child: peopleAsync.when(
            loading: () => SizedBox(
              height: 92,
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
            error: (_, __) =>
                _emptyNote(context, 'Could not load the people you follow.'),
            data: (_) {
              if (all.isEmpty) {
                return _emptyNote(
                  context,
                  'Follow people to filter your feed by them.',
                );
              }
              if (visible.isEmpty) {
                return _emptyNote(context, 'No people match "$_search".');
              }
              return SizedBox(
                height: 92,
                child: ListView.separated(
                  padding: EdgeInsets.symmetric(horizontal: 14),
                  scrollDirection: Axis.horizontal,
                  itemCount: visible.length,
                  separatorBuilder: (context, index) => SizedBox(width: 6),
                  itemBuilder: (context, index) {
                    final person = visible[index];
                    return _personTile(
                      context,
                      person,
                      filter.selectedPeople.contains(person.username),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _emptyNote(BuildContext context, String text) {
    return SizedBox(
      height: 92,
      child: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: context.palette.textMuted),
          ),
        ),
      ),
    );
  }

  Widget _personTile(BuildContext context, UserProfile person, bool selected) {
    final palette = context.palette;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        ref.read(feedFilterProvider.notifier).togglePerson(person.username);
      },
      child: SizedBox(
        width: 66,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: Duration(milliseconds: 220),
              padding: EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: selected ? AppColors.primaryGradient : null,
                border: selected
                    ? null
                    : Border.all(color: palette.border, width: 1.5),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.surface,
                    ),
                    child: AvatarWidget(
                      photoUrl: person.photoUrl,
                      name: person.displayName,
                      radius: 22,
                    ),
                  ),
                  if (selected)
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: context.palette.onMedia,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.check_circle_rounded,
                          size: 18,
                          color: context.palette.brand,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(height: 6),
            Text(
              person.displayName.split(' ').first,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: palette.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopicsSection(BuildContext context, FeedFilter filter) {
    final palette = context.palette;
    final trending =
        ref.watch(_trendingTopicsProvider).valueOrNull ?? const <String>[];
    final suggestions = trending
        .where((t) => _search.isEmpty || t.toLowerCase().contains(_search))
        .toList();
    final tags = <String>{...filter.selectedHashtags, ...suggestions}.toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          context,
          'Topics & hashtags',
          caption: 'Add the topics you care about most',
        ),
        _Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _topicController,
                      textInputAction: TextInputAction.done,
                      onSubmitted: _commitTopic,
                      style: TextStyle(color: palette.textPrimary),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Type a topic, e.g. flutter',
                        hintStyle: TextStyle(color: palette.textMuted),
                        prefixIcon: Icon(
                          Icons.tag_rounded,
                          color: context.palette.brand,
                        ),
                        filled: true,
                        fillColor: palette.subtle,
                        contentPadding: EdgeInsets.symmetric(vertical: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 8),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () => _commitTopic(_topicController.text),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.palette.brand,
                        foregroundColor: context.palette.onMedia,
                        elevation: 0,
                        padding: EdgeInsets.symmetric(horizontal: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        'Add',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
              if (tags.isNotEmpty) ...[
                SizedBox(height: 16),
                Text(
                  filter.selectedHashtags.isEmpty
                      ? 'Trending now'
                      : 'Trending & selected',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textMuted,
                  ),
                ),
                SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: tags
                      .map(
                        (tag) => _TagChip(
                          label: '#$tag',
                          selected: filter.selectedHashtags.contains(tag),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            ref
                                .read(feedFilterProvider.notifier)
                                .toggleHashtag(tag);
                          },
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildToggles(BuildContext context, FeedFilter filter) {
    final notifier = ref.read(feedFilterProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          context,
          'Refine',
          caption: 'Extra controls for what appears',
        ),
        _Panel(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            children: [
              _toggleRow(
                context,
                icon: Icons.perm_media_outlined,
                title: 'Media only',
                subtitle: 'Hide text-only posts',
                value: filter.mediaOnly,
                onChanged: notifier.setMediaOnly,
              ),
              Divider(height: 1, color: context.palette.border),
              _toggleRow(
                context,
                icon: Icons.people_outline_rounded,
                title: 'Following only',
                subtitle: 'Hide suggested and promoted posts',
                value: filter.followingOnly,
                onChanged: notifier.setFollowingOnly,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _toggleRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final palette = context.palette;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: context.palette.brand.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: context.palette.brand, size: 20),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: palette.textMuted),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: context.palette.onBrand,
            activeTrackColor: context.palette.brand,
            onChanged: (next) {
              HapticFeedback.selectionClick();
              onChanged(next);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context, FeedFilter filter) {
    final palette = context.palette;
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        12 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.border)),
        boxShadow: [
          BoxShadow(
            color: context.palette.shadow,
            blurRadius: 20,
            offset: Offset(0, -6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            filter.hasFilters
                ? 'Your feed will update with these settings'
                : "No filters applied — you'll see your full feed",
            style: TextStyle(fontSize: 12.5, color: palette.textMuted),
          ),
          SizedBox(height: 10),
          _GradientButton(
            label: 'Apply filters',
            icon: Icons.check_rounded,
            onTap: _applyFilters,
          ),
        ],
      ),
    );
  }

  Future<void> _pickPeople(List<UserProfile> people) async {
    final queryController = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        final palette = sheetContext.palette;
        final height = MediaQuery.of(sheetContext).size.height * 0.78;
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: SizedBox(
            height: height,
            child: StatefulBuilder(
              builder: (context, setSheetState) {
                final query = queryController.text.trim().toLowerCase();
                final matches = people
                    .where(
                      (p) =>
                          query.isEmpty ||
                          p.displayName.toLowerCase().contains(query) ||
                          p.username.toLowerCase().contains(query),
                    )
                    .toList();
                return Column(
                  children: [
                    SizedBox(height: 10),
                    Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: palette.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(20, 16, 12, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Filter by people',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: palette.textPrimary,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(sheetContext).pop(),
                            child: Text(
                              'Done',
                              style: TextStyle(
                                color: context.palette.brand,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 6,
                      ),
                      child: TextField(
                        controller: queryController,
                        onChanged: (_) => setSheetState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search people',
                          prefixIcon: Icon(Icons.search_rounded),
                          filled: true,
                          fillColor: palette.subtle,
                          contentPadding: EdgeInsets.symmetric(vertical: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: matches.isEmpty
                          ? Center(
                              child: Text(
                                people.isEmpty
                                    ? 'Follow people to see them here.'
                                    : 'No people found.',
                                style: TextStyle(color: palette.textMuted),
                              ),
                            )
                          : Consumer(
                              builder: (context, sheetRef, _) {
                                final selected = sheetRef
                                    .watch(feedFilterProvider)
                                    .selectedPeople;
                                return ListView.builder(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  itemCount: matches.length,
                                  itemBuilder: (context, index) {
                                    final person = matches[index];
                                    final isSelected = selected.contains(
                                      person.username,
                                    );
                                    return ListTile(
                                      onTap: () => sheetRef
                                          .read(feedFilterProvider.notifier)
                                          .togglePerson(person.username),
                                      leading: AvatarWidget(
                                        photoUrl: person.photoUrl,
                                        name: person.displayName,
                                        radius: 20,
                                      ),
                                      title: Text(
                                        person.displayName,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: palette.textPrimary,
                                        ),
                                      ),
                                      trailing: Icon(
                                        isSelected
                                            ? Icons.check_circle_rounded
                                            : Icons
                                                  .radio_button_unchecked_rounded,
                                        color: isSelected
                                            ? context.palette.brand
                                            : palette.textMuted,
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                    ),
                    SizedBox(height: 12),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
    queryController.dispose();
  }
}

class _ActiveFilter {
  const _ActiveFilter(this.label, this.onRemove);

  final String label;
  final VoidCallback onRemove;
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
        boxShadow: [
          BoxShadow(
            color: context.palette.shadow,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.surface,
        shape: CircleBorder(side: BorderSide(color: palette.border)),
        child: InkWell(
          customBorder: CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(icon, size: 21, color: palette.textPrimary),
          ),
        ),
      ),
    );
  }
}

class _SelectTile extends StatelessWidget {
  const _SelectTile({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = selected ? context.palette.onBrand : palette.textPrimary;
    return AnimatedContainer(
      duration: Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        gradient: selected ? AppColors.primaryGradient : null,
        color: selected ? null : palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected ? Colors.transparent : palette.border,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: context.palette.brand.withValues(alpha: 0.25),
                  blurRadius: 14,
                  offset: Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(selected ? selectedIcon : icon, size: 22, color: fg),
                SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = selected ? context.palette.onBrand : palette.textSecondary;
    return AnimatedContainer(
      duration: Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: selected ? context.palette.brand : palette.subtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: selected ? Colors.transparent : palette.border,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  Icon(
                    Icons.check_rounded,
                    size: 14,
                    color: context.palette.onMedia,
                  ),
                  SizedBox(width: 4),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GradientButton extends StatelessWidget {
  const _GradientButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppColors.primaryGradient,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: context.palette.brand.withValues(alpha: 0.3),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: context.palette.onMedia, size: 21),
                  SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                      color: context.palette.onMedia,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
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
