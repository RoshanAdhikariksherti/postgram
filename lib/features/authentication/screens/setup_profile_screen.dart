import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/authentication/widgets/auth_ui.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';

/// Onboarding profile setup screen with Cloudinary avatar upload, username
/// reservation, display name, and bio persistence in Firestore.
class SetupProfileScreen extends ConsumerStatefulWidget {
  const SetupProfileScreen({super.key});

  @override
  ConsumerState<SetupProfileScreen> createState() => _SetupProfileScreenState();
}

class _SetupProfileScreenState extends ConsumerState<SetupProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _displayNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _bioController = TextEditingController();

  String? _avatarUrl;
  bool _uploadingAvatar = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _prefill();
  }

  Future<void> _prefill() async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;
    _displayNameController.text = user.displayName ?? '';
    _avatarUrl = user.photoURL;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (!mounted || !doc.exists) return;
      final data = doc.data() ?? const <String, dynamic>{};
      setState(() {
        if ((data['displayName'] ?? '').toString().isNotEmpty) {
          _displayNameController.text = data['displayName'].toString();
        }
        if ((data['username'] ?? '').toString().isNotEmpty) {
          _usernameController.text = data['username'].toString();
        }
        if ((data['bio'] ?? '').toString().isNotEmpty) {
          _bioController.text = data['bio'].toString();
        }
        if ((data['photoUrl'] ?? '').toString().isNotEmpty) {
          _avatarUrl = data['photoUrl'].toString();
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadAvatar() async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      imageQuality: 85,
    );
    if (picked == null) return;
    if (rejectOversizedMedia(
      context,
      picked,
      maxBytes: MediaSizeLimits.avatarMaxImageBytes,
      mediaLabel: 'photo',
    )) {
      return;
    }
    setState(() {
      _uploadingAvatar = true;
      _error = null;
    });
    try {
      final bytes = await picked.readAsBytes();
      final result = await const MediaStorageService().uploadImageBytes(
        bytes,
        folder: 'avatars/${user.uid}',
        fileName: 'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg',
        maxBytes: MediaSizeLimits.avatarMaxImageBytes,
      );
      if (!mounted) return;
      setState(() => _avatarUrl = result.url);
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Failed to upload avatar: $e');
      }
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) {
      setState(() => _error = 'Please sign in first.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final displayName = _displayNameController.text.trim();
      final username = _usernameController.text.trim().toLowerCase();
      final bio = _bioController.text.trim();

      await ref.read(profileRepositoryProvider).saveOnboardingProfile(
            uid: user.uid,
            email: user.email ?? '',
            displayName: displayName,
            username: username,
          );
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'bio': bio,
        if (_avatarUrl != null && _avatarUrl!.isNotEmpty) 'photoUrl': _avatarUrl,
        'profileCompleted': true,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await user.updateDisplayName(displayName);
      if (_avatarUrl != null && _avatarUrl!.isNotEmpty) {
        await user.updatePhotoURL(_avatarUrl);
      }

      if (!mounted) return;
      context.go('/select-interests');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        elevation: 0,
        leading: AuthBackButton(
          onTap: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: const AppBarTitleWithLogo(child: Text('Setup Profile')),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: GestureDetector(
                    onTap: _uploadingAvatar ? null : _pickAndUploadAvatar,
                    child: Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        CircleAvatar(
                          radius: 48,
                          backgroundColor: palette.surface,
                          backgroundImage:
                              _avatarUrl != null && _avatarUrl!.isNotEmpty
                                  ? NetworkImage(_avatarUrl!)
                                  : null,
                          child: _uploadingAvatar
                              ? const CircularProgressIndicator()
                              : (_avatarUrl == null || _avatarUrl!.isEmpty)
                                  ? Icon(
                                      Icons.person_rounded,
                                      size: 44,
                                      color: palette.textMuted,
                                    )
                                  : null,
                        ),
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: palette.brand,
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _displayNameController,
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Enter your name' : null,
                  decoration: InputDecoration(
                    labelText: 'Display Name',
                    filled: true,
                    fillColor: palette.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _usernameController,
                  validator: (v) {
                    final s = v?.trim() ?? '';
                    if (s.length < 3) return 'At least 3 characters';
                    if (!RegExp(r'^[a-zA-Z0-9_.]+$').hasMatch(s)) {
                      return 'Letters, numbers, _ and . only';
                    }
                    return null;
                  },
                  decoration: InputDecoration(
                    labelText: 'Username',
                    prefixText: '@',
                    filled: true,
                    fillColor: palette.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _bioController,
                  maxLines: 3,
                  maxLength: 150,
                  decoration: InputDecoration(
                    labelText: 'Bio',
                    hintText: 'Tell people what you share on Postgram...',
                    filled: true,
                    fillColor: palette.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: TextStyle(color: palette.negative)),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    onPressed: _saving || _uploadingAvatar ? null : _saveProfile,
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Save & Continue'),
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
