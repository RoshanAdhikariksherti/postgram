import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/utils/theme.dart';
import 'package:postgram/core/theme/design_tokens.dart';

class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _displayNameController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();
  final TextEditingController _websiteController =
      TextEditingController(text: 'https://');
  final TextEditingController _locationController = TextEditingController();

  String? _coverPhotoUrl;
  String? _profilePhotoUrl;
  final bool _isUsernameValid = true;
  bool _saving = false;
  bool _uploadingCover = false;
  bool _uploadingAvatar = false;

  int get _bioCharCount => _bioController.text.length;
  final int _maxBioChars = 150;

  @override
  void initState() {
    super.initState();
    _loadExistingProfile();
  }

  Future<void> _loadExistingProfile() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final data = doc.data() ?? const <String, dynamic>{};
      if (!mounted) return;
      setState(() {
        _displayNameController.text =
            (data['displayName'] ?? user.displayName ?? '').toString();
        final uname = (data['username'] ?? '').toString();
        _usernameController.text = uname.isEmpty ? '' : '@$uname';
        _bioController.text = (data['bio'] ?? '').toString();
        final site = (data['website'] ?? '').toString();
        if (site.isNotEmpty) _websiteController.text = site;
        _locationController.text = (data['location'] ?? '').toString();
        _profilePhotoUrl = data['photoUrl']?.toString() ?? user.photoURL;
        _coverPhotoUrl = (data['coverUrl'] ?? data['coverPhotoUrl'])?.toString();
      });
    } catch (_) {}
  }

  Future<void> _saveProfile() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final rawUsername =
            _usernameController.text.trim().replaceFirst(RegExp(r'^@+'), '');
        final displayName = _displayNameController.text.trim();
        final website = _websiteController.text.trim();
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'displayName': displayName,
          if (rawUsername.isNotEmpty) 'username': rawUsername,
          'bio': _bioController.text.trim(),
          if (website != 'https://' && website.isNotEmpty) 'website': website,
          'location': _locationController.text.trim(),
          if (_profilePhotoUrl != null && _profilePhotoUrl!.isNotEmpty)
            'photoUrl': _profilePhotoUrl,
          if (_coverPhotoUrl != null && _coverPhotoUrl!.isNotEmpty)
            'coverUrl': _coverPhotoUrl,
          'profileCompleted': true,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        if (displayName.isNotEmpty) {
          await user.updateDisplayName(displayName);
        }
        if (_profilePhotoUrl != null && _profilePhotoUrl!.startsWith('http')) {
          await user.updatePhotoURL(_profilePhotoUrl);
        }
      }
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Profile saved successfully!')),
      );
      context.go('/home');
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Could not save profile: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }


  Future<void> _pickAndUploadPhoto({required bool isCover}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to upload photos.')),
      );
      return;
    }
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
        maxWidth: isCover ? 2048 : 1200,
        maxHeight: isCover ? 2048 : 1200,
      );
      if (picked == null) return;
      if (rejectOversizedMedia(
        context,
        picked,
        maxBytes: MediaSizeLimits.avatarMaxImageBytes,
        mediaLabel: isCover ? 'cover photo' : 'photo',
      )) {
        return;
      }
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) return;

      if (!mounted) return;
      setState(() {
        if (isCover) {
          _uploadingCover = true;
        } else {
          _uploadingAvatar = true;
        }
      });

      final ext = picked.mimeType?.split('/').last ?? 'jpg';
      final result = await MediaStorageService().uploadImageBytes(
        bytes,
        folder: isCover ? 'covers/${user.uid}' : 'avatars/${user.uid}',
        fileName: '${isCover ? 'cover' : 'avatar'}_${DateTime.now().millisecondsSinceEpoch}.$ext',
        contentType: picked.mimeType ?? 'image/jpeg',
        maxBytes: MediaSizeLimits.avatarMaxImageBytes,
      );

      if (!mounted) return;
      setState(() {
        if (isCover) {
          _coverPhotoUrl = result.url;
        } else {
          _profilePhotoUrl = result.url;
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not upload photo: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          if (isCover) {
            _uploadingCover = false;
          } else {
            _uploadingAvatar = false;
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    _websiteController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: PostgramColors.text),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: AppBarTitleWithLogo(child: const Text(
          'Complete Your Profile',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: PostgramColors.text,
          ),
        )),
        actions: [
          TextButton(
            onPressed: () {
              // Skip for now
              context.go('/home');
            },
            child: Text(
              'Skip for Now',
              style: TextStyle(
                fontSize: 14,
                color: context.palette.brand,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Progress Indicator
            Container(
              height: 4,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [context.palette.brand, context.palette.brandSoft],
                ),
              ),
            ),

            const SizedBox(height: kSpacingMD),

            // Cover Photo Section
            GestureDetector(
              onTap: _uploadingCover ? null : () => _pickAndUploadPhoto(isCover: true),
              child: Container(
                height: 160,
                margin: const EdgeInsets.symmetric(horizontal: kSpacingXL),
                decoration: BoxDecoration(
                  color: PostgramColors.grayExtraLight,
                  borderRadius: BorderRadius.circular(kBorderRadiusLG),
                  border: Border.all(color: PostgramColors.border),
                  image: _coverPhotoUrl != null && _coverPhotoUrl!.isNotEmpty
                      ? DecorationImage(
                          image: NetworkImage(_coverPhotoUrl!),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: _coverPhotoUrl == null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: context.palette.brand.withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.camera_alt,
                                color: context.palette.brand,
                                size: 28,
                              ),
                            ),
                            const SizedBox(height: kSpacingSM),
                            Text(
                              'Add Cover Photo',
                              style: TextStyle(
                                color: context.palette.brand,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      )
                    : null,
              ),
            ),

            // Profile Photo (overlay on cover)
            Positioned.fill(
              top: 100,
              child: Align(
                alignment: Alignment.topCenter,
                child: GestureDetector(
                  onTap: _uploadingAvatar ? null : () => _pickAndUploadPhoto(isCover: false),
                  child: Container(
                    margin: const EdgeInsets.only(top: 40),
                    child: Stack(
                      children: [
                        CircleAvatar(
                          radius: 48,
                          backgroundColor: PostgramColors.grayExtraLight,
                          backgroundImage: _profilePhotoUrl != null && _profilePhotoUrl!.isNotEmpty
                              ? NetworkImage(_profilePhotoUrl!)
                              : null,
                          child: _profilePhotoUrl == null
                              ? const Icon(
                                  Icons.person,
                                  size: 48,
                                  color: PostgramColors.gray,
                                )
                              : null,
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: context.palette.brand,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2,
                              ),
                            ),
                            child: const Icon(
                              Icons.camera_alt,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: kSpacingMD),

            // Profile Photo Label (outside stack for proper layout)
            Padding(
              padding:
                  const EdgeInsets.only(top: kSpacingXL, bottom: kSpacingXL),
              child: GestureDetector(
                onTap: _uploadingAvatar ? null : () => _pickAndUploadPhoto(isCover: false),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: kSpacingXL),
                  child: Column(
                    children: [
                      if (_profilePhotoUrl == null)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: PostgramColors.grayExtraLight,
                            shape: BoxShape.circle,
                            border: Border.all(color: PostgramColors.border),
                          ),
                          child: const Icon(
                            Icons.camera_alt,
                            color: PostgramColors.gray,
                            size: 24,
                          ),
                        ),
                      const SizedBox(height: kSpacingSM),
                      Text(
                        'Add Profile Photo',
                        style: TextStyle(
                          color: context.palette.brand,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Form Fields
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpacingXL),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Display Name
                  const Text(
                    'Display Name',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: PostgramColors.text,
                    ),
                  ),
                  const SizedBox(height: kSpacingXS),
                  TextFormField(
                    controller: _displayNameController,
                    decoration: InputDecoration(
                      hintText: 'John Doe',
                      hintStyle:
                          const TextStyle(color: PostgramColors.textMuted),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(kBorderRadiusMD),
                        borderSide:
                            const BorderSide(color: PostgramColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(kBorderRadiusMD),
                        borderSide:
                            const BorderSide(color: PostgramColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(kBorderRadiusMD),
                        borderSide: BorderSide(
                          color: context.palette.brand,
                          width: 2,
                        ),
                      ),
                      filled: true,
                      fillColor: PostgramColors.grayExtraLight,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: kSpacingMD,
                        vertical: kSpacingMD,
                      ),
                    ),
                    style: const TextStyle(color: PostgramColors.text),
                  ),
                  const SizedBox(height: kSpacingMD),

                  // Username
                  const Text(
                    'Username',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: PostgramColors.text,
                    ),
                  ),
                  const SizedBox(height: kSpacingXS),
                  TextFormField(
                    controller: _usernameController,
                    decoration: InputDecoration(
                      hintText: '@johndoe',
                      hintStyle:
                          const TextStyle(color: PostgramColors.textMuted),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(kBorderRadiusMD),
                        borderSide:
                            const BorderSide(color: PostgramColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(kBorderRadiusMD),
                        borderSide:
                            const BorderSide(color: PostgramColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(kBorderRadiusMD),
                        borderSide: BorderSide(
                          color: context.palette.brand,
                          width: 2,
                        ),
                      ),
                      filled: true,
                      fillColor: PostgramColors.grayExtraLight,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: kSpacingMD,
                        vertical: kSpacingMD,
                      ),
                      suffixIcon: _isUsernameValid
                          ? Icon(
                              Icons.check_circle,
                              color: context.palette.positive,
                            )
                          : null,
                    ),
                    style: const TextStyle(color: PostgramColors.text),
                  ),
                  const SizedBox(height: kSpacingMD),

                  // Bio
                  const Text(
                    'Bio',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: PostgramColors.text,
                    ),
                  ),
                  const SizedBox(height: kSpacingXS),
                  TextFormField(
                    controller: _bioController,
                    maxLength: _maxBioChars,
                    maxLines: 3,
                    minLines: 1,
                    decoration: InputDecoration(
                      hintText: 'Tell the world about yourself...',
                      hintStyle:
                          const TextStyle(color: PostgramColors.textMuted),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(kBorderRadiusMD),
                        borderSide:
                            const BorderSide(color: PostgramColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(kBorderRadiusMD),
                        borderSide:
                            const BorderSide(color: PostgramColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(kBorderRadiusMD),
                        borderSide: BorderSide(
                          color: context.palette.brand,
                          width: 2,
                        ),
                      ),
                      filled: true,
                      fillColor: PostgramColors.grayExtraLight,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: kSpacingMD,
                        vertical: kSpacingMD,
                      ),
                      counterText: '$_bioCharCount/$_maxBioChars',
                      counterStyle: const TextStyle(
                        fontSize: 12,
                        color: PostgramColors.textMuted,
                      ),
                    ),
                    style: const TextStyle(color: PostgramColors.text),
                    onChanged: (value) => setState(() {}),
                  ),
                  const SizedBox(height: kSpacingMD),

                  // Website
                  const Text(
                    'Website',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: PostgramColors.text,
                    ),
                  ),
                  const SizedBox(height: kSpacingXS),
                  TextFormField(
                    controller: _websiteController,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      hintText: 'https://',
                      hintStyle:
                          const TextStyle(color: PostgramColors.textMuted),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(kBorderRadiusMD),
                        borderSide:
                            const BorderSide(color: PostgramColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(kBorderRadiusMD),
                        borderSide:
                            const BorderSide(color: PostgramColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(kBorderRadiusMD),
                        borderSide: BorderSide(
                          color: context.palette.brand,
                          width: 2,
                        ),
                      ),
                      filled: true,
                      fillColor: PostgramColors.grayExtraLight,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: kSpacingMD,
                        vertical: kSpacingMD,
                      ),
                    ),
                    style: const TextStyle(color: PostgramColors.text),
                  ),
                  const SizedBox(height: kSpacingMD),

                  // Location
                  const Text(
                    'Location',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: PostgramColors.text,
                    ),
                  ),
                  const SizedBox(height: kSpacingXS),
                  TextFormField(
                    controller: _locationController,
                    decoration: InputDecoration(
                      hintText: 'Enter your location',
                      hintStyle:
                          const TextStyle(color: PostgramColors.textMuted),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(kBorderRadiusMD),
                        borderSide:
                            const BorderSide(color: PostgramColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(kBorderRadiusMD),
                        borderSide:
                            const BorderSide(color: PostgramColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(kBorderRadiusMD),
                        borderSide: BorderSide(
                          color: context.palette.brand,
                          width: 2,
                        ),
                      ),
                      filled: true,
                      fillColor: PostgramColors.grayExtraLight,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: kSpacingMD,
                        vertical: kSpacingMD,
                      ),
                      prefixIcon: const Icon(
                        Icons.location_on_outlined,
                        color: PostgramColors.gray,
                      ),
                    ),
                    style: const TextStyle(color: PostgramColors.text),
                  ),
                  const SizedBox(height: kSpacingXL),

                  // Save Button
                  ElevatedButton(
                    onPressed: _saving ? null : _saveProfile,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.palette.brand,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: kSpacingMD),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(kBorderRadiusFull),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    child: Text(_saving ? 'Saving...' : 'Save & Continue'),
                  ),
                  const SizedBox(height: kSpacingMD),

                  // Skip Button
                  TextButton(
                    onPressed: () => context.go('/home'),
                    child: const Text(
                      'Skip for Now',
                      style: TextStyle(
                        fontSize: 14,
                        color: PostgramColors.textSecondary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: kSpacingMD),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
