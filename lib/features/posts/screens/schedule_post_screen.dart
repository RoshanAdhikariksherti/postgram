import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/shared/utils/share_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';



import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/core/widgets/custom_button.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/core/design_system/postgram_typography.dart';

/// Screen for scheduling a post with date, time, timezone, and audience settings
class SchedulePostScreen extends ConsumerStatefulWidget {
  final PostModel? post;
  final String? imageUrl;
  final List<String>? mediaUrls;

  // No fake preview post — use the real post passed via constructor.
  // If no post is passed, effectivePost returns a minimal draft based on current user.
  static PostModel buildDraftFromUser(String uid, String username, String displayName,
      {String? photoUrl}) =>
      PostModel(
        id: 'draft_schedule_${DateTime.now().millisecondsSinceEpoch}',
        authorUid: uid,
        authorUsername: username,
        authorDisplayName: displayName,
        authorPhotoUrl: photoUrl ?? '',
        content: '',
        mediaUrls: const [],
        createdAt: DateTime.now(),
      );

  const SchedulePostScreen({
    super.key,
    this.post,
    this.imageUrl,
    this.mediaUrls,
  });

  @override
  ConsumerState<SchedulePostScreen> createState() => _SchedulePostScreenState();
}

class _SchedulePostScreenState extends ConsumerState<SchedulePostScreen> {
  PostModel get effectivePost => widget.post ??
      SchedulePostScreen.buildDraftFromUser('', '', '');

  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  String _selectedTimeZone = 'Eastern Time (ET)';
  String _selectedAudience = 'Public';
  bool _reminderEnabled = true;
  bool _isLoading = false;

  final List<Map<String, dynamic>> _timeZones = [
    {'name': 'Eastern Time (ET)', 'offset': 'GMT-5:00'},
    {'name': 'Central Time (CT)', 'offset': 'GMT-6:00'},
    {'name': 'Mountain Time (MT)', 'offset': 'GMT-7:00'},
    {'name': 'Pacific Time (PT)', 'offset': 'GMT-8:00'},
    {'name': 'UTC', 'offset': 'GMT+0:00'},
    {'name': 'London (GMT)', 'offset': 'GMT+0:00'},
    {'name': 'Tokyo (JST)', 'offset': 'GMT+9:00'},
    {'name': 'Sydney (AEST)', 'offset': 'GMT+10:00'},
  ];

  final List<Map<String, dynamic>> _audiences = [
    {
      'name': 'Public',
      'icon': Icons.public_rounded,
      'desc': 'Anyone can search for and view this post'
    },
    {
      'name': 'Followers',
      'icon': Icons.group_rounded,
      'desc': 'Only your followers can view this post'
    },
    {
      'name': 'Friends',
      'icon': Icons.people_alt_rounded,
      'desc': 'Only friends can view this post'
    },
    {
      'name': 'Private',
      'icon': Icons.lock_rounded,
      'desc': 'Only you can view this post'
    },
  ];

  @override
  void initState() {
    super.initState();
    final scheduled = widget.post?.scheduledFor;
    if (scheduled != null) {
      _selectedDate = DateTime(scheduled.year, scheduled.month, scheduled.day);
      _selectedTime = TimeOfDay(hour: scheduled.hour, minute: scheduled.minute);
    } else {
      final defaultTime = DateTime.now().add(const Duration(hours: 1));
      _selectedDate = DateTime(defaultTime.year, defaultTime.month, defaultTime.day);
      _selectedTime = TimeOfDay(hour: defaultTime.hour, minute: defaultTime.minute);
    }
    final postAudience = widget.post?.audience?.toLowerCase();
    if (postAudience != null) {
      for (final a in _audiences) {
        if ((a['name'] as String).toLowerCase() == postAudience) {
          _selectedAudience = a['name'] as String;
          break;
        }
      }
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initial = (_selectedDate != null && !_selectedDate!.isBefore(today))
        ? _selectedDate!
        : today;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.light(
            primary: context.palette.brand,
            onPrimary: Colors.white,
            surface: Colors.white,
            onSurface: Colors.black,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _selectTime(BuildContext context) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime ?? TimeOfDay.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.light(
            primary: context.palette.brand,
            onPrimary: Colors.white,
            surface: Colors.white,
            onSurface: Colors.black,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && picked != _selectedTime) {
      setState(() {
        _selectedTime = picked;
      });
    }
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hourOfPeriod == 12 ? 12 : time.hourOfPeriod % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  DateTime? _getScheduledDateTime() {
    if (_selectedDate == null || _selectedTime == null) return null;

    return DateTime(
      _selectedDate!.year,
      _selectedDate!.month,
      _selectedDate!.day,
      _selectedTime!.hour,
      _selectedTime!.minute,
    );
  }

  String _getTimeZoneOffset() {
    for (var tz in _timeZones) {
      if (tz['name'] == _selectedTimeZone) {
        return tz['offset'] as String;
      }
    }
    return 'GMT-5:00';
  }

  Future<void> _confirmSchedule() async {
    if (_selectedDate == null || _selectedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select date and time')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final scheduledDateTime = _getScheduledDateTime();
      if (scheduledDateTime == null) {
        throw Exception('Invalid date/time selection');
      }

      // Create a new post with scheduled time
      final post = effectivePost;
      final scheduledPost = PostModel(
        id: post.id,
        authorUid: post.authorUid,
        authorUsername: post.authorUsername,
        authorDisplayName: post.authorDisplayName,
        authorPhotoUrl: post.authorPhotoUrl,
        authorIsVerified: post.authorIsVerified,
        content: post.content,
        spoilerText: post.spoilerText,
        isSensitive: post.isSensitive,
        mediaUrls: post.mediaUrls,
        videoUrl: post.videoUrl,
        pollOptions: post.pollOptions,
        hashtags: post.hashtags,
        mentions: post.mentions,
        location: post.location,
        isDraft: post.isDraft,
        scheduledFor: scheduledDateTime,
        audience: _selectedAudience.toLowerCase(),
        originalPostId: post.originalPostId,
        originalPost: post.originalPost,
        likesCount: post.likesCount,
        commentsCount: post.commentsCount,
        repostsCount: post.repostsCount,
        viewsCount: post.viewsCount,
        isPinned: post.isPinned,
        likedByUids: post.likedByUids,
        repostedByUids: post.repostedByUids,
        createdAt: post.createdAt,
      );

      // Here you would call your repository to save the scheduled post
      // For now, we'll just show a success message and navigate back

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Post scheduled for ${_selectedDate!.toString().split(' ')[0]} at ${_formatTime(_selectedTime!)} ($_selectedTimeZone)',
            ),
            backgroundColor: context.palette.positive,
          ),
        );

        // Navigate back with the scheduled post data
        context.pop(scheduledPost);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to schedule post: $e'),
            backgroundColor: context.palette.negative,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentUser = ref.watch(authRepositoryProvider).currentUser;
    final isDarkMode = theme.brightness == Brightness.dark;

    // Calculate the scheduled date/time for preview
    final scheduledDateTime = _getScheduledDateTime();
    final formattedDate = scheduledDateTime != null
        ? scheduledDateTime.toString().split(' ')[0]
        : '--';
    final formattedTime =
        _selectedTime != null ? _formatTime(_selectedTime!) : '--:-- --';

    return Scaffold(
      backgroundColor:
          isDarkMode ? context.palette.background : context.palette.background,
      appBar: AppBar(
        backgroundColor: isDarkMode
            ? context.palette.background
            : context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: isDarkMode
                ? context.palette.textPrimary
                : context.palette.textPrimary,
          ),
          onPressed: () => context.pop(),
        ),
        title: AppBarTitleWithLogo(child: Text(
          'Schedule Post',
          style: PostgramTypography.heading3Style(
            context,
            color: isDarkMode
                ? context.palette.textPrimary
                : context.palette.textPrimary,
          ),
        )),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(PostgramSpacing.space4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Post Preview Card
            _buildPostPreview(context, currentUser),
            const SizedBox(height: PostgramSpacing.space6),

            // Date Section
            _buildDateSection(context),
            const SizedBox(height: PostgramSpacing.space4),

            // Time Section
            _buildTimeSection(context),
            const SizedBox(height: PostgramSpacing.space4),

            // Time Zone Section
            _buildTimeZoneSection(context),
            const SizedBox(height: PostgramSpacing.space4),

            // Audience Section
            _buildAudienceSection(context),
            const SizedBox(height: PostgramSpacing.space4),

            // Reminder Section
            _buildReminderSection(context),
            const SizedBox(height: PostgramSpacing.space4),

            // Preview Section
            _buildPreviewSection(context, formattedDate, formattedTime),
            const SizedBox(height: PostgramSpacing.space8),

            // Confirm Button
            _buildConfirmButton(context, formattedDate, formattedTime),
            const SizedBox(height: PostgramSpacing.space4),
          ],
        ),
      ),
    );
  }

  Widget _buildPostPreview(BuildContext context, User? currentUser) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDarkMode
        ? context.palette.textPrimary
        : context.palette.textPrimary;
    final subtitleColor = isDarkMode
        ? context.palette.textSecondary
        : context.palette.textSecondary;

    return Container(
      decoration: BoxDecoration(
        color: isDarkMode
            ? context.palette.surface
            : context.palette.card,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        border: Border.all(
          color: isDarkMode
              ? context.palette.border
              : context.palette.border,
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Author Header
          Padding(
            padding: const EdgeInsets.all(PostgramSpacing.space3),
            child: Row(
              children: [
                AvatarWidget(
                  photoUrl:
                      currentUser?.photoURL ?? effectivePost.authorPhotoUrl,
                  name: currentUser?.displayName ??
                      effectivePost.authorDisplayName,
                  radius: 18,
                ),
                const SizedBox(width: PostgramSpacing.space2),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      currentUser?.displayName ??
                          effectivePost.authorDisplayName,
                      style: TextStyle(
                        fontFamily: PostgramTypography.fontFamily,
                        fontSize: PostgramTypography.body,
                        fontWeight: PostgramTypography.weightSemiBold,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '2h ago',
                      style: TextStyle(
                        fontFamily: PostgramTypography.fontFamily,
                        fontSize: PostgramTypography.captionSmall,
                        color: subtitleColor,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                IconButton(
                  icon: Icon(
                    Icons.more_horiz_rounded,
                    color: subtitleColor,
                    size: 20,
                  ),
                  onPressed: () =>
                      copyShareLink(context, '/post/${effectivePost.id}'),
                ),
              ],
            ),
          ),

          // Post Content
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: PostgramSpacing.space3),
            child: Text(
              effectivePost.content,
              style: TextStyle(
                fontFamily: PostgramTypography.fontFamily,
                fontSize: PostgramTypography.body,
                color: textColor,
              ),
            ),
          ),
          const SizedBox(height: PostgramSpacing.space2),

          // Post Image
          if (widget.imageUrl != null ||
              (widget.mediaUrls?.isNotEmpty ?? false)) ...[
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: PostgramSpacing.space3),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                child: Image.network(
                  widget.imageUrl ?? widget.mediaUrls!.first,
                  fit: BoxFit.cover,
                  height: 200,
                  width: double.infinity,
                  errorBuilder: (context, error, stackTrace) => Container(
                    height: 200,
                    width: double.infinity,
                    color: context.palette.surface,
                    child: Center(
                      child: Icon(
                        Icons.image_not_supported_outlined,
                        size: 48,
                        color: context.palette.textMuted,
                      ),
                    ),
                  ),
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Container(
                      height: 200,
                      width: double.infinity,
                      color: context.palette.surface,
                      child: Center(
                        child: CircularProgressIndicator(
                          value: loadingProgress.expectedTotalBytes != null
                              ? loadingProgress.cumulativeBytesLoaded /
                                  loadingProgress.expectedTotalBytes!
                              : null,
                          color: context.palette.brand,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: PostgramSpacing.space3),
          ],

          // Engagement Stats
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: PostgramSpacing.space3),
            child: Row(
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.favorite_rounded,
                      color: context.palette.negative,
                      size: 16,
                    ),
                    const SizedBox(width: PostgramSpacing.space1),
                    Text(
                      '1.2K',
                      style: TextStyle(
                        fontFamily: PostgramTypography.fontFamily,
                        fontSize: PostgramTypography.caption,
                        color: subtitleColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: PostgramSpacing.space3),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.chat_bubble_rounded,
                      color: context.palette.info,
                      size: 16,
                    ),
                    const SizedBox(width: PostgramSpacing.space1),
                    Text(
                      '148',
                      style: TextStyle(
                        fontFamily: PostgramTypography.fontFamily,
                        fontSize: PostgramTypography.caption,
                        color: subtitleColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: PostgramSpacing.space3),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.arrow_upward_rounded,
                      color: context.palette.positive,
                      size: 16,
                    ),
                    const SizedBox(width: PostgramSpacing.space1),
                    Text(
                      '32',
                      style: TextStyle(
                        fontFamily: PostgramTypography.fontFamily,
                        fontSize: PostgramTypography.caption,
                        color: subtitleColor,
                      ),
                    ),
                  ],
                ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  constraints:
                      const BoxConstraints(minWidth: 32, minHeight: 32),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.bookmark_border_rounded,
                    color: subtitleColor,
                    size: 18,
                  ),
                  onPressed: () =>
                      copyShareLink(context, '/post/${effectivePost.id}'),
                ),
              ],
            ),
          ),
          const SizedBox(height: PostgramSpacing.space2),
        ],
      ),
    );
  }

  Widget _buildDateSection(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDarkMode
        ? context.palette.textPrimary
        : context.palette.textPrimary;
    final subtitleColor = isDarkMode
        ? context.palette.textSecondary
        : context.palette.textSecondary;

    final dateText = _selectedDate != null
        ? _selectedDate!.toString().split(' ')[0]
        : 'Select Date';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'DATE',
          style: TextStyle(
            fontFamily: PostgramTypography.fontFamily,
            fontSize: PostgramTypography.captionSmall,
            fontWeight: PostgramTypography.weightSemiBold,
            color: subtitleColor,
            letterSpacing: PostgramTypography.letterSpacingWider,
          ),
        ),
        const SizedBox(height: PostgramSpacing.space2),
        GestureDetector(
          onTap: () => _selectDate(context),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: PostgramSpacing.space4,
              vertical: PostgramSpacing.space3,
            ),
            decoration: BoxDecoration(
              color: isDarkMode
                  ? context.palette.surface
                  : context.palette.card,
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              border: Border.all(
                color: isDarkMode
                    ? context.palette.border
                    : context.palette.border,
                width: 1.0,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_month_rounded,
                  color: context.palette.brand,
                  size: 20,
                ),
                const SizedBox(width: PostgramSpacing.space2),
                Expanded(
                  child: Text(
                    dateText,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: PostgramTypography.fontFamily,
                      fontSize: PostgramTypography.body,
                      color: textColor,
                    ),
                  ),
                ),
                const Spacer(),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: subtitleColor,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: PostgramSpacing.space1),
        Text(
          'Selected publishing time: $dateText at ${_selectedTime != null ? _formatTime(_selectedTime!) : '--:-- --'}',
          style: TextStyle(
            fontFamily: PostgramTypography.fontFamily,
            fontSize: PostgramTypography.caption,
            color: subtitleColor,
          ),
        ),
      ],
    );
  }

  Widget _buildTimeSection(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final subtitleColor = isDarkMode
        ? context.palette.textSecondary
        : context.palette.textSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'TIME',
          style: TextStyle(
            fontFamily: PostgramTypography.fontFamily,
            fontSize: PostgramTypography.captionSmall,
            fontWeight: PostgramTypography.weightSemiBold,
            color: subtitleColor,
            letterSpacing: PostgramTypography.letterSpacingWider,
          ),
        ),
        const SizedBox(height: PostgramSpacing.space2),
        GestureDetector(
          onTap: () => _selectTime(context),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: PostgramSpacing.space4,
              vertical: PostgramSpacing.space3,
            ),
            decoration: BoxDecoration(
              color: isDarkMode
                  ? context.palette.surface
                  : context.palette.card,
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              border: Border.all(
                color: isDarkMode
                    ? context.palette.border
                    : context.palette.border,
                width: 1.0,
              ),
            ),
            child: Row(
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                // Hour selector
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: PostgramSpacing.space4,
                    vertical: PostgramSpacing.space3,
                  ),
                  decoration: BoxDecoration(
                    color: context.palette.brand,
                    borderRadius:
                        BorderRadius.circular(DesignTokens.radiusFull),
                  ),
                  child: Text(
                    _selectedTime != null
                        ? '${_selectedTime!.hourOfPeriod == 12 ? 12 : _selectedTime!.hourOfPeriod % 12}'
                        : '06',
                    style: const TextStyle(
                      fontFamily: PostgramTypography.fontFamily,
                      fontSize: PostgramTypography.heading2,
                      fontWeight: PostgramTypography.weightBold,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: PostgramSpacing.space1),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: PostgramSpacing.space2,
                    vertical: PostgramSpacing.space1,
                  ),
                  decoration: BoxDecoration(
                    color: context.palette.brand,
                    borderRadius:
                        BorderRadius.circular(DesignTokens.radiusFull),
                  ),
                  child: Text(
                    _selectedTime != null
                        ? (_selectedTime!.period == DayPeriod.am ? 'AM' : 'PM')
                        : 'AM',
                    style: const TextStyle(
                      fontFamily: PostgramTypography.fontFamily,
                      fontSize: PostgramTypography.captionSmall,
                      fontWeight: PostgramTypography.weightSemiBold,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: PostgramSpacing.space2),
                Text(
                  ':',
                  style: TextStyle(
                    fontFamily: PostgramTypography.fontFamily,
                    fontSize: PostgramTypography.heading2,
                    fontWeight: PostgramTypography.weightBold,
                    color: context.palette.brand,
                  ),
                ),
                const SizedBox(width: PostgramSpacing.space2),
                // Minute selector
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: PostgramSpacing.space4,
                    vertical: PostgramSpacing.space3,
                  ),
                  decoration: BoxDecoration(
                    color: context.palette.brand,
                    borderRadius:
                        BorderRadius.circular(DesignTokens.radiusFull),
                  ),
                  child: Text(
                    _selectedTime != null
                        ? _selectedTime!.minute.toString().padLeft(2, '0')
                        : '30',
                    style: const TextStyle(
                      fontFamily: PostgramTypography.fontFamily,
                      fontSize: PostgramTypography.heading2,
                      fontWeight: PostgramTypography.weightBold,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: PostgramSpacing.space1),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: PostgramSpacing.space2,
                    vertical: PostgramSpacing.space1,
                  ),
                  decoration: BoxDecoration(
                    color: context.palette.brand,
                    borderRadius:
                        BorderRadius.circular(DesignTokens.radiusFull),
                  ),
                  child: Text(
                    _selectedTime != null
                        ? (_selectedTime!.period == DayPeriod.am ? 'AM' : 'PM')
                        : 'AM',
                    style: const TextStyle(
                      fontFamily: PostgramTypography.fontFamily,
                      fontSize: PostgramTypography.captionSmall,
                      fontWeight: PostgramTypography.weightSemiBold,
                      color: Colors.white,
                    ),
                  ),
                ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: subtitleColor,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTimeZoneSection(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDarkMode
        ? context.palette.textPrimary
        : context.palette.textPrimary;
    final subtitleColor = isDarkMode
        ? context.palette.textSecondary
        : context.palette.textSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'TIME ZONE',
          style: TextStyle(
            fontFamily: PostgramTypography.fontFamily,
            fontSize: PostgramTypography.captionSmall,
            fontWeight: PostgramTypography.weightSemiBold,
            color: subtitleColor,
            letterSpacing: PostgramTypography.letterSpacingWider,
          ),
        ),
        const SizedBox(height: PostgramSpacing.space2),
        GestureDetector(
          onTap: () => _showTimeZonePicker(context),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: PostgramSpacing.space4,
              vertical: PostgramSpacing.space3,
            ),
            decoration: BoxDecoration(
              color: isDarkMode
                  ? context.palette.surface
                  : context.palette.card,
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              border: Border.all(
                color: isDarkMode
                    ? context.palette.border
                    : context.palette.border,
                width: 1.0,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.language_rounded,
                  color: context.palette.brand,
                  size: 20,
                ),
                const SizedBox(width: PostgramSpacing.space2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _selectedTimeZone,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: PostgramTypography.fontFamily,
                          fontSize: PostgramTypography.body,
                          color: textColor,
                        ),
                      ),
                      Text(
                        _getTimeZoneOffset(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: PostgramTypography.fontFamily,
                          fontSize: PostgramTypography.caption,
                          color: subtitleColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: subtitleColor,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showTimeZonePicker(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor:
          isDarkMode ? context.palette.surface : context.palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(DesignTokens.radiusXl),
        ),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(PostgramSpacing.space4),
                child: Text(
                  'Select Time Zone',
                  style: PostgramTypography.heading3Style(
                    context,
                    color: isDarkMode
                        ? context.palette.textPrimary
                        : context.palette.textPrimary,
                  ),
                ),
              ),
              ..._timeZones
                  .map((timeZone) => ListTile(
                        leading: Icon(
                          Icons.language_rounded,
                          color: context.palette.brand,
                          size: 20,
                        ),
                        title: Text(
                          timeZone['name'] as String,
                          style: PostgramTypography.bodyStyle(context),
                        ),
                        subtitle: Text(
                          timeZone['offset'] as String,
                          style: PostgramTypography.captionStyle(context),
                        ),
                        trailing: _selectedTimeZone == timeZone['name']
                            ? Icon(
                                Icons.check_circle_rounded,
                                color: context.palette.brand,
                              )
                            : null,
                        onTap: () {
                          setState(() =>
                              _selectedTimeZone = timeZone['name'] as String);
                          context.pop();
                        },
                      ))
                  .toList(),
              const SizedBox(height: PostgramSpacing.space4),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAudienceSection(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDarkMode
        ? context.palette.textPrimary
        : context.palette.textPrimary;
    final subtitleColor = isDarkMode
        ? context.palette.textSecondary
        : context.palette.textSecondary;

    final audience = _audiences.firstWhere(
      (a) => a['name'] == _selectedAudience,
      orElse: () => _audiences.first,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'AUDIENCE',
          style: TextStyle(
            fontFamily: PostgramTypography.fontFamily,
            fontSize: PostgramTypography.captionSmall,
            fontWeight: PostgramTypography.weightSemiBold,
            color: subtitleColor,
            letterSpacing: PostgramTypography.letterSpacingWider,
          ),
        ),
        const SizedBox(height: PostgramSpacing.space2),
        GestureDetector(
          onTap: () => _showAudiencePicker(context),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: PostgramSpacing.space4,
              vertical: PostgramSpacing.space3,
            ),
            decoration: BoxDecoration(
              color: isDarkMode
                  ? context.palette.surface
                  : context.palette.card,
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              border: Border.all(
                color: isDarkMode
                    ? context.palette.border
                    : context.palette.border,
                width: 1.0,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  audience['icon'] as IconData,
                  color: context.palette.brand,
                  size: 20,
                ),
                const SizedBox(width: PostgramSpacing.space2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _selectedAudience,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: PostgramTypography.fontFamily,
                          fontSize: PostgramTypography.body,
                          color: textColor,
                        ),
                      ),
                      Text(
                        audience['desc'] as String,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: PostgramTypography.fontFamily,
                          fontSize: PostgramTypography.caption,
                          color: subtitleColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: subtitleColor,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showAudiencePicker(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor:
          isDarkMode ? context.palette.surface : context.palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(DesignTokens.radiusXl),
        ),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(PostgramSpacing.space4),
                child: Text(
                  'Select Audience',
                  style: PostgramTypography.heading3Style(
                    context,
                    color: isDarkMode
                        ? context.palette.textPrimary
                        : context.palette.textPrimary,
                  ),
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ..._audiences
                          .map((audience) => ListTile(
                                leading: Icon(
                                  audience['icon'] as IconData,
                                  color: context.palette.brand,
                                  size: 24,
                                ),
                                title: Text(
                                  audience['name'] as String,
                                  style: PostgramTypography.bodyStyle(context),
                                ),
                                subtitle: Text(
                                  audience['desc'] as String,
                                  style:
                                      PostgramTypography.captionStyle(context),
                                ),
                                trailing: _selectedAudience == audience['name']
                                    ? Icon(
                                        Icons.check_circle_rounded,
                                        color: context.palette.brand,
                                      )
                                    : null,
                                onTap: () {
                                  setState(() => _selectedAudience =
                                      audience['name'] as String);
                                  context.pop();
                                },
                              ))
                          .toList(),
                      const SizedBox(height: PostgramSpacing.space4),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReminderSection(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDarkMode
        ? context.palette.textPrimary
        : context.palette.textPrimary;
    final subtitleColor = isDarkMode
        ? context.palette.textSecondary
        : context.palette.textSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'REMINDER',
          style: TextStyle(
            fontFamily: PostgramTypography.fontFamily,
            fontSize: PostgramTypography.captionSmall,
            fontWeight: PostgramTypography.weightSemiBold,
            color: subtitleColor,
            letterSpacing: PostgramTypography.letterSpacingWider,
          ),
        ),
        const SizedBox(height: PostgramSpacing.space2),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: PostgramSpacing.space4,
            vertical: PostgramSpacing.space3,
          ),
          decoration: BoxDecoration(
            color: isDarkMode
                ? context.palette.surface
                : context.palette.card,
            borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
            border: Border.all(
              color: isDarkMode
                  ? context.palette.border
                  : context.palette.border,
              width: 1.0,
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.notifications_active_rounded,
                color: context.palette.brand,
                size: 20,
              ),
              const SizedBox(width: PostgramSpacing.space2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Send me a reminder 15 minutes before',
                      style: TextStyle(
                        fontFamily: PostgramTypography.fontFamily,
                        fontSize: PostgramTypography.body,
                        color: textColor,
                      ),
                    ),
                    Text(
                      "You'll get a push notification 15 minutes before your post goes live",
                      style: TextStyle(
                        fontFamily: PostgramTypography.fontFamily,
                        fontSize: PostgramTypography.caption,
                        color: subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _reminderEnabled,
                onChanged: (value) => setState(() => _reminderEnabled = value),
                activeThumbColor: context.palette.brand,
                inactiveThumbColor: isDarkMode
                    ? context.palette.textMuted
                    : context.palette.textMuted,
                inactiveTrackColor: isDarkMode
                    ? context.palette.border
                    : context.palette.border,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPreviewSection(BuildContext context, String date, String time) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDarkMode
        ? context.palette.textPrimary
        : context.palette.textPrimary;
    final subtitleColor = isDarkMode
        ? context.palette.textSecondary
        : context.palette.textSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'PREVIEW',
          style: TextStyle(
            fontFamily: PostgramTypography.fontFamily,
            fontSize: PostgramTypography.captionSmall,
            fontWeight: PostgramTypography.weightSemiBold,
            color: subtitleColor,
            letterSpacing: PostgramTypography.letterSpacingWider,
          ),
        ),
        const SizedBox(height: PostgramSpacing.space2),
        Container(
          padding: const EdgeInsets.all(PostgramSpacing.space3),
          decoration: BoxDecoration(
            color: isDarkMode
                ? context.palette.surface
                : context.palette.card,
            borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
            border: Border.all(
              color: isDarkMode
                  ? context.palette.border
                  : context.palette.border,
              width: 1.0,
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.schedule_rounded,
                color: context.palette.brand,
                size: 20,
              ),
              const SizedBox(width: PostgramSpacing.space2),
              Expanded(
                child: Text(
                  'Scheduled for • $time, $date ($_selectedTimeZone)',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: PostgramTypography.fontFamily,
                    fontSize: PostgramTypography.body,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildConfirmButton(BuildContext context, String date, String time) {
    return SizedBox(
      width: double.infinity,
      child: CustomButton(
        text: 'Confirm Schedule 📅',
        onPressed: _isLoading ? null : _confirmSchedule,
        isLoading: _isLoading,
        height: 56,
        icon: Icons.check_circle_rounded,
      ),
    );
  }
}
