import 'dart:io';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:postgram/core/widgets/custom_button.dart';
import 'package:postgram/core/widgets/custom_text_field.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/groups/repositories/group_repository.dart';

class CreateGroupScreen extends ConsumerStatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  ConsumerState<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends ConsumerState<CreateGroupScreen> {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  File? _groupPhoto;
  bool _isLoading = false;
  String _privacy = 'Public';
  String _category = 'General';
  bool _memberApproval = false;

  static const _categories = [
    'General',
    'Creative',
    'Gaming',
    'Travel',
    'Technology',
    'Music',
    'Fitness & Wellness',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked != null && mounted) {
      if (rejectOversizedMedia(
        context,
        picked,
        maxBytes: MediaSizeLimits.avatarMaxImageBytes,
        mediaLabel: 'group photo',
      )) {
        return;
      }
      setState(() => _groupPhoto = File(picked.path));
    }
  }

  void _createGroup() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;

    setState(() => _isLoading = true);

    try {
      await ref.read(groupRepositoryProvider).createGroup(
            name: name,
            description: _descController.text.trim(),
            ownerUid: user.uid,
            initialMemberUids: [user.uid],
            groupPhoto: _groupPhoto,
            privacy: _privacy,
            category: _category,
            memberApproval: _memberApproval,
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Group created successfully!')),
        );
        context.go('/groups');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to create group: $e'),
            backgroundColor: Colors.red,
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
      appBar: AppBar(title: const AppBarTitleWithLogo(child: Text('Create New Group'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            GestureDetector(
              onTap: _pickPhoto,
              child: CircleAvatar(
                radius: 45,
                backgroundColor: context.palette.skeleton,
                backgroundImage:
                    _groupPhoto != null ? FileImage(_groupPhoto!) : null,
                child: _groupPhoto == null
                    ? Icon(
                        Icons.camera_alt,
                        size: 32,
                        color: context.palette.textMuted,
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 24),
            CustomTextField(
              controller: _nameController,
              hintText: 'Group Name',
              prefixIcon: Icons.group_outlined,
            ),
            const SizedBox(height: 16),
            CustomTextField(
              controller: _descController,
              hintText: 'Group Description',
              prefixIcon: Icons.description_outlined,
              maxLines: 3,
            ),
            const SizedBox(height: 24),
            _LabeledChoice(
              label: 'Privacy',
              value: _privacy,
              options: const ['Public', 'Private'],
              onChanged: (v) => setState(() => _privacy = v),
            ),
            const SizedBox(height: 16),
            _LabeledChoice(
              label: 'Category',
              value: _category,
              options: _categories,
              onChanged: (v) => setState(() => _category = v),
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              value: _memberApproval,
              onChanged: (v) => setState(() => _memberApproval = v),
              title: const Text('Require admin approval to join'),
              subtitle: Text(
                _privacy == 'Private'
                    ? 'Invitations only — approval still applies to invite links'
                    : 'New join requests need an admin to approve',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 32),
            CustomButton(
              text: 'Create Group',
              isLoading: _isLoading,
              onPressed: _createGroup,
            ),
          ],
        ),
      ),
    );
  }
}

/// A labelled horizontal chip selector used for privacy / category on create.
class _LabeledChoice extends StatelessWidget {
  final String label;
  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;

  const _LabeledChoice({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in options)
              ChoiceChip(
                label: Text(o),
                selected: value == o,
                onSelected: (_) => onChanged(o),
              ),
          ],
        ),
      ],
    );
  }
}
