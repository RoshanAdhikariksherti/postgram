import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';

import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/custom_button.dart';
import 'package:postgram/core/design_system/components/postgram_nav_bar.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/core/design_system/postgram_typography.dart';

/// Enum for story audience options
enum StoryAudience { everyone, followers, closeFriends, custom }

/// Screen for selecting story audience
/// Allows users to choose who can see their story
class StoryAudienceScreen extends ConsumerStatefulWidget {
  final StoryAudience? initialAudience;

  const StoryAudienceScreen({super.key, this.initialAudience});

  @override
  ConsumerState<StoryAudienceScreen> createState() =>
      _StoryAudienceScreenState();
}

class _StoryAudienceScreenState extends ConsumerState<StoryAudienceScreen> {
  StoryAudience _selectedAudience = StoryAudience.closeFriends;
  final Set<String> _selectedCustomUidSet = {};
  Future<List<Map<String, dynamic>>>? _followersFuture;

  @override
  void initState() {
    super.initState();
    if (widget.initialAudience != null) {
      _selectedAudience = widget.initialAudience!;
    }
    _loadSavedAudience();
  }

  bool _saving = false;

  Future<void> _loadSavedAudience() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    try {
      final profile = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();
      final value = profile.data()?['storyAudience']?.toString();
      final audience = StoryAudience.values
          .where((item) => item.name == value)
          .firstOrNull;
      final savedUids = List<String>.from(
        profile.data()?['storyAudienceUids'] ?? [],
      );
      if (mounted) {
        setState(() {
          if (widget.initialAudience == null && audience != null) {
            _selectedAudience = audience;
          }
          _selectedCustomUidSet
            ..clear()
            ..addAll(savedUids);
        });
      }
    } catch (_) {
      // Keep the safe default if the saved preference cannot be loaded.
    }
  }

  void _selectAudience(StoryAudience audience) {
    setState(() => _selectedAudience = audience);
    if (audience == StoryAudience.custom) _followersFuture ??= _loadFollowers();
  }

  Future<List<Map<String, dynamic>>> _loadFollowers() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return [];
    final followerDocs = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('followers')
        .limit(100)
        .get();
    final profiles = await Future.wait(
      followerDocs.docs.map(
        (follower) => FirebaseFirestore.instance
            .collection('users')
            .doc(follower.id)
            .get(),
      ),
    );
    return profiles
        .map(
          (profile) => <String, dynamic>{'uid': profile.id, ...?profile.data()},
        )
        .toList();
  }

  Future<void> _saveAudience() async {
    if (_saving) return;
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to save your story audience.')),
      );
      return;
    }
    if (_selectedAudience == StoryAudience.custom &&
        _selectedCustomUidSet.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Choose at least one follower for your custom audience.',
          ),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'storyAudience': _selectedAudience.name,
        'storyAudienceUids': _selectedAudience == StoryAudience.custom
            ? _selectedCustomUidSet.toList()
            : <String>[],
        'storyAudienceUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      ref.read(storyAudienceProvider.notifier).state = _selectedAudience;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save your story audience.')),
        );
      }
      return;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (mounted) context.pop<StoryAudience>(_selectedAudience);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final backgroundColor = isDarkMode
        ? context.palette.background
        : context.palette.card;
    final surfaceColor = isDarkMode
        ? context.palette.surface
        : context.palette.background;
    final textColor = isDarkMode
        ? context.palette.textPrimary
        : context.palette.textPrimary;
    final subtitleColor = isDarkMode
        ? context.palette.textSecondary
        : context.palette.textSecondary;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: backgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Story Audience',
            style: PostgramTypography.heading3Style(context, color: textColor),
          ),
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PostgramSpacing.space2,
              vertical: PostgramSpacing.space1,
            ),
            child: CustomButton(
              text: 'Done',
              height: 36,
              onPressed: _saveAudience,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Illustration
            _buildIllustration(context, isDarkMode),

            // Title and description
            _buildHeader(context, isDarkMode, textColor, subtitleColor),

            // Audience options
            _buildAudienceOptions(
              context,
              isDarkMode,
              surfaceColor,
              textColor,
              subtitleColor,
            ),

            if (_selectedAudience == StoryAudience.custom)
              _buildCustomAudiencePicker(
                surfaceColor,
                textColor,
                subtitleColor,
              ),

            // Info message
            _buildInfoMessage(context, isDarkMode, surfaceColor, subtitleColor),

            // Save button
            _buildSaveButton(context, isDarkMode, surfaceColor),
          ],
        ),
      ),
      bottomNavigationBar: const PostgramNavHost(activeIndex: 0),
    );
  }

  /// Builds the illustration at the top
  Widget _buildIllustration(BuildContext context, bool isDarkMode) {
    return Container(
      margin: const EdgeInsets.all(PostgramSpacing.space6),
      height: 160,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Background
          Positioned(
            left: 0,
            right: 0,
            top: 20,
            bottom: 20,
            child: Container(
              decoration: BoxDecoration(
                color: context.palette.brand.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
              ),
            ),
          ),

          // Left card
          Positioned(
            left: 20,
            top: 10,
            child: Container(
              width: 80,
              height: 120,
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Center(
                child: Icon(
                  Icons.lock_rounded,
                  color: context.palette.brand,
                  size: 32,
                ),
              ),
            ),
          ),

          // Right card
          Positioned(
            right: 20,
            bottom: 10,
            child: Container(
              width: 80,
              height: 120,
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.person_rounded,
                    color: context.palette.brand,
                    size: 24,
                  ),
                  const SizedBox(height: PostgramSpacing.space1),
                  Container(width: 30, height: 1, color: context.palette.brand),
                  const SizedBox(height: PostgramSpacing.space1),
                  Container(width: 20, height: 1, color: context.palette.brand),
                ],
              ),
            ),
          ),

          // Center checkmark
          Positioned(
            right: 60,
            bottom: 40,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: context.palette.brand,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the header with title and description
  Widget _buildHeader(
    BuildContext context,
    bool isDarkMode,
    Color textColor,
    Color subtitleColor,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: PostgramSpacing.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Choose who can see your story',
            style: PostgramTypography.heading2Style(context, color: textColor),
          ),
          const SizedBox(height: PostgramSpacing.space2),
          Text(
            'Your story will be visible to the audience you select here.',
            style: PostgramTypography.bodyStyle(context, color: subtitleColor),
            textAlign: TextAlign.start,
          ),
          const SizedBox(height: PostgramSpacing.space4),
        ],
      ),
    );
  }

  /// Builds the audience options list
  Widget _buildAudienceOptions(
    BuildContext context,
    bool isDarkMode,
    Color surfaceColor,
    Color textColor,
    Color subtitleColor,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: PostgramSpacing.space3),
      child: Column(
        children: [
          _buildAudienceOption(
            context: context,
            icon: Icons.public_rounded,
            title: 'Everyone',
            description: 'Anyone on Postgram can view your story.',
            value: StoryAudience.everyone,
            isSelected: _selectedAudience == StoryAudience.everyone,
            isDarkMode: isDarkMode,
            surfaceColor: surfaceColor,
            textColor: textColor,
            subtitleColor: subtitleColor,
          ),
          const SizedBox(height: PostgramSpacing.space2),
          _buildAudienceOption(
            context: context,
            icon: Icons.people_rounded,
            title: 'Followers',
            description: 'Only people who follow you can view it.',
            value: StoryAudience.followers,
            isSelected: _selectedAudience == StoryAudience.followers,
            isDarkMode: isDarkMode,
            surfaceColor: surfaceColor,
            textColor: textColor,
            subtitleColor: subtitleColor,
          ),
          const SizedBox(height: PostgramSpacing.space2),
          _buildAudienceOption(
            context: context,
            icon: Icons.star_rounded,
            title: 'Close Friends',
            description: 'Only your selected close friends can view it.',
            value: StoryAudience.closeFriends,
            isSelected: _selectedAudience == StoryAudience.closeFriends,
            isDarkMode: isDarkMode,
            surfaceColor: surfaceColor,
            textColor: textColor,
            subtitleColor: subtitleColor,
          ),
          if (_selectedAudience == StoryAudience.closeFriends)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => context.push('/close-friends'),
                icon: const Icon(Icons.group_outlined, size: 16),
                label: const Text('Edit close friends'),
                style: TextButton.styleFrom(
                  foregroundColor: context.palette.brand,
                ),
              ),
            ),
          const SizedBox(height: PostgramSpacing.space2),
          _buildAudienceOption(
            context: context,
            icon: Icons.group_add_rounded,
            title: 'Custom Audience',
            description: 'Choose specific people who can view your story.',
            value: StoryAudience.custom,
            isSelected: _selectedAudience == StoryAudience.custom,
            isDarkMode: isDarkMode,
            surfaceColor: surfaceColor,
            textColor: textColor,
            subtitleColor: subtitleColor,
          ),
        ],
      ),
    );
  }

  /// Builds a single audience option
  Widget _buildAudienceOption({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String description,
    required StoryAudience value,
    required bool isSelected,
    required bool isDarkMode,
    required Color surfaceColor,
    required Color textColor,
    required Color subtitleColor,
  }) {
    return GestureDetector(
      onTap: () => _selectAudience(value),
      child: Container(
        padding: const EdgeInsets.all(PostgramSpacing.space3),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
          border: Border.all(
            color: isSelected
                ? context.palette.brand
                : (isDarkMode
                      ? context.palette.border
                      : context.palette.border),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            // Icon
            Container(
              padding: const EdgeInsets.all(PostgramSpacing.space2),
              decoration: BoxDecoration(
                color: isSelected
                    ? context.palette.brand.withValues(alpha: 0.1)
                    : Colors.grey.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: isSelected ? context.palette.brand : Colors.grey,
                size: 20,
              ),
            ),
            const SizedBox(width: PostgramSpacing.space2),

            // Title and description
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: PostgramTypography.fontFamily,
                      fontSize: PostgramTypography.body,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                      color: textColor,
                    ),
                  ),
                  Text(
                    description,
                    style: TextStyle(
                      fontFamily: PostgramTypography.fontFamily,
                      fontSize: PostgramTypography.caption,
                      color: subtitleColor,
                    ),
                  ),
                ],
              ),
            ),

            // Selection indicator
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: isSelected
                    ? context.palette.brand
                    : (isDarkMode ? context.palette.surface : Colors.white),
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? context.palette.brand : Colors.grey,
                ),
              ),
              child: isSelected
                  ? const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 14,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomAudiencePicker(
    Color surfaceColor,
    Color textColor,
    Color subtitleColor,
  ) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: PostgramSpacing.space3),
      padding: const EdgeInsets.all(PostgramSpacing.space2),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        border: Border.all(color: context.palette.border),
      ),
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _followersFuture ??= _loadFollowers(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Text(
              'Followers could not be loaded.',
              style: TextStyle(color: subtitleColor),
            );
          }
          if (!snapshot.hasData) {
            return const Padding(
              padding: EdgeInsets.all(18),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final followers = snapshot.data!;
          if (followers.isEmpty) {
            return Text(
              'You need followers before creating a custom audience.',
              style: TextStyle(color: subtitleColor),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Text(
                  'Choose followers',
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ...followers.map((person) {
                final uid = person['uid'].toString();
                final name =
                    (person['displayName'] ??
                            person['name'] ??
                            person['username'] ??
                            uid)
                        .toString();
                return CheckboxListTile(
                  dense: true,
                  value: _selectedCustomUidSet.contains(uid),
                  activeColor: context.palette.brand,
                  title: Text(
                    name,
                    style: TextStyle(color: textColor, fontSize: 13),
                  ),
                  subtitle: person['displayName'] == null
                      ? null
                      : Text(
                          person['displayName'].toString(),
                          style: TextStyle(color: subtitleColor, fontSize: 11),
                        ),
                  onChanged: (checked) => setState(() {
                    if (checked == true) {
                      _selectedCustomUidSet.add(uid);
                    } else {
                      _selectedCustomUidSet.remove(uid);
                    }
                  }),
                );
              }),
            ],
          );
        },
      ),
    );
  }

  /// Builds the info message
  Widget _buildInfoMessage(
    BuildContext context,
    bool isDarkMode,
    Color surfaceColor,
    Color subtitleColor,
  ) {
    return Container(
      margin: const EdgeInsets.all(PostgramSpacing.space3),
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        border: Border.all(
          color: isDarkMode ? context.palette.border : context.palette.border,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(PostgramSpacing.space1),
            decoration: BoxDecoration(
              color: context.palette.brand.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.info_rounded,
              color: context.palette.brand,
              size: 18,
            ),
          ),
          const SizedBox(width: PostgramSpacing.space2),
          Expanded(
            child: Text(
              'Your audience selection applies only to this story. If you update your audience later, it won\'t affect this story.',
              style: TextStyle(
                fontFamily: PostgramTypography.fontFamily,
                fontSize: PostgramTypography.caption,
                color: subtitleColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the Save Audience button
  Widget _buildSaveButton(
    BuildContext context,
    bool isDarkMode,
    Color surfaceColor,
  ) {
    return Container(
      margin: const EdgeInsets.all(PostgramSpacing.space4),
      child: CustomButton(
        text: _saving ? 'Saving…' : '👥 Save Audience',
        onPressed: _saveAudience,
        height: 56,
      ),
    );
  }

  /// Builds bottom navigation bar

  /// Builds navigation item

  /// Builds navigation item with badge
}

/// Extension for StoryAudience to get display strings
class StoryAudienceExtensions {
  static String getDisplayName(StoryAudience audience) {
    switch (audience) {
      case StoryAudience.everyone:
        return 'Everyone';
      case StoryAudience.followers:
        return 'Followers';
      case StoryAudience.closeFriends:
        return 'Close Friends';
      case StoryAudience.custom:
        return 'Custom Audience';
    }
  }

  static IconData getIcon(StoryAudience audience) {
    switch (audience) {
      case StoryAudience.everyone:
        return Icons.public_rounded;
      case StoryAudience.followers:
        return Icons.people_rounded;
      case StoryAudience.closeFriends:
        return Icons.star_rounded;
      case StoryAudience.custom:
        return Icons.group_add_rounded;
    }
  }
}

/// Widget for audience selection radio button
class AudienceRadioButton extends StatelessWidget {
  final StoryAudience value;
  final StoryAudience groupValue;
  final ValueChanged<StoryAudience> onChanged;

  const AudienceRadioButton({
    super.key,
    required this.value,
    required this.groupValue,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = value == groupValue;
    return GestureDetector(
      onTap: () => onChanged(value),
      child: Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: isSelected ? context.palette.brand : Colors.transparent,
          shape: BoxShape.circle,
          border: Border.all(color: context.palette.brand),
        ),
        child: isSelected
            ? const Icon(Icons.check_rounded, color: Colors.white, size: 14)
            : null,
      ),
    );
  }
}

/// Story audience selection provider
final storyAudienceProvider = StateProvider<StoryAudience>(
  (ref) => StoryAudience.closeFriends,
);
