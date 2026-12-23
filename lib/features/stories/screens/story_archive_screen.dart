import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/stories/repositories/stories_repository.dart';
import 'package:postgram/shared/models/story_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Archive view backed by stories moved to `story_archive` by the scheduled
/// cleanup function. Counts and thumbnails come from the stored story itself.
class StoryArchiveScreen extends ConsumerStatefulWidget {
  const StoryArchiveScreen({super.key});

  @override
  ConsumerState<StoryArchiveScreen> createState() => _StoryArchiveScreenState();
}

class _StoryArchiveScreenState extends ConsumerState<StoryArchiveScreen> {
  int _filter = 0;
  bool _calendarView = true;
  bool _showAllStories = false;
  DateTime? _selectedDay;
  String? _selectedStoryId;
  DateTime _visibleMonth = DateTime(DateTime.now().year, DateTime.now().month);
  bool _autoArchive = true;
  bool _sweeping = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrapArchive());
  }

  /// Loads the auto-archive preference and runs a one-time client-side sweep so
  /// stories that already expired land in the archive instantly, without
  /// waiting for the scheduled cleanup function (which also works where the
  /// cron is not deployed).
  Future<void> _bootstrapArchive() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null || uid.isEmpty) return;
    final repo = ref.read(storiesRepositoryProvider);
    try {
      final enabled = await repo.getAutoArchivePreference(uid);
      if (mounted) setState(() => _autoArchive = enabled);
    } catch (_) {
      // Default to archiving when the preference cannot be read.
    }
    setState(() => _sweeping = true);
    try {
      await repo.autoArchiveExpiredOwn(uid);
    } catch (_) {
      // The archive stream still reflects whatever the cron archived.
    } finally {
      if (mounted) setState(() => _sweeping = false);
    }
  }

  Future<void> _toggleAutoArchive(bool value) async {
    setState(() => _autoArchive = value);
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    try {
      await ref
          .read(storiesRepositoryProvider)
          .setAutoArchivePreference(uid, value);
      if (value) {
        await ref.read(storiesRepositoryProvider).autoArchiveExpiredOwn(uid);
      }
    } catch (_) {
      // Preference persists best-effort; the per-story flag still applies.
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      return Scaffold(
        backgroundColor: palette.background,
        body: Center(
          child: Text('Sign in to view your story archive.',
              style: TextStyle(color: palette.textSecondary)),
        ),
      );
    }

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: palette.textPrimary),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: AppBarTitleWithLogo(
            child: Text('Story Archive',
                style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700))),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: _calendarView ? 'Hide calendar' : 'Show calendar',
            onPressed: () => setState(() => _calendarView = !_calendarView),
            icon: Icon(
                _calendarView ? Icons.grid_view_rounded : Icons.calendar_month,
                color: palette.textSecondary),
          ),
        ],
      ),
      body: StreamBuilder<List<StoryModel>>(
        stream: ref.read(storiesRepositoryProvider).streamArchivedStories(uid),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                    'Your archive could not be loaded. Check your connection and try again.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: palette.textSecondary)),
              ),
            );
          }
          if (!snapshot.hasData) {
            return Center(
                child: CircularProgressIndicator(color: palette.brand));
          }
          final allStories = snapshot.data!;
          final stories = allStories.where((story) {
            final typeMatches = _filter == 0 ||
                (_filter == 1 && story.mediaType == StoryMediaType.image) ||
                (_filter == 2 && story.mediaType == StoryMediaType.video);
            final monthMatches = _showAllStories ||
                (story.createdAt.year == _visibleMonth.year &&
                    story.createdAt.month == _visibleMonth.month);
            final dayMatches = _selectedDay == null ||
                (story.createdAt.year == _selectedDay!.year &&
                    story.createdAt.month == _selectedDay!.month &&
                    story.createdAt.day == _selectedDay!.day);
            return typeMatches && monthMatches && dayMatches;
          }).toList();

          return Stack(
            children: [
              ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 112),
                children: [
                  Card(
                    margin: EdgeInsets.zero,
                    child: SwitchListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      secondary: _sweeping
                          ? SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: palette.brand),
                            )
                          : Icon(Icons.archive_outlined,
                              color: palette.textSecondary),
                      title: const Text('Auto-archive expired stories'),
                      subtitle: Text(
                        _autoArchive
                            ? 'Expired stories are saved here automatically.'
                            : 'Expired stories are deleted, not archived.',
                      ),
                      value: _autoArchive,
                      onChanged: _sweeping ? null : _toggleAutoArchive,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _buildFilters(),
                  if (_calendarView) ...[
                    const SizedBox(height: 18),
                    _buildCalendar(allStories),
                  ],
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('ARCHIVED STORIES',
                          style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 13,
                              letterSpacing: 1.1,
                              fontWeight: FontWeight.w700)),
                      TextButton(
                        onPressed: () => setState(() {
                          _showAllStories = !_showAllStories;
                          _selectedDay = null;
                        }),
                        style: TextButton.styleFrom(
                          foregroundColor: palette.link,
                          visualDensity: VisualDensity.compact,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_showAllStories ? 'Show month' : 'See all'),
                            const SizedBox(width: 3),
                            const Icon(Icons.chevron_right_rounded, size: 17),
                          ],
                        ),
                      ),
                      Text('${stories.length}',
                          style: TextStyle(
                              color: palette.textMuted, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (stories.isEmpty)
                    _emptyArchive(allStories.isEmpty)
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: stories.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: .72,
                      ),
                      itemBuilder: (context, index) =>
                          _storyCard(stories[index]),
                    ),
                ],
              ),
              if (_selectedStoryId != null)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 18,
                  child: _actionBar(uid, allStories),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFilters() {
    final palette = context.palette;
    const labels = ['All Stories', 'Photos', 'Videos'];
    return Row(
      children: List.generate(labels.length, (index) {
        final selected = _filter == index;
        return Padding(
          padding: const EdgeInsets.only(right: 9),
          child: GestureDetector(
            onTap: () => setState(() => _filter = index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 10),
              decoration: BoxDecoration(
                color: selected ? palette.brand : palette.card,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Text(labels[index],
                  style: TextStyle(
                      color: selected ? palette.onBrand : palette.textSecondary,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      fontSize: 13)),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildCalendar(List<StoryModel> allStories) {
    final palette = context.palette;
    final days = allStories
        .where((story) =>
            story.createdAt.year == _visibleMonth.year &&
            story.createdAt.month == _visibleMonth.month)
        .map((story) => story.createdAt.day)
        .toSet();
    final firstWeekday =
        DateTime(_visibleMonth.year, _visibleMonth.month, 1).weekday % 7;
    final dayCount =
        DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;
    final cellCount = ((firstWeekday + dayCount + 6) ~/ 7) * 7;
    final weekdays = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.border)),
      child: Column(children: [
        Row(children: [
          Expanded(
              child: InkWell(
            onTap: () => _chooseMonth(allStories),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(_monthTitle(_visibleMonth),
                    style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w600)),
                const SizedBox(width: 5),
                Icon(Icons.expand_more_rounded,
                    color: palette.textSecondary, size: 18),
              ]),
            ),
          )),
          IconButton(
            onPressed: () => setState(() {
              _visibleMonth =
                  DateTime(_visibleMonth.year, _visibleMonth.month - 1);
              _selectedDay = null;
              _showAllStories = false;
            }),
            icon: Icon(Icons.chevron_left, color: palette.textSecondary),
          ),
          IconButton(
            onPressed: () => setState(() {
              _visibleMonth =
                  DateTime(_visibleMonth.year, _visibleMonth.month + 1);
              _selectedDay = null;
              _showAllStories = false;
            }),
            icon: Icon(Icons.chevron_right, color: palette.textSecondary),
          ),
        ]),
        Row(
            children: weekdays
                .map((day) => Expanded(
                        child: Center(
                            child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Text(day,
                          style: TextStyle(
                              color: palette.textMuted, fontSize: 11)),
                    ))))
                .toList()),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cellCount,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7, mainAxisExtent: 38),
          itemBuilder: (context, index) {
            final day = index - firstWeekday + 1;
            if (day < 1 || day > dayCount) return const SizedBox.shrink();
            final hasStory = days.contains(day);
            final selected = _selectedDay?.day == day &&
                _selectedDay?.month == _visibleMonth.month &&
                _selectedDay?.year == _visibleMonth.year;
            return InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: hasStory
                  ? () => setState(() {
                        _selectedDay = selected
                            ? null
                            : DateTime(
                                _visibleMonth.year, _visibleMonth.month, day);
                        _selectedStoryId = null;
                        _showAllStories = false;
                      })
                  : null,
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          color: selected ? palette.brand : Colors.transparent,
                          shape: BoxShape.circle),
                      child: Text('$day',
                          style: TextStyle(
                              color: selected
                                  ? palette.onBrand
                                  : hasStory
                                      ? palette.textPrimary
                                      : palette.textDisabled,
                              fontSize: 12)),
                    ),
                    if (hasStory)
                      Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                              color: palette.brand, shape: BoxShape.circle)),
                  ]),
            );
          },
        ),
      ]),
    );
  }

  Future<void> _chooseMonth(List<StoryModel> stories) async {
    final now = DateTime.now();
    final earliest = stories.isEmpty
        ? DateTime(now.year - 5)
        : stories
            .map((story) => story.createdAt)
            .reduce((a, b) => a.isBefore(b) ? a : b);
    final firstDate = DateTime(earliest.year, earliest.month, 1);
    final lastDate = DateTime(now.year, now.month + 1, 0);
    final current = DateTime(_visibleMonth.year, _visibleMonth.month, 1);
    final initialDate = current.isBefore(firstDate)
        ? firstDate
        : current.isAfter(lastDate)
            ? lastDate
            : current;
    final selected = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: 'Choose an archive month',
    );
    if (selected == null || !mounted) return;
    setState(() {
      _visibleMonth = DateTime(selected.year, selected.month);
      _selectedDay = null;
      _selectedStoryId = null;
      _showAllStories = false;
    });
  }

  Widget _storyCard(StoryModel story) {
    final palette = context.palette;
    final selected = _selectedStoryId == story.id;
    return GestureDetector(
      onTap: () =>
          setState(() => _selectedStoryId = selected ? null : story.id),
      child: Container(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: selected ? palette.brand : palette.border,
                width: selected ? 2.5 : 1)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(fit: StackFit.expand, children: [
            if (story.mediaType == StoryMediaType.image)
              CachedNetworkImage(
                  imageUrl: story.mediaUrl,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => ColoredBox(
                      color: palette.skeleton,
                      child: Icon(Icons.broken_image_outlined,
                          color: palette.textMuted)))
            else
              ColoredBox(
                color: palette.skeleton,
                child: Center(
                  child: Icon(Icons.videocam_outlined,
                      color: palette.textSecondary, size: 36),
                ),
              ),
            // Scrim over media: fixed black/white so labels stay legible on any photo.
            DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                  palette.scrim.withValues(alpha: .3),
                  Colors.transparent,
                  palette.scrim.withValues(alpha: .78)
                ]))),
            Positioned(
                top: 8,
                left: 8,
                child: Text(
                    '${_monthShort(story.createdAt.month)} ${story.createdAt.day}',
                    style: TextStyle(
                        color: palette.onMedia,
                        fontSize: 11,
                        fontWeight: FontWeight.w700))),
            if (story.mediaType == StoryMediaType.video)
              Center(
                  child: Icon(Icons.play_circle_fill,
                      color: palette.onMedia, size: 24)),
            Positioned(
                bottom: 8,
                left: 8,
                right: 8,
                child: Row(children: [
                  Icon(Icons.visibility_outlined,
                      color: palette.onMedia, size: 13),
                  const SizedBox(width: 4),
                  Text('${story.viewerUids.length}',
                      style: TextStyle(
                          color: palette.onMedia,
                          fontSize: 10,
                          fontWeight: FontWeight.w600)),
                ])),
          ]),
        ),
      ),
    );
  }

  Widget _emptyArchive(bool isEmpty) {
    final palette = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 22),
      decoration: BoxDecoration(
          color: palette.card, borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        Icon(Icons.auto_stories_outlined, color: palette.brand, size: 42),
        const SizedBox(height: 11),
        Text(isEmpty ? 'Your archive is empty' : 'No stories for this date',
            style: TextStyle(
                color: palette.textPrimary, fontWeight: FontWeight.w700)),
        const SizedBox(height: 5),
        Text(
            isEmpty
                ? 'Stories appear here after the archive cleanup runs.'
                : 'Try another day or month.',
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.textMuted, fontSize: 12)),
      ]),
    );
  }

  Widget _actionBar(String uid, List<StoryModel> stories) {
    final palette = context.palette;
    StoryModel? selected;
    for (final story in stories) {
      if (story.id == _selectedStoryId) selected = story;
    }
    if (selected == null) return const SizedBox.shrink();
    final story = selected;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
          color: palette.elevated,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: palette.border),
          boxShadow: [
            BoxShadow(
                color: palette.shadow, blurRadius: 18, offset: const Offset(0, 7))
          ]),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        _action(Icons.copy_rounded, 'Copy link', () async {
          await Clipboard.setData(ClipboardData(text: story.mediaUrl));
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Story media link copied.')));
          }
        }),
        _action(Icons.bookmark_add_outlined, 'Highlight',
            () => _createHighlight(story.id)),
        _action(Icons.refresh_rounded, 'Re-share',
            () => _reshare(uid, story)),
        _action(Icons.delete_outline_rounded, 'Delete',
            () => _confirmDelete(uid, story)),
      ]),
    );
  }

  Future<void> _reshare(String uid, StoryModel story) async {
    try {
      await ref.read(storiesRepositoryProvider).reshareFromArchive(
            storyId: story.id,
            authorUid: story.authorUid,
            currentUid: uid,
          );
      if (mounted) {
        setState(() => _selectedStoryId = null);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Story re-shared to your active stories.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Could not re-share this archived story.')),
        );
      }
    }
  }

  Future<void> _createHighlight(String storyId) async {
    final created = await context.push<bool>(
      '/highlights/new',
      extra: <String>[storyId],
    );
    if (mounted && created == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Story added to a highlight.')),
      );
    }
  }

  Widget _action(IconData icon, String label, VoidCallback onTap) {
    final palette = context.palette;
    return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, color: palette.textPrimary, size: 21),
              const SizedBox(height: 4),
              Text(label,
                  style: TextStyle(color: palette.textPrimary, fontSize: 11)),
            ])),
      );
  }

  Future<void> _confirmDelete(String uid, StoryModel story) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete archived story?'),
        content: const Text('This removes the story from your archive.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(storiesRepositoryProvider).deleteArchivedStory(
            storyId: story.id,
            authorUid: story.authorUid,
            currentUid: uid,
          );
      if (mounted) setState(() => _selectedStoryId = null);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not delete this archived story.')));
      }
    }
  }

  String _monthTitle(DateTime date) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    return '${months[date.month - 1]} ${date.year}';
  }

  String _monthShort(int month) => [
        'JAN',
        'FEB',
        'MAR',
        'APR',
        'MAY',
        'JUN',
        'JUL',
        'AUG',
        'SEP',
        'OCT',
        'NOV',
        'DEC'
      ][month - 1];
}
