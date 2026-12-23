import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:postgram/core/design_system/typography.dart';
import 'package:postgram/features/posts/repositories/scheduled_posts_repository.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Screen for viewing and managing scheduled posts
class ScheduledPostsScreen extends ConsumerStatefulWidget {
  const ScheduledPostsScreen({super.key});

  @override
  ConsumerState<ScheduledPostsScreen> createState() =>
      _ScheduledPostsScreenState();
}

class _ScheduledPostsScreenState extends ConsumerState<ScheduledPostsScreen> {
  // Tab index: 0 = All Posts, 1 = Upcoming, 2 = Drafts, 3 = Published, 4 = Archived
  int _selectedTabIndex = 0;

  // Selected date for calendar
  DateTime _selectedDate = DateTime.now();

  // Format short month name
  String _formatMonthYear(DateTime date) {
    return DateFormat('MMMM yyyy').format(date);
  }

  // Format day number
  String _formatDay(DateTime date) {
    return date.day.toString();
  }

  // Format scheduled date
  String _formatScheduledDate(DateTime date) {
    return DateFormat('EEE, MMM d, yyyy • h:mm a').format(date);
  }

  // Get current month's days
  List<DateTime> _getMonthDays() {
    final year = _selectedDate.year;
    final month = _selectedDate.month;
    final lastDay = DateTime(
      year,
      month + 1,
      1,
    ).subtract(const Duration(days: 1));

    final days = <DateTime>[];
    for (int i = 1; i <= lastDay.day; i++) {
      days.add(DateTime(year, month, i));
    }
    return days;
  }

  // Get weekday names
  List<String> _getWeekdayNames() {
    return ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  }

  // Get the appropriate stream based on the selected tab
  Stream<List<PostModel>> _getPostsStream() {
    switch (_selectedTabIndex) {
      case 0: // All Posts
        return ref.watch(scheduledPostsRepositoryProvider).getScheduledPosts();
      case 1: // Upcoming
        return ref.watch(scheduledPostsRepositoryProvider).getUpcomingPosts();
      case 2: // Drafts
        return ref.watch(scheduledPostsRepositoryProvider).getDraftPosts();
      case 3: // Published
        return ref
            .watch(scheduledPostsRepositoryProvider)
            .getPublishedScheduledPosts();
      case 4: // Archived
        return ref
            .watch(scheduledPostsRepositoryProvider)
            .getArchivedScheduledPosts();
      default:
        return ref.watch(scheduledPostsRepositoryProvider).getScheduledPosts();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: context.palette.background,
      body: CustomScrollView(
        slivers: [
          // App Bar
          SliverAppBar(
            backgroundColor: context.palette.background,
            foregroundColor: isDark
                ? context.palette.card
                : context.palette.textPrimary,
            elevation: 0,
            floating: true,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, size: 24),
              onPressed: () => context.pop(),
            ),
            title: AppBarTitleWithLogo(
              child: Text(
                'Scheduled Posts',
                style: PostgramTypography.heading2Style(
                  context,
                  color: isDark
                      ? context.palette.card
                      : context.palette.textPrimary,
                ),
              ),
            ),
          ),

          // Content
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(PostgramSpacing.screenMargin),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Text(
                    'Your Schedule',
                    style: PostgramTypography.heading1Style(
                      context,
                      color: isDark
                          ? context.palette.card
                          : context.palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: PostgramSpacing.space1),
                  Text(
                    'Plan ahead. Post smarter. Grow your audience.',
                    style: PostgramTypography.bodyStyle(
                      context,
                      color: context.palette.textMuted,
                    ),
                  ),
                  const SizedBox(height: PostgramSpacing.space6),

                  // Calendar
                  _buildCalendar(context),
                  const SizedBox(height: PostgramSpacing.space6),

                  // Tab Navigation
                  _buildTabNavigation(context),
                  const SizedBox(height: PostgramSpacing.space4),

                  // Scheduled Posts List
                  _buildPostsList(context),

                  const SizedBox(height: PostgramSpacing.space4),

                  // Create Scheduled Post Button
                  _buildCreateButton(context),

                  const SizedBox(height: PostgramSpacing.space4),

                  // Tip Section
                  _buildTipSection(context),

                  const SizedBox(height: PostgramSpacing.space8),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendar(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final days = _getMonthDays();
    final weekdays = _getWeekdayNames();
    final currentDay = _selectedDate.day;

    // Find the first day of the month
    final firstDay = days.first;
    final firstDayWeekday = firstDay.weekday % 7; // 0 = Sunday

    // Add empty placeholders for days before the first day of the month
    final List<Widget> dayWidgets = [];

    // Add weekday headers
    final weekdayWidgets = weekdays.map((weekday) {
      return Expanded(
        child: Text(
          weekday,
          overflow: TextOverflow.ellipsis,
          style: PostgramTypography.labelSmallStyle(
            context,
            color: context.palette.textMuted,
          ),
          textAlign: TextAlign.center,
        ),
      );
    }).toList();

    // Add empty placeholders
    for (int i = 0; i < firstDayWeekday; i++) {
      dayWidgets.add(const SizedBox(width: 40));
    }

    // Add day buttons
    for (final day in days) {
      final isSelected =
          day.day == currentDay && day.month == _selectedDate.month;

      dayWidgets.add(
        GestureDetector(
          onTap: () {
            setState(() {
              _selectedDate = day;
            });
          },
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected ? context.palette.brand : Colors.transparent,
              shape: BoxShape.circle,
            ),
            child: Text(
              _formatDay(day),
              style: PostgramTypography.labelStyle(
                context,
                color: isSelected
                    ? context.palette.card
                    : (context.palette.textPrimary),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(PostgramSpacing.space4),
      decoration: BoxDecoration(
        color: isDark ? context.palette.surface : context.palette.card,
        borderRadius: BorderRadius.circular(PostgramSpacing.space4),
        border: Border.all(color: context.palette.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Month header with navigation
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded, size: 20),
                onPressed: () {
                  setState(() {
                    _selectedDate = DateTime(
                      _selectedDate.year,
                      _selectedDate.month - 1,
                      1,
                    );
                  });
                },
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              Flexible(
                child: Text(
                  _formatMonthYear(_selectedDate),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: PostgramTypography.heading3Style(
                    context,
                    color: isDark
                        ? context.palette.card
                        : context.palette.textPrimary,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded, size: 20),
                onPressed: () {
                  setState(() {
                    _selectedDate = DateTime(
                      _selectedDate.year,
                      _selectedDate.month + 1,
                      1,
                    );
                  });
                },
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          const SizedBox(height: PostgramSpacing.space3),
          // Weekday headers
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: weekdayWidgets,
          ),
          const SizedBox(height: PostgramSpacing.space2),
          // Days grid
          Wrap(
            spacing: PostgramSpacing.space2,
            runSpacing: PostgramSpacing.space1,
            children: dayWidgets,
          ),
        ],
      ),
    );
  }

  Widget _buildTabNavigation(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final tabs = ['All Posts', 'Upcoming', 'Drafts', 'Published', 'Archived'];

    return Container(
      decoration: BoxDecoration(
        color: isDark ? context.palette.surface : context.palette.card,
        borderRadius: BorderRadius.circular(PostgramSpacing.space4),
        border: Border.all(color: context.palette.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(PostgramSpacing.space2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: tabs.asMap().entries.map((entry) {
            final index = entry.key;
            final tab = entry.value;
            final isSelected = index == _selectedTabIndex;

            return GestureDetector(
              onTap: () {
                setState(() {
                  _selectedTabIndex = index;
                });
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: PostgramSpacing.space4,
                  vertical: PostgramSpacing.space2,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? context.palette.brand : Colors.transparent,
                  borderRadius: BorderRadius.circular(PostgramSpacing.space3),
                ),
                child: Text(
                  tab,
                  style: PostgramTypography.labelStyle(
                    context,
                    color: isSelected
                        ? context.palette.card
                        : (context.palette.textMuted),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildPostsList(BuildContext context) {
    return Consumer(
      builder: (context, ref, child) {
        final postsStream = _getPostsStream();

        return StreamBuilder<List<PostModel>>(
          stream: postsStream,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Center(
                child: Padding(
                  padding: EdgeInsets.all(PostgramSpacing.space8),
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(
                      context.palette.brand,
                    ),
                  ),
                ),
              );
            }

            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(PostgramSpacing.space8),
                  child: Text(
                    'Error loading scheduled posts',
                    style: PostgramTypography.bodyStyle(
                      context,
                      color: context.palette.textMuted,
                    ),
                  ),
                ),
              );
            }

            final posts = snapshot.data ?? [];

            if (posts.isEmpty) {
              return _buildEmptyState(context);
            }

            return Column(
              children: posts
                  .map((post) => _buildPostCard(context, post))
                  .toList(),
            );
          },
        );
      },
    );
  }

  Widget _buildPostCard(BuildContext context, PostModel post) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Extract emojis from content (simple extraction of unicode emojis)
    final emojis = _extractEmojis(post.content);

    return Container(
      margin: const EdgeInsets.only(bottom: PostgramSpacing.space3),
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: isDark ? context.palette.surface : context.palette.card,
        borderRadius: BorderRadius.circular(PostgramSpacing.space4),
        border: Border.all(color: context.palette.border, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Post image
          if (post.mediaUrls.isNotEmpty)
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(PostgramSpacing.space2),
                image: DecorationImage(
                  image: NetworkImage(post.mediaUrls.first),
                  fit: BoxFit.cover,
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    bottom: PostgramSpacing.space1,
                    right: PostgramSpacing.space1,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '${1}/${post.mediaUrls.length}',
                        style: PostgramTypography.captionSmallStyle(
                          context,
                          color: context.palette.card,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (post.videoUrl != null)
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(PostgramSpacing.space2),
                image: DecorationImage(
                  image: NetworkImage(post.videoUrl!),
                  fit: BoxFit.cover,
                ),
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: 24,
              ),
            )
          else
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: isDark
                    ? context.palette.elevated
                    : context.palette.surface,
                borderRadius: BorderRadius.circular(PostgramSpacing.space2),
              ),
            ),

          const SizedBox(width: PostgramSpacing.space3),

          // Post content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Author info
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        post.displayNameOrUsername,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PostgramTypography.heading4Style(
                          context,
                          color: isDark
                              ? context.palette.card
                              : context.palette.textPrimary,
                        ),
                      ),
                    ),
                    if (post.authorIsVerified)
                      Padding(
                        padding: EdgeInsets.only(left: PostgramSpacing.space1),
                        child: Icon(
                          Icons.verified_rounded,
                          size: 14,
                          color: context.palette.brand,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: PostgramSpacing.space1),

                // Post text
                Text(
                  post.content,
                  style: PostgramTypography.bodyStyle(
                    context,
                    color: context.palette.textSecondary,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),

                // Emojis
                if (emojis.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: PostgramSpacing.space1),
                    child: Wrap(
                      spacing: PostgramSpacing.space1,
                      children: emojis.map((emoji) => Text(emoji)).toList(),
                    ),
                  ),

                const SizedBox(height: PostgramSpacing.space2),

                // Scheduled date and audience
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_rounded,
                      size: 14,
                      color: context.palette.textMuted,
                    ),
                    const SizedBox(width: PostgramSpacing.space1),
                    if (post.scheduledFor != null)
                      Flexible(
                        child: Text(
                          _formatScheduledDate(post.scheduledFor!),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PostgramTypography.captionStyle(
                            context,
                            color: context.palette.textMuted,
                          ),
                        ),
                      ),
                    const SizedBox(width: PostgramSpacing.space2),
                    _buildAudienceBadge(context, post.audience),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(width: PostgramSpacing.space2),

          // More options menu
          IconButton(
            icon: const Icon(Icons.more_vert_rounded, size: 20),
            onPressed: () {
              _showPostOptions(context, post);
            },
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),

          const SizedBox(width: PostgramSpacing.space2),

          // Edit button
          _buildEditButton(context, post),
        ],
      ),
    );
  }

  List<String> _extractEmojis(String text) {
    // Simple emoji extraction - looks for common emoji patterns
    // Returns first 3 emoji-like characters (4-byte UTF-8 sequences)
    final emojis = <String>[];
    for (int i = 0; i < text.length && emojis.length < 3; i++) {
      final char = text[i];
      // Check if character is likely an emoji (4-byte UTF-8)
      if (char.codeUnitAt(0) > 0xFFFF) {
        emojis.add(char);
      }
    }
    return emojis;
  }

  Widget _buildAudienceBadge(BuildContext context, String? audience) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final displayAudience = audience ?? 'Public';

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.space2,
        vertical: PostgramSpacing.space1,
      ),
      decoration: BoxDecoration(
        color: isDark ? context.palette.elevated : context.palette.surface,
        borderRadius: BorderRadius.circular(PostgramSpacing.space2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            displayAudience == 'Public'
                ? Icons.public_rounded
                : Icons.group_rounded,
            size: 12,
            color: context.palette.textMuted,
          ),
          const SizedBox(width: PostgramSpacing.space1),
          Text(
            displayAudience,
            style: PostgramTypography.captionSmallStyle(
              context,
              color: context.palette.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditButton(BuildContext context, PostModel post) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: () => _showEditScheduledDialog(context, post),
      child: Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.space3,
        vertical: PostgramSpacing.space2,
      ),
      decoration: BoxDecoration(
        color: isDark
            ? const Color.fromRGBO(99, 37, 237, 0.2)
            : context.palette.brandSoft,
        borderRadius: BorderRadius.circular(PostgramSpacing.space2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.edit_outlined, size: 16, color: context.palette.brand),
          const SizedBox(width: PostgramSpacing.space1),
          Text(
            'Edit',
            style: PostgramTypography.labelSmallStyle(
              context,
              color: context.palette.brand,
            ),
          ),
        ],
      ),
      ),
    );
  }

  void _showPostOptions(BuildContext context, PostModel post) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? context.palette.surface : context.palette.card,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(PostgramSpacing.space4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Reschedule option
                ListTile(
                  leading: Icon(
                    Icons.calendar_today_rounded,
                    color: context.palette.brand,
                  ),
                  title: Text(
                    'Reschedule',
                    style: PostgramTypography.bodyStyle(
                      sheetContext,
                      color: isDark
                          ? context.palette.card
                          : context.palette.textPrimary,
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    final updated = await this.context.push<PostModel>(
                      '/schedule-post',
                      extra: {'post': post},
                    );
                    if (updated?.scheduledFor != null) {
                      try {
                        await ref
                            .read(scheduledPostsRepositoryProvider)
                            .reschedulePost(post.id, updated!.scheduledFor!);
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            SnackBar(
                              content: Text('Failed to reschedule post: $e'),
                              backgroundColor: this.context.palette.negative,
                            ),
                          );
                        }
                      }
                    }
                  },
                ),
                // Edit option
                ListTile(
                  leading: Icon(
                    Icons.edit_outlined,
                    color: context.palette.brand,
                  ),
                  title: Text(
                    'Edit',
                    style: PostgramTypography.bodyStyle(
                      context,
                      color: isDark
                          ? context.palette.card
                          : context.palette.textPrimary,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    // Edit the scheduled post (caption + time) against the
                    // real backend instead of opening a blank composer.
                    _showEditScheduledDialog(context, post);
                  },
                ),
                // Delete option
                ListTile(
                  leading: Icon(
                    Icons.delete_outlined,
                    color: context.palette.negative,
                  ),
                  title: Text(
                    'Delete',
                    style: PostgramTypography.bodyStyle(
                      context,
                      color: context.palette.negative,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    // Show confirmation dialog
                    _showDeleteConfirmation(context, post);
                  },
                ),
                // Cancel
                ListTile(
                  leading: Icon(
                    Icons.close_rounded,
                    color: context.palette.textMuted,
                  ),
                  title: Text(
                    'Cancel',
                    style: PostgramTypography.bodyStyle(
                      context,
                      color: context.palette.textMuted,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showEditScheduledDialog(BuildContext context, PostModel post) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final controller = TextEditingController(text: post.content);
    var scheduledFor =
        post.scheduledFor ?? post.createdAt.add(const Duration(days: 1));
    var saving = false;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> pickDate() async {
              final date = await showDatePicker(
                context: context,
                initialDate: scheduledFor.isAfter(DateTime.now())
                    ? scheduledFor
                    : DateTime.now().add(const Duration(days: 1)),
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
              );
              if (date == null) return;
              if (!dialogContext.mounted) return;
              final time = await showTimePicker(
                context: dialogContext,
                initialTime: TimeOfDay.fromDateTime(scheduledFor),
              );
              if (time == null) return;
              setSheetState(() {
                scheduledFor = DateTime(
                  date.year,
                  date.month,
                  date.day,
                  time.hour,
                  time.minute,
                );
              });
            }

            Future<void> save() async {
              if (saving) return;
              setSheetState(() => saving = true);
              try {
                await ref
                    .read(scheduledPostsRepositoryProvider)
                    .editScheduledPost(
                      postId: post.id,
                      content: controller.text.trim(),
                      scheduledFor: scheduledFor,
                    );
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Scheduled post updated'),
                      backgroundColor: Color(0xFF16A34A),
                    ),
                  );
                  Navigator.pop(dialogContext);
                }
              } catch (e) {
                setSheetState(() => saving = false);
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(
                      content: Text('Failed to update: $e'),
                      backgroundColor: context.palette.negative,
                    ),
                  );
                }
              }
            }

            return AlertDialog(
              backgroundColor: isDark
                  ? context.palette.surface
                  : context.palette.card,
              title: Text(
                'Edit Scheduled Post',
                style: PostgramTypography.heading3Style(
                  context,
                  color: context.palette.textPrimary,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: controller,
                    maxLines: 4,
                    style: TextStyle(color: context.palette.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Caption',
                      border: OutlineInputBorder(),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: PostgramSpacing.space3),
                  InkWell(
                    onTap: pickDate,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Scheduled for',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.schedule),
                      ),
                      child: Text(
                        _formatScheduledDate(scheduledFor),
                        style: TextStyle(
                          color: context.palette.textPrimary,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(
                    'Cancel',
                    style: TextStyle(color: context.palette.textMuted),
                  ),
                ),
                TextButton(
                  onPressed: saving ? null : save,
                  child: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          'Save',
                          style: TextStyle(
                            color: context.palette.brand,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ],
            );
          },
        );
      },
    ).then((_) => controller.dispose());
  }

  void _showDeleteConfirmation(BuildContext context, PostModel post) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: isDark
              ? context.palette.surface
              : context.palette.card,
          title: Text(
            'Delete Scheduled Post',
            style: PostgramTypography.heading3Style(
              context,
              color: isDark
                  ? context.palette.card
                  : context.palette.textPrimary,
            ),
          ),
          content: Text(
            'Are you sure you want to delete this scheduled post? This action cannot be undone.',
            style: PostgramTypography.bodyStyle(
              context,
              color: context.palette.textMuted,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: PostgramTypography.labelStyle(
                  context,
                  color: context.palette.textMuted,
                ),
              ),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                try {
                  await ref
                      .read(scheduledPostsRepositoryProvider)
                      .deleteScheduledPost(post.id);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Post deleted successfully'),
                        backgroundColor: context.palette.positive,
                      ),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Failed to delete post: $e'),
                        backgroundColor: context.palette.negative,
                      ),
                    );
                  }
                }
              },
              child: Text(
                'Delete',
                style: PostgramTypography.labelStyle(
                  context,
                  color: context.palette.negative,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCreateButton(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 48,
      decoration: BoxDecoration(
        color: context.palette.brand,
        borderRadius: BorderRadius.circular(PostgramSpacing.space3),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(99, 37, 237, 0.3),
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton.icon(
        icon: const Icon(
          Icons.calendar_month_rounded,
          color: Colors.white,
          size: 20,
        ),
        label: Text(
          'Create Scheduled Post',
          style: PostgramTypography.labelStyle(
            context,
            color: context.palette.card,
          ),
        ),
        onPressed: () {
          context.push('/create-post');
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: context.palette.card,
          elevation: 0,
          padding: const EdgeInsets.symmetric(
            horizontal: PostgramSpacing.space4,
            vertical: PostgramSpacing.space3,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PostgramSpacing.space3),
          ),
        ),
      ),
    );
  }

  Widget _buildTipSection(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: isDark ? context.palette.surface : context.palette.card,
        borderRadius: BorderRadius.circular(PostgramSpacing.space3),
        border: Border.all(color: context.palette.border, width: 1),
      ),
      child: Row(
        children: [
          Icon(
            Icons.lightbulb_outlined,
            size: 20,
            color: context.palette.brand,
          ),
          const SizedBox(width: PostgramSpacing.space2),
          Expanded(
            child: Text.rich(
              TextSpan(
                text: 'Tip: You can reschedule or delete posts from the ',
                children: [
                  TextSpan(
                    text: '•••',
                    style: TextStyle(
                      color: context.palette.brand,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  TextSpan(text: ' more options menu'),
                ],
                style: PostgramTypography.bodySmallStyle(
                  context,
                  color: context.palette.textMuted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(PostgramSpacing.space8),
      decoration: BoxDecoration(
        color: isDark ? context.palette.elevated : context.palette.surface,
        borderRadius: BorderRadius.circular(PostgramSpacing.space4),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.calendar_month_outlined,
            size: 48,
            color: context.palette.textMuted,
          ),
          const SizedBox(height: PostgramSpacing.space4),
          Text(
            'No scheduled posts yet?',
            style: PostgramTypography.heading3Style(
              context,
              color: isDark
                  ? context.palette.card
                  : context.palette.textPrimary,
            ),
          ),
          const SizedBox(height: PostgramSpacing.space1),
          Text(
            'Plan your first post and keep your momentum going.',
            style: PostgramTypography.bodyStyle(
              context,
              color: context.palette.textMuted,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
