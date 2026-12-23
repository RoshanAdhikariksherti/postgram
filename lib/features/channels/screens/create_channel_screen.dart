import 'dart:io';
import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:postgram/core/widgets/custom_button.dart';
import 'package:postgram/core/widgets/custom_text_field.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/channels/repositories/channel_repository.dart';
import 'package:postgram/shared/models/channel_model.dart';

class CreateChannelScreen extends ConsumerStatefulWidget {
  const CreateChannelScreen({super.key});

  @override
  ConsumerState<CreateChannelScreen> createState() =>
      _CreateChannelScreenState();
}

class _CreateChannelScreenState extends ConsumerState<CreateChannelScreen> {
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _descController = TextEditingController();
  bool _isPrivate = false;
  String _category = normalizeChannelCategory(null);
  File? _channelPhoto;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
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
        mediaLabel: 'channel photo',
      )) {
        return;
      }
      setState(() => _channelPhoto = File(picked.path));
    }
  }

  void _createChannel() async {
    final name = _nameController.text.trim();
    final username = _usernameController.text.trim();
    if (name.isEmpty || username.isEmpty) return;

    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;

    setState(() => _isLoading = true);

    try {
      await ref.read(channelRepositoryProvider).createChannel(
            name: name,
            channelUsername: username,
            description: _descController.text.trim(),
            ownerUid: user.uid,
            isPrivate: _isPrivate,
            category: _category,
            channelPhoto: _channelPhoto,
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Channel created successfully!')),
        );
        context.go('/channels');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to create channel: $e'),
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
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.bar,
        title: const AppBarTitleWithLogo(
          child: Text('Create Broadcasting Channel'),
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(DesignTokens.space6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Semantics(
                      button: true,
                      label: 'Choose channel photo',
                      child: InkWell(
                        onTap: _isLoading ? null : _pickPhoto,
                        customBorder: const CircleBorder(),
                        child: CircleAvatar(
                          radius: 45,
                          backgroundColor: p.brandSoft,
                          backgroundImage: _channelPhoto != null
                              ? FileImage(_channelPhoto!)
                              : null,
                          child: _channelPhoto == null
                              ? Icon(Icons.campaign, size: 36, color: p.brand)
                              : null,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: DesignTokens.space6),
                  CustomTextField(
                    controller: _nameController,
                    hintText: 'Channel Name',
                    prefixIcon: Icons.campaign_outlined,
                  ),
                  const SizedBox(height: DesignTokens.space4),
                  CustomTextField(
                    controller: _usernameController,
                    hintText: 'Channel Username',
                    prefixIcon: Icons.alternate_email,
                  ),
                  const SizedBox(height: DesignTokens.space4),
                  CustomTextField(
                    controller: _descController,
                    hintText: 'Channel Description',
                    prefixIcon: Icons.description_outlined,
                    maxLines: 3,
                  ),
                  const SizedBox(height: DesignTokens.space4),
                  DropdownButtonFormField<String>(
                    key: ValueKey('category-$_isLoading'),
                    initialValue: _category,
                    isExpanded: true,
                    dropdownColor: p.elevated,
                    style: TextStyle(color: p.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'Channel Category',
                      labelStyle: TextStyle(color: p.textSecondary),
                      prefixIcon:
                          Icon(Icons.category_outlined, color: p.textSecondary),
                      filled: true,
                      fillColor: p.card,
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(DesignTokens.radiusMd),
                        borderSide: BorderSide(color: p.border),
                      ),
                    ),
                    items: channelCategoryOptions
                        .map((category) => DropdownMenuItem(
                              value: category,
                              child: Text(
                                category,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .toList(),
                    onChanged: _isLoading
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => _category = value);
                            }
                          },
                  ),
                  const SizedBox(height: DesignTokens.space4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Private Channel',
                      style: TextStyle(color: p.textPrimary),
                    ),
                    subtitle: Text(
                      'Only invited subscribers can access channel announcements',
                      style: TextStyle(color: p.textSecondary),
                    ),
                    activeThumbColor: p.brand,
                    value: _isPrivate,
                    onChanged: _isLoading
                        ? null
                        : (val) => setState(() => _isPrivate = val),
                  ),
                  const SizedBox(height: DesignTokens.space6),
                  CustomButton(
                    text: 'Create Channel',
                    isLoading: _isLoading,
                    onPressed: _createChannel,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
