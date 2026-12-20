import 'dart:io';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/custom_button.dart';
import 'package:postgram/core/widgets/custom_text_field.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/communities/repositories/community_repository.dart';

class CreateCommunityScreen extends ConsumerStatefulWidget {
  const CreateCommunityScreen({super.key});

  @override
  ConsumerState<CreateCommunityScreen> createState() =>
      _CreateCommunityScreenState();
}

class _CreateCommunityScreenState extends ConsumerState<CreateCommunityScreen> {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _topicsController = TextEditingController();
  bool _isPrivate = false;
  File? _bannerFile;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _topicsController.dispose();
    super.dispose();
  }

  Future<void> _pickBanner() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked != null && mounted) {
      if (rejectOversizedMedia(
        context,
        picked,
        maxBytes: MediaSizeLimits.avatarMaxImageBytes,
        mediaLabel: 'banner photo',
      )) {
        return;
      }
      setState(() => _bannerFile = File(picked.path));
    }
  }

  void _createCommunity() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;

    setState(() => _isLoading = true);

    try {
      final topics = _topicsController.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      await ref.read(communityRepositoryProvider).createCommunity(
            name: name,
            description: _descController.text.trim(),
            ownerUid: user.uid,
            topics: topics.isEmpty ? ['General'] : topics,
            isPrivate: _isPrivate,
            bannerFile: _bannerFile,
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Community created successfully!')),
        );
        context.go('/communities');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to create community: $e'),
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
    return Scaffold(
      appBar: AppBar(
          title: const AppBarTitleWithLogo(child: Text('Create Community'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            GestureDetector(
              onTap: _pickBanner,
              child: Container(
                height: 120,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: context.palette.elevated,
                  borderRadius: BorderRadius.circular(16),
                  image: _bannerFile != null
                      ? DecorationImage(
                          image: FileImage(_bannerFile!),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: _bannerFile == null
                    ? Center(
                        child: Icon(
                          Icons.add_photo_alternate,
                          size: 40,
                          color: context.palette.textSecondary,
                        ),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 24),
            CustomTextField(
              controller: _nameController,
              hintText: 'Community Name',
              prefixIcon: Icons.hub,
            ),
            const SizedBox(height: 16),
            CustomTextField(
              controller: _descController,
              hintText: 'Community Description',
              prefixIcon: Icons.description_outlined,
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            CustomTextField(
              controller: _topicsController,
              hintText: 'Topics (comma separated, e.g. Flutter, AI, WebRTC)',
              prefixIcon: Icons.tag,
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              title: const Text('Private Community'),
              subtitle: const Text(
                'Members require approval or invitation to join',
              ),
              value: _isPrivate,
              onChanged: (val) => setState(() => _isPrivate = val),
            ),
            const SizedBox(height: 24),
            CustomButton(
              text: 'Create Community',
              isLoading: _isLoading,
              onPressed: _createCommunity,
            ),
          ],
        ),
      ),
    );
  }
}
