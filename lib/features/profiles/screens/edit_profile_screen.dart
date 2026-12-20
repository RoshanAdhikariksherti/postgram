import 'dart:io';
import 'package:postgram/core/design_system/postgram_spacing.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/custom_button.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/shared/models/user_profile.dart';
import 'package:postgram/core/design_system/postgram_typography.dart';

/// Edit Profile Screen - Complete implementation matching the provided UI design
/// Features: Cover photo, profile photo, form fields, validation, save button
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _displayNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _bioController = TextEditingController();
  final _websiteController = TextEditingController();
  final _locationController = TextEditingController();
  final _professionalTitleController = TextEditingController();

  File? _avatarFile;
  File? _coverFile;
  bool _isSaving = false;
  String? _usernameError;
  bool _isUsernameAvailable = true;
  bool _isUsernameChecking = false;
  int _bioCharCount = 0;
  UserProfile? _currentProfile;

  static const int _maxBioLength = 160;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _bioController.addListener(_updateBioCharCount);
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    _websiteController.dispose();
    _locationController.dispose();
    _professionalTitleController.dispose();
    super.dispose();
  }

  void _updateBioCharCount() {
    setState(() => _bioCharCount = _bioController.text.length);
  }

  void _loadProfile() async {
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser != null) {
      final repository = ref.read(profileRepositoryProvider);
      final profile = await repository.getUserProfile(currentUser.uid);
      if (profile != null) {
        final professionalTitle = await repository.getProfessionalTitle(
          currentUser.uid,
        );
        if (mounted) {
          setState(() {
            _currentProfile = profile;
            _displayNameController.text = profile.displayName;
            _usernameController.text = profile.username;
            _bioController.text = profile.bio ?? '';
            _websiteController.text = profile.website ?? '';
            _locationController.text = profile.location ?? '';
            _professionalTitleController.text = professionalTitle ?? '';
            _bioCharCount = _bioController.text.length;
          });
        }
      }
    }
  }

  Future<void> _pickAvatar() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked != null && mounted) {
      if (rejectOversizedMedia(
        context,
        picked,
        maxBytes: MediaSizeLimits.avatarMaxImageBytes,
        mediaLabel: 'photo',
      )) {
        return;
      }
      setState(() => _avatarFile = File(picked.path));
    }
  }

  Future<void> _pickCover() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked != null && mounted) {
      if (rejectOversizedMedia(
        context,
        picked,
        maxBytes: MediaSizeLimits.avatarMaxImageBytes,
        mediaLabel: 'cover photo',
      )) {
        return;
      }
      setState(() => _coverFile = File(picked.path));
    }
  }

  Future<void> _checkUsernameAvailability() async {
    final username = _usernameController.text.trim();
    if (username.isEmpty || username == _currentProfile?.username) {
      setState(() {
        _usernameError = null;
        _isUsernameAvailable = true;
      });
      return;
    }

    setState(() {
      _isUsernameChecking = true;
      _usernameError = null;
    });

    try {
      final isAvailable = await ref
          .read(profileRepositoryProvider)
          .isUsernameAvailable(username);

      if (mounted) {
        setState(() {
          _isUsernameChecking = false;
          _isUsernameAvailable = isAvailable;
          _usernameError = isAvailable ? null : 'Username is not available';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUsernameChecking = false;
          _usernameError = 'Error checking availability';
        });
      }
    }
  }

  Future<void> _handleSave() async {
    if (_isSaving) return;

    final displayName = _displayNameController.text.trim();
    final username = _usernameController.text.trim();
    final bio = _bioController.text.trim();
    final website = _websiteController.text.trim();
    final location = _locationController.text.trim();
    final professionalTitle = _professionalTitleController.text.trim();

    if (displayName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your name'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (username.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a username'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (username != _currentProfile?.username && !_isUsernameAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Username is not available'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      String? photoUrl = _currentProfile?.photoUrl;
      String? coverUrl = _currentProfile?.coverUrl;

      if (_avatarFile != null) {
        photoUrl = await ref
            .read(profileRepositoryProvider)
            .uploadImage(
              uid: _currentProfile!.uid,
              imageFile: _avatarFile!,
              path: 'avatars',
            );
      }

      if (_coverFile != null) {
        coverUrl = await ref
            .read(profileRepositoryProvider)
            .uploadImage(
              uid: _currentProfile!.uid,
              imageFile: _coverFile!,
              path: 'covers',
            );
      }

      if (username != _currentProfile!.username) {
        final isAvailable = await ref
            .read(profileRepositoryProvider)
            .isUsernameAvailable(username);
        if (!isAvailable) {
          throw Exception('Username @$username is already taken');
        }
        await ref
            .read(profileRepositoryProvider)
            .updateUsername(
              uid: _currentProfile!.uid,
              oldUsername: _currentProfile!.username,
              newUsername: username,
            );
      }

      final updated = _currentProfile!.copyWith(
        displayName: displayName,
        username: username,
        bio: bio.isEmpty ? null : bio,
        website: website.isEmpty
            ? null
            : website.startsWith('http')
            ? website
            : 'https://$website',
        location: location.isEmpty ? null : location,
        photoUrl: photoUrl,
        coverUrl: coverUrl,
      );

      final repository = ref.read(profileRepositoryProvider);
      await repository.updateProfile(updated);
      await repository.updateProfessionalTitle(
        uid: updated.uid,
        professionalTitle: professionalTitle.isEmpty ? null : professionalTitle,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Profile updated successfully!'),
            backgroundColor: context.palette.positive,
          ),
        );
        context.go('/profile/${_currentProfile!.uid}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update profile: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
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
    final textColor = context.palette.textPrimary;
    final subtitleColor = context.palette.textSecondary;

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
          child: Flexible(
            child: Text(
              'Edit Profile',
              overflow: TextOverflow.ellipsis,
              style: PostgramTypography.heading3Style(context, color: textColor),
            ),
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
              text: 'Save',
              height: 36,
              isLoading: _isSaving,
              onPressed: _handleSave,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Cover Photo Section
            _buildCoverPhotoSection(context, isDarkMode, surfaceColor),

            // Profile Photo Section
            _buildProfilePhotoSection(
              context,
              isDarkMode,
              surfaceColor,
              textColor,
            ),

            // Form Fields
            _buildFormFields(
              context,
              isDarkMode,
              surfaceColor,
              textColor,
              subtitleColor,
            ),

            // Save Button
            _buildSaveButton(context, isDarkMode, surfaceColor),
          ],
        ),
      ),
    );
  }

  /// Builds the cover photo section with change button
  Widget _buildCoverPhotoSection(
    BuildContext context,
    bool isDarkMode,
    Color surfaceColor,
  ) {
    ImageProvider<Object>? coverImage;
    if (_coverFile != null) {
      coverImage = FileImage(_coverFile!);
    } else if (_currentProfile?.coverUrl != null) {
      coverImage = NetworkImage(_currentProfile!.coverUrl!);
    }

    final coverHeight = (MediaQuery.sizeOf(context).width / 16 * 9).clamp(100.0, 220.0);

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.space3,
        vertical: PostgramSpacing.space2,
      ),
      height: coverHeight,
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        border: Border.all(
          color: context.palette.border,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Cover image
          ClipRRect(
            borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
            child: coverImage == null
                ? Container(
                    decoration: BoxDecoration(
                      color: context.palette.surface,
                      borderRadius: BorderRadius.circular(
                        DesignTokens.radiusLg,
                      ),
                    ),
                    child: Icon(
                      Icons.image_outlined,
                      size: 40,
                      color: context.palette.textMuted,
                    ),
                  )
                : Image(
                    image: coverImage,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      decoration: BoxDecoration(
                        color: context.palette.surface,
                        borderRadius: BorderRadius.circular(
                          DesignTokens.radiusLg,
                        ),
                      ),
                      child: Icon(
                        Icons.image_outlined,
                        size: 40,
                        color: context.palette.textMuted,
                      ),
                    ),
                    loadingBuilder: (_, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        decoration: BoxDecoration(
                          color: context.palette.surface,
                          borderRadius: BorderRadius.circular(
                            DesignTokens.radiusLg,
                          ),
                        ),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: context.palette.brand,
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // Change Cover Photo button
          Positioned(
            bottom: PostgramSpacing.space2,
            right: PostgramSpacing.space2,
            child: GestureDetector(
              onTap: _pickCover,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: PostgramSpacing.space3,
                  vertical: PostgramSpacing.space2,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.camera_alt_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                    SizedBox(width: PostgramSpacing.space1),
                    Text(
                      'Change Cover Photo',
                      style: TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the profile photo section with change button
  Widget _buildProfilePhotoSection(
    BuildContext context,
    bool isDarkMode,
    Color surfaceColor,
    Color textColor,
  ) {
    ImageProvider<Object>? profileImage;
    if (_avatarFile != null) {
      profileImage = FileImage(_avatarFile!);
    } else if (_currentProfile?.photoUrl != null) {
      profileImage = NetworkImage(_currentProfile!.photoUrl!);
    }

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.space3,
        vertical: PostgramSpacing.space2,
      ),
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        border: Border.all(
          color: context.palette.border,
        ),
      ),
      child: Row(
        children: [
          // Profile photo
          Container(
            width: MediaQuery.sizeOf(context).width * 0.18,
            height: MediaQuery.sizeOf(context).width * 0.18,
            constraints: const BoxConstraints(minHeight: 64, maxWidth: 100, maxHeight: 100),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: context.palette.border,
                width: 2,
              ),
            ),
            child: ClipOval(
              child: profileImage == null
                  ? Container(
                      color: context.palette.surface,
                      child: Icon(
                        Icons.person_outline_rounded,
                        size: 40,
                        color: context.palette.textMuted,
                      ),
                    )
                  : Image(
                      image: profileImage,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: context.palette.surface,
                        child: Icon(
                          Icons.person_outline_rounded,
                          size: 40,
                          color: context.palette.textMuted,
                        ),
                      ),
                      loadingBuilder: (_, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Container(
                          color: context.palette.surface,
                          child: Center(
                            child: CircularProgressIndicator(
                              color: context.palette.brand,
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
          const SizedBox(width: PostgramSpacing.space3),

          // Change Profile Photo button
          Flexible(
            child: GestureDetector(
              onTap: _pickAvatar,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: PostgramSpacing.space3,
                vertical: PostgramSpacing.space2,
              ),
              decoration: BoxDecoration(
                color: context.palette.brand,
                borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.camera_alt_rounded, color: Colors.white, size: 16),
                  SizedBox(width: PostgramSpacing.space1),
                  Flexible(
                    child: Text(
                      'Change Profile Photo',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          ),
        ],
      ),
    );
  }

  /// Builds all form fields
  Widget _buildFormFields(
    BuildContext context,
    bool isDarkMode,
    Color surfaceColor,
    Color textColor,
    Color subtitleColor,
  ) {
    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.space3,
        vertical: PostgramSpacing.space2,
      ),
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        border: Border.all(
          color: context.palette.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Edit Name
          Text(
            'Edit Name',
            style: PostgramTypography.heading4Style(context, color: textColor),
          ),
          const SizedBox(height: PostgramSpacing.space1),
          _buildTextField(
            context: context,
            controller: _displayNameController,
            prefixIcon: Icons.person_outline_rounded,
            hintText: 'Enter your name',
            isDarkMode: isDarkMode,
            textColor: textColor,
          ),
          const SizedBox(height: PostgramSpacing.space4),

          // Username
          Text(
            'Username',
            style: PostgramTypography.heading4Style(context, color: textColor),
          ),
          const SizedBox(height: PostgramSpacing.space1),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildTextField(
                  context: context,
                  controller: _usernameController,
                  prefixIcon: Icons.alternate_email_rounded,
                  hintText: 'Enter username',
                  isDarkMode: isDarkMode,
                  textColor: textColor,
                  onChanged: (value) => _checkUsernameAvailability(),
                ),
              ),
              const SizedBox(width: PostgramSpacing.space2),
              if (_isUsernameChecking)
                const SizedBox(
                  width: 20,
                  height: 48,
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else if (_isUsernameAvailable &&
                  _usernameController.text.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: PostgramSpacing.space2,
                    vertical: PostgramSpacing.space1,
                  ),
                  decoration: BoxDecoration(
                    color: context.palette.positive.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(
                      DesignTokens.radiusFull,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        color: context.palette.positive,
                        size: 16,
                      ),
                      SizedBox(width: PostgramSpacing.space1),
                      Text(
                        'Available',
                        style: TextStyle(
                          color: context.palette.positive,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (_usernameError != null)
            Padding(
              padding: const EdgeInsets.only(top: PostgramSpacing.space1),
              child: Text(
                _usernameError!,
                style: TextStyle(color: context.palette.negative, fontSize: 12),
              ),
            ),
          Text(
            'Your unique identity on Postgram',
            style: PostgramTypography.captionStyle(
              context,
              color: subtitleColor,
            ),
          ),
          const SizedBox(height: PostgramSpacing.space4),

          // Bio
          Text(
            'Bio',
            style: PostgramTypography.heading4Style(context, color: textColor),
          ),
          const SizedBox(height: PostgramSpacing.space1),
          _buildTextField(
            context: context,
            controller: _bioController,
            prefixIcon: Icons.edit_outlined,
            hintText: 'Tell people about yourself',
            maxLines: 3,
            isDarkMode: isDarkMode,
            textColor: textColor,
          ),
          const SizedBox(height: PostgramSpacing.space1),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Include http:// for external links',
                  overflow: TextOverflow.ellipsis,
                  style: PostgramTypography.captionStyle(
                    context,
                    color: subtitleColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$_bioCharCount/$_maxBioLength',
                style: TextStyle(
                  fontSize: 12,
                  color: _bioCharCount > _maxBioLength
                      ? context.palette.negative
                      : subtitleColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: PostgramSpacing.space4),

          // Website
          _buildTextField(
            context: context,
            controller: _websiteController,
            prefixIcon: Icons.link_rounded,
            hintText: 'www.yourwebsite.com',
            keyboardType: TextInputType.url,
            isDarkMode: isDarkMode,
            textColor: textColor,
          ),
          const SizedBox(height: PostgramSpacing.space2),
          Text(
            'Include http:// for external links',
            style: PostgramTypography.captionStyle(
              context,
              color: subtitleColor,
            ),
          ),
          const SizedBox(height: PostgramSpacing.space4),

          // Location
          _buildTextField(
            context: context,
            controller: _locationController,
            prefixIcon: Icons.location_on_rounded,
            hintText: 'San Francisco, CA',
            isDarkMode: isDarkMode,
            textColor: textColor,
          ),
          const SizedBox(height: PostgramSpacing.space4),

          // Professional Title
          Text(
            'Professional Title',
            style: PostgramTypography.heading4Style(context, color: textColor),
          ),
          const SizedBox(height: PostgramSpacing.space1),
          _buildTextField(
            context: context,
            controller: _professionalTitleController,
            prefixIcon: Icons.work_outline_rounded,
            hintText: 'Product Designer',
            isDarkMode: isDarkMode,
            textColor: textColor,
          ),
          if (_currentProfile != null) ...[
            const SizedBox(height: PostgramSpacing.space4),
            Row(
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: 16,
                  color: context.palette.textMuted,
                ),
                const SizedBox(width: PostgramSpacing.space2),
                Text(
                  'Joined ${DateFormat('MMMM yyyy').format(_currentProfile!.createdAt)}',
                  style: TextStyle(
                    fontSize: 13,
                    color: context.palette.textMuted,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Builds a text field with prefix icon
  Widget _buildTextField({
    required BuildContext context,
    required TextEditingController controller,
    required IconData prefixIcon,
    String? hintText,
    int maxLines = 1,
    TextInputType? keyboardType,
    bool isDarkMode = false,
    Color textColor = Colors.black,
    ValueChanged<String>? onChanged,
  }) {
    final borderColor = context.palette.border;
    final fillColor = context.palette.elevated;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: PostgramSpacing.space2),
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(prefixIcon, color: context.palette.brand, size: 18),
          const SizedBox(width: PostgramSpacing.space2),
          Expanded(
            child: TextField(
              controller: controller,
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: TextStyle(
                  color: context.palette.textMuted,
                ),
                border: InputBorder.none,
                isDense: true,
              ),
              style: TextStyle(color: textColor, fontSize: 15),
              maxLines: maxLines,
              minLines: 1,
              keyboardType: keyboardType,
              onChanged: onChanged,
              inputFormatters: keyboardType == TextInputType.url
                  ? [
                      FilteringTextInputFormatter.allow(
                        RegExp(r'[a-zA-Z0-9@.:_/\-]'),
                      ),
                    ]
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the Save Changes button
  Widget _buildSaveButton(
    BuildContext context,
    bool isDarkMode,
    Color surfaceColor,
  ) {
    return Container(
      margin: const EdgeInsets.all(PostgramSpacing.space4),
      child: CustomButton(
        text: 'Save Changes',
        onPressed: _handleSave,
        isLoading: _isSaving,
        height: 56,
      ),
    );
  }

  /// Builds bottom navigation bar

  /// Builds navigation item
}
