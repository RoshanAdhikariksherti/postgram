import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/postgram_spacing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/design_system/borders.dart';
import 'package:postgram/core/design_system/icons.dart';

import 'package:postgram/core/design_system/typography.dart';
import 'package:postgram/core/design_system/components/buttons.dart';
import 'package:postgram/features/authentication/controllers/username_controller.dart';
import 'package:postgram/features/authentication/models/username_model.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/shared/models/user_profile.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// CHOOSE USERNAME SCREEN
/// ============================================================================
///
/// Screen for selecting a username during onboarding.
/// Allows users to choose a unique username for their profile.
///
/// ============================================================================

class ChooseUsernameScreen extends ConsumerStatefulWidget {
  final String? displayName;

  const ChooseUsernameScreen({super.key, this.displayName});

  @override
  ConsumerState<ChooseUsernameScreen> createState() =>
      _ChooseUsernameScreenState();
}

class _ChooseUsernameScreenState extends ConsumerState<ChooseUsernameScreen> {
  final TextEditingController _usernameController = TextEditingController();
  final FocusNode _usernameFocus = FocusNode();
  UserProfile? _profile;
  bool _isLoadingProfile = true;
  final bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadProfile();

    // Focus the username field
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _usernameFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _usernameFocus.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    if (_isSaving) return;
    setState(() {
      _isLoadingProfile = true;
      _errorMessage = null;
    });

    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) {
      if (mounted) {
        setState(() {
          _isLoadingProfile = false;
          _errorMessage = 'Your session expired. Please sign in again.';
        });
      }
      return;
    }

    try {
      final profile =
          await ref.read(profileRepositoryProvider).getUserProfile(user.uid);
      if (!mounted) return;
      if (profile == null) {
        throw StateError(
          'Your profile could not be found. Please try registering again.',
        );
      }

      setState(() => _profile = profile);
      final controller = ref.read(usernameControllerProvider.notifier);
      final suggestedName = widget.displayName?.trim();
      controller.generateSuggestions(
        suggestedName != null && suggestedName.isNotEmpty
            ? suggestedName
            : profile.displayName,
      );
      if (_usernameController.text.isEmpty) {
        _usernameController.text = profile.username;
        controller.setUsername(profile.username);
      }
    } catch (e) {
      if (mounted) setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isLoadingProfile = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() => _errorMessage = message);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: context.palette.negative),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(usernameControllerProvider);
    final controller = ref.read(usernameControllerProvider.notifier);

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.card,
        foregroundColor: context.palette.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(PostgramIcons.back),
          onPressed: () => context.pop(),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Postgram logo
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: PostgramSpacing.space2,
                vertical: PostgramSpacing.space1,
              ),
              decoration: BoxDecoration(
                color: context.palette.brand,
                borderRadius: PostgramBorders.standardRadius,
              ),
              child: Text(
                'P',
                style: PostgramTypography.heading1Style(context).copyWith(
                  color: context.palette.onBrand,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: PostgramSpacing.space2),
            Text(
              'Postgram',
              style: PostgramTypography.heading4Style(context).copyWith(
                fontWeight: FontWeight.bold,
                color: context.palette.textPrimary,
              ),
            ),
          ],
        ),
        centerTitle: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.screenPaddingHorizontal,
          vertical: PostgramSpacing.space4,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Tagline
            Padding(
              padding: const EdgeInsets.only(
                left: PostgramSpacing.space2,
                bottom: PostgramSpacing.space4,
              ),
              child: Text(
                'Postgram \u2022 Connect \u2022 Share \u2022 Belong',
                style: PostgramTypography.captionSmallStyle(context).copyWith(
                  color: context.palette.textMuted,
                ),
              ),
            ),

            // Title
            Text(
              'Choose Your Username',
              style: PostgramTypography.heading1Style(context).copyWith(
                fontWeight: PostgramTypography.weightBold,
                color: context.palette.textPrimary,
              ),
            ),
            const SizedBox(height: PostgramSpacing.space2),

            // Description
            Text(
              'Your username is unique to you and will be your public identity. '
              'You can change it later.',
              style: PostgramTypography.bodyStyle(context).copyWith(
                color: context.palette.textSecondary,
              ),
            ),
            const SizedBox(height: PostgramSpacing.space6),

            // Username Input
            _buildUsernameInput(context, state, controller),

            const SizedBox(height: PostgramSpacing.space2),

            // Validation message
            _buildValidationMessage(context, state),
            _buildErrorMessage(context),

            const SizedBox(height: PostgramSpacing.space6),

            // Suggested usernames
            if (state.suggestions.isNotEmpty)
              _buildSuggestedUsernames(context, state, controller),

            const SizedBox(height: PostgramSpacing.space6),

            // Requirements text
            Text(
              'Usernames must be 3-30 characters, include letters, numbers, '
              'underscores, or periods. No spaces.',
              style: PostgramTypography.captionSmallStyle(context).copyWith(
                color: context.palette.textMuted,
              ),
            ),
            const SizedBox(height: PostgramSpacing.space8),

            // Continue button
            _buildContinueButton(context, state, controller),

            const SizedBox(height: PostgramSpacing.space4),

            // Choose later
            _buildChooseLaterButton(context),

            const SizedBox(height: PostgramSpacing.space4),
          ],
        ),
      ),
    );
  }

  /// Build username input field
  Widget _buildUsernameInput(
    BuildContext context,
    UsernameState state,
    UsernameController controller,
  ) {
    return TextField(
      controller: _usernameController,
      focusNode: _usernameFocus,
      onChanged: controller.setUsername,
      decoration: InputDecoration(
        prefixIcon: Container(
          padding: const EdgeInsets.all(PostgramSpacing.space3),
          child: Text(
            '@',
            style: PostgramTypography.heading3Style(context).copyWith(
              color: context.palette.textMuted,
            ),
          ),
        ),
        hintText: 'john_doe',
        hintStyle: PostgramTypography.bodyStyle(context).copyWith(
          color: context.palette.textMuted,
        ),
        filled: true,
        fillColor: context.palette.card,
        border: OutlineInputBorder(
          borderRadius: PostgramBorders.cardRadius,
          borderSide: BorderSide(
            color: state.validation.isChecking
                ? context.palette.brand
                : context.palette.border,
            width: 1.5,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: PostgramBorders.cardRadius,
          borderSide: BorderSide(
            color: context.palette.border,
            width: 1.0,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: PostgramBorders.cardRadius,
          borderSide: BorderSide(
            color: context.palette.brand,
            width: 2.0,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: PostgramBorders.cardRadius,
          borderSide: BorderSide(
            color: context.palette.negative,
            width: 1.5,
          ),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space4,
          vertical: PostgramSpacing.space3,
        ),
        isDense: true,
        suffixIcon: state.validation.isChecking
            ? Padding(
                padding: EdgeInsets.all(PostgramSpacing.space2),
                child: SizedBox(
                  width: PostgramSpacing.space5,
                  height: PostgramSpacing.space5,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      context.palette.brand,
                    ),
                  ),
                ),
              )
            : state.validation.isAvailable && state.username.isNotEmpty
                ? Icon(
                    Icons.check_circle_rounded,
                    color: context.palette.positive,
                    size: PostgramIcons.md,
                  )
                : null,
      ),
      style: PostgramTypography.bodyStyle(context).copyWith(
        fontWeight: FontWeight.w500,
      ),
      keyboardType: TextInputType.text,
      textInputAction: TextInputAction.done,
      maxLength: UsernameValidator.maxLength + 1, // +1 for @ prefix
      buildCounter: (context,
          {required currentLength, required maxLength, required isFocused}) {
        return null; // Hide counter
      },
      onSubmitted: (value) {
        if (state.canContinue) {
          _continueToNextStep(context);
        }
      },
    );
  }

  /// Build validation message
  Widget _buildValidationMessage(BuildContext context, UsernameState state) {
    if (state.validation.isChecking) {
      return Padding(
        padding: const EdgeInsets.only(left: PostgramSpacing.space1),
        child: Text(
          'Checking availability...',
          style: PostgramTypography.captionSmallStyle(context).copyWith(
            color: context.palette.brand,
          ),
        ),
      );
    }

    if (state.validation.isAvailable && state.username.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(left: PostgramSpacing.space1),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle_rounded,
              color: context.palette.positive,
              size: PostgramIcons.sm,
            ),
            const SizedBox(width: PostgramSpacing.space1),
            Text(
              'Username is available',
              style: PostgramTypography.captionSmallStyle(context).copyWith(
                color: context.palette.positive,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    if (state.validation.errorMessage != null && state.username.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(left: PostgramSpacing.space1),
        child: Text(
          state.validation.errorMessage!,
          style: PostgramTypography.captionSmallStyle(context).copyWith(
            color: context.palette.negative,
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildErrorMessage(BuildContext context) {
    if (_errorMessage == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: PostgramSpacing.space2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _errorMessage!,
            style: PostgramTypography.captionSmallStyle(context).copyWith(
              color: context.palette.negative,
            ),
          ),
          if (_profile == null)
            TextButton(
              onPressed: _isLoadingProfile || _isSaving ? null : _loadProfile,
              child: const Text('Retry'),
            ),
        ],
      ),
    );
  }

  /// Build suggested usernames
  Widget _buildSuggestedUsernames(
    BuildContext context,
    UsernameState state,
    UsernameController controller,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Suggested for you:',
          style: PostgramTypography.labelStyle(context).copyWith(
            fontWeight: FontWeight.w600,
            color: context.palette.textPrimary,
          ),
        ),
        const SizedBox(height: PostgramSpacing.space3),
        Container(
          decoration: BoxDecoration(
            color: context.palette.card,
            borderRadius: PostgramBorders.cardRadius,
            border: Border.all(
              color: context.palette.border,
              width: 1.0,
            ),
          ),
          child: ClipRRect(
            borderRadius: PostgramBorders.cardRadius,
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: state.suggestions.length,
              separatorBuilder: (context, index) => Divider(
                height: 1,
                color: context.palette.border,
              ),
              itemBuilder: (context, index) {
                final suggestion = state.suggestions[index];
                final displaySuggestion = '@$suggestion';
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: PostgramSpacing.space3,
                    vertical: PostgramSpacing.space2,
                  ),
                  leading: Text(
                    displaySuggestion,
                    style: PostgramTypography.bodyStyle(context).copyWith(
                      fontWeight: FontWeight.w500,
                      color: context.palette.textPrimary,
                    ),
                  ),
                  trailing: TextButton.icon(
                    onPressed: () {
                      controller.selectSuggestion(suggestion);
                      _usernameController.text = suggestion;
                      _usernameFocus.requestFocus();
                    },
                    icon: Icon(
                      Icons.person_add_rounded,
                      size: PostgramIcons.sm,
                      color: context.palette.brand,
                    ),
                    label: Text(
                      'Add',
                      style:
                          PostgramTypography.labelSmallStyle(context).copyWith(
                        color: context.palette.brand,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  /// Build continue button
  Widget _buildContinueButton(
    BuildContext context,
    UsernameState state,
    UsernameController controller,
  ) {
    return PostgramPrimaryButton(
      text: 'Continue',
      onPressed: state.canContinue ? () => _continueToNextStep(context) : null,
      isLoading: state.isLoading,
      fullWidth: true,
      size: PostgramButtonSize.large,
    );
  }

  /// Build choose later button
  Widget _buildChooseLaterButton(BuildContext context) {
    return Center(
      child: TextButton(
        onPressed: () => _chooseLater(context),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(
            horizontal: PostgramSpacing.space4,
            vertical: PostgramSpacing.space2,
          ),
        ),
        child: Text(
          'Choose Later',
          style: PostgramTypography.labelStyle(context).copyWith(
            color: context.palette.textMuted,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  /// Continue to next step
  void _continueToNextStep(BuildContext context) {
    final state = ref.read(usernameControllerProvider);
    if (state.canContinue) {
      // Navigate to the next onboarding step.
      context.push('/find-people');
    }
  }

  /// Choose later
  void _chooseLater(BuildContext context) {
    // Continue without choosing a username.
    context.push('/find-people');
  }
}
