import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/groups/repositories/group_repository.dart';
import 'package:postgram/shared/models/group_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Group Settings + Edit Information + Group Permissions — matching
/// UIUX `x (24).png`, `x (49).png`.
class GroupSettingsScreen extends ConsumerStatefulWidget {
  final String groupId;

  const GroupSettingsScreen({super.key, required this.groupId});

  @override
  ConsumerState<GroupSettingsScreen> createState() =>
      _GroupSettingsScreenState();
}

class _GroupSettingsScreenState extends ConsumerState<GroupSettingsScreen> {
  @override
  Widget build(BuildContext context) {
    const purplePrimary = Color(0xFF6D28D9);
    final groupAsync = ref.watch(_groupStreamProvider(widget.groupId));
    final pinnedCount = ref.watch(_pinnedCountProvider(widget.groupId)).valueOrNull;

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new,
              color: context.palette.textPrimary, size: 20),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/groups'),
        ),
        title: AppBarTitleWithLogo(child: Text(
          'Group Settings',
          style: TextStyle(
            color: context.palette.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        )),
        actions: [
          TextButton(
            onPressed: () => context.pop(),
            child: const Text('Save',
                style: TextStyle(
                    color: purplePrimary, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: groupAsync.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: purplePrimary)),
        error: (e, _) => const _SettingsError(),
        data: (group) {
          if (group == null) return const _SettingsError();
          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            children: [
              // Group identity card + Edit Information
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.palette.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: context.palette.border),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundImage: group.photoUrl != null
                          ? NetworkImage(group.photoUrl!)
                          : null,
                      child: group.photoUrl == null
                          ? const Icon(Icons.group, size: 22)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(group.name,
                              style: TextStyle(
                                  color: context.palette.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold)),
                          const SizedBox(height: 2),
                          Text(
                            group.description ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: context.palette.textSecondary, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => context.push(
                          '/groups/${widget.groupId}/edit-info',
                          extra: group),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: context.palette.brandSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.edit_outlined,
                                size: 13, color: purplePrimary),
                            SizedBox(width: 4),
                            Text('Edit Information',
                                style: TextStyle(
                                    color: purplePrimary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // GENERAL SETTINGS
              const _SectionLabel('GENERAL SETTINGS'),
              _SettingsTile(
                icon: Icons.drive_file_rename_outline,
                title: 'Group Name',
                subtitle: group.name,
                onTap: () => context.push(
                    '/groups/${widget.groupId}/edit-info',
                    extra: group),
              ),
              _SettingsTile(
                icon: Icons.description_outlined,
                title: 'Group Description',
                subtitle: group.description ?? 'Add a description',
                onTap: () => context.push(
                    '/groups/${widget.groupId}/edit-info',
                    extra: group),
              ),
              _SettingsTile(
                icon: Icons.category_outlined,
                title: 'Group Category',
                subtitle: group.category,
                onTap: () => _pickCategory(group.category),
              ),
              _SettingsTile(
                icon: Icons.lock_outline,
                title: 'Group Privacy',
                subtitle: group.privacy == 'Private'
                    ? 'Private · Only members can see group posts'
                    : 'Public · Anyone can see group posts',
                onTap: () => _pickPrivacy(group.privacy),
              ),
              _SettingsTile(
                icon: Icons.visibility_outlined,
                title: 'Group Visibility',
                subtitle: group.visibility == 'Hidden'
                    ? 'Hidden · Only accessible via invite link'
                    : 'Visible · Appears in search and recommendations',
                onTap: () => _pickVisibility(group.visibility),
              ),
              const SizedBox(height: 16),

              // MEMBERSHIP SETTINGS
              const _SectionLabel('MEMBERSHIP SETTINGS'),
              _SettingsTile(
                icon: Icons.person_add_alt,
                title: 'Invite Permissions',
                subtitle: (group.permissions['inviteNewMembers'] as bool?) ?? true
                    ? 'Members can invite new people'
                    : 'Only admins can invite',
                onTap: () => context
                    .push('/groups/${widget.groupId}/permissions'),
              ),
              _SettingsTile(
                icon: Icons.admin_panel_settings_outlined,
                title: 'Member Permissions',
                subtitle: 'Manage what members can do',
                onTap: () => context
                    .push('/groups/${widget.groupId}/permissions'),
              ),
              _SettingsTile(
                icon: Icons.person_add_alt_1,
                title: 'Invite Members',
                subtitle: 'Send join invitations to your friends',
                onTap: () => context
                    .push('/groups/${widget.groupId}/invite-members'),
              ),
              _SettingsTile(
                icon: Icons.how_to_reg_outlined,
                title: 'Join Requests',
                subtitle: 'Approve or reject requests to join',
                onTap: () => context
                    .push('/groups/${widget.groupId}/join-requests'),
              ),
              _SettingsTile(
                icon: Icons.link,
                title: 'Invite Link',
                subtitle: (group.inviteLink ?? '').isNotEmpty
                    ? 'Active invite link'
                    : 'Invite link disabled',
                onTap: () => context
                    .push('/groups/${widget.groupId}/invite'),
              ),
              _SettingsTile(
                icon: Icons.notifications_none,
                title: 'New Member Notifications',
                subtitle: group.notifyNewMembers
                    ? 'On · Notify members when someone joins'
                    : 'Off · Silent joins',
                onTap: () => _toggleNotifyNewMembers(!group.notifyNewMembers),
              ),
              const SizedBox(height: 16),

              // CHAT SETTINGS
              const _SectionLabel('CHAT SETTINGS'),
              _SettingsTile(
                icon: Icons.chat_bubble_outline,
                title: 'Message Permissions',
                subtitle: (group.permissions['sendMessages'] as bool?) ?? true
                    ? 'Everyone can send messages'
                    : 'Restricted',
                onTap: () => context
                    .push('/groups/${widget.groupId}/permissions'),
              ),
              _SettingsTile(
                icon: Icons.perm_media_outlined,
                title: 'Media Sharing',
                subtitle: (group.permissions['shareMedia'] as bool?) ?? true
                    ? 'Allowed · Photos, videos and files'
                    : 'Disabled for members',
                onTap: () => context
                    .push('/groups/${widget.groupId}/permissions'),
              ),
              _SettingsTile(
                icon: Icons.push_pin_outlined,
                title: 'Pinned Messages',
                subtitle: pinnedCount == null
                    ? 'View pinned messages'
                    : '$pinnedCount ${pinnedCount == 1 ? 'message' : 'messages'} pinned',
                onTap: () => context.push('/groups/${widget.groupId}/pinned'),
              ),
              _SettingsTile(
                icon: Icons.mic_none,
                title: 'Voice Chat',
                subtitle: 'Group voice chat for members',
                onTap: () => context.push('/groups/${widget.groupId}/call'),
              ),
              const SizedBox(height: 16),

              // ADMINISTRATION
              const _SectionLabel('ADMINISTRATION'),
              _SettingsTile(
                icon: Icons.manage_accounts_outlined,
                title: 'Administrators',
                subtitle: '${group.adminUids.length} administrators',
                onTap: () => context
                    .push('/groups/${widget.groupId}/administrators'),
              ),
              _SettingsTile(
                icon: Icons.group_outlined,
                title: 'Members',
                subtitle: '${group.memberUids.length} members',
                onTap: () =>
                    context.push('/groups/${widget.groupId}/members'),
              ),
              _SettingsTile(
                icon: Icons.vpn_key_outlined,
                title: 'Group Permissions',
                subtitle: 'Manage what members can do',
                onTap: () => context
                    .push('/groups/${widget.groupId}/permissions'),
              ),
              const SizedBox(height: 16),

              // DANGER ZONE
              const _SectionLabel('DANGER ZONE'),
              _DangerTile(
                icon: Icons.logout,
                title: 'Leave Group',
                subtitle: 'You will no longer be a member of the group',
                color: const Color(0xFFDC2626),
                onTap: () =>
                    context.push('/groups/${widget.groupId}/leave'),
              ),
              _DangerTile(
                icon: Icons.delete_outline,
                title: 'Delete Group',
                subtitle: 'Permanently delete this group and all content',
                color: const Color(0xFFDC2626),
                onTap: () => _confirmDelete(group),
              ),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }

  Future<void> _updateSetting(
    Future<void> Function() action,
    String successMessage,
  ) async {
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(successMessage)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update setting. Please try again.')),
      );
    }
  }

  Future<void> _toggleNotifyNewMembers(bool next) async {
    await _updateSetting(
      () => ref.read(groupRepositoryProvider).updateGroupInfo(
            groupId: widget.groupId,
            notifyNewMembers: next,
          ),
      next
          ? 'New member notifications enabled'
          : 'New member notifications disabled',
    );
  }

  void _pickCategory(String current) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final c in [
              'General',
              'Creative',
              'Gaming',
              'Travel',
              'Technology',
              'Music',
              'Fitness & Wellness',
            ])
              ListTile(
                leading: const Icon(Icons.category_outlined,
                    color: Color(0xFF6D28D9)),
                title: Text(c),
                trailing: c == current
                    ? const Icon(Icons.check, color: Color(0xFF6D28D9))
                    : null,
                onTap: () {
                  Navigator.pop(ctx);
                  _updateSetting(
                    () => ref.read(groupRepositoryProvider).updateGroupInfo(
                          groupId: widget.groupId,
                          category: c,
                        ),
                    'Category updated to $c',
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  void _pickPrivacy(String current) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.public, color: Color(0xFF6D28D9)),
              title: const Text('Public'),
              subtitle: const Text('Anyone can see group posts'),
              trailing: current == 'Public'
                  ? const Icon(Icons.check, color: Color(0xFF6D28D9))
                  : null,
              onTap: () {
                Navigator.pop(ctx);
                _updateSetting(
                  () => ref.read(groupRepositoryProvider).updateGroupInfo(
                        groupId: widget.groupId,
                        privacy: 'Public',
                      ),
                  'Group privacy set to Public',
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.lock_outline,
                  color: Color(0xFF6D28D9)),
              title: const Text('Private'),
              subtitle: const Text('Only members can see group posts'),
              trailing: current == 'Private'
                  ? const Icon(Icons.check, color: Color(0xFF6D28D9))
                  : null,
              onTap: () {
                Navigator.pop(ctx);
                _updateSetting(
                  () => ref.read(groupRepositoryProvider).updateGroupInfo(
                        groupId: widget.groupId,
                        privacy: 'Private',
                      ),
                  'Group privacy set to Private',
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _pickVisibility(String current) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.visibility_outlined,
                  color: Color(0xFF6D28D9)),
              title: const Text('Visible'),
              subtitle: const Text('Appears in search and recommendations'),
              trailing: current == 'Visible'
                  ? const Icon(Icons.check, color: Color(0xFF6D28D9))
                  : null,
              onTap: () {
                Navigator.pop(ctx);
                _updateSetting(
                  () => ref.read(groupRepositoryProvider).updateGroupInfo(
                        groupId: widget.groupId,
                        visibility: 'Visible',
                      ),
                  'Group visibility set to Visible',
                );
              },
            ),
            ListTile(
              leading:
                  const Icon(Icons.visibility_off, color: Color(0xFF6D28D9)),
              title: const Text('Hidden'),
              subtitle: const Text('Only accessible via invite link'),
              trailing: current == 'Hidden'
                  ? const Icon(Icons.check, color: Color(0xFF6D28D9))
                  : null,
              onTap: () {
                Navigator.pop(ctx);
                _updateSetting(
                  () => ref.read(groupRepositoryProvider).updateGroupInfo(
                        groupId: widget.groupId,
                        visibility: 'Hidden',
                      ),
                  'Group visibility set to Hidden',
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(GroupModel group) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Group?'),
        content: Text(
            'This permanently deletes "${group.name}" and all of its content. This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await ref
                    .read(groupRepositoryProvider)
                    .deleteGroup(widget.groupId);
                if (!mounted) return;
                context.go('/groups');
              } catch (_) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Could not delete group.')),
                );
              }
            },
            child: const Text('Delete',
                style: TextStyle(color: Color(0xFFDC2626))),
          ),
        ],
      ),
    );
  }
}

final _pinnedCountProvider =
    StreamProvider.autoDispose.family<int, String>((ref, groupId) {
  return ref
      .watch(groupRepositoryProvider)
      .streamPinnedMessages(groupId)
      .map((list) => list.length);
});

final _groupStreamProvider =
    StreamProvider.autoDispose.family<GroupModel?, String>((ref, groupId) {
  return ref.watch(groupRepositoryProvider).streamGroup(groupId);
});

class _SectionLabel extends StatelessWidget {
  final String label;

  const _SectionLabel(this.label);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF6D28D9),
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.palette.border),
      ),
      child: ListTile(
        onTap: onTap,
        leading:
            Icon(icon, color: const Color(0xFF6D28D9), size: 22),
        title: Text(title,
            style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style:
                TextStyle(color: context.palette.textSecondary, fontSize: 11)),
        trailing: Icon(Icons.chevron_right,
            color: context.palette.textMuted, size: 20),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
    );
  }
}

class _DangerTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _DangerTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: context.palette.negativeSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: color, size: 22),
        title: Text(title,
            style: TextStyle(
                color: color, fontSize: 13.5, fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: context.palette.textMuted, fontSize: 11)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
    );
  }
}

class _SettingsError extends StatelessWidget {
  const _SettingsError();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.group_off, size: 56, color: context.palette.textMuted),
          const SizedBox(height: 12),
          Text('Could not load group settings',
              style: TextStyle(color: context.palette.textSecondary)),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// EDIT GROUP INFORMATION
// ═════════════════════════════════════════════════════════════════════════════

class EditGroupInformationScreen extends ConsumerStatefulWidget {
  final String groupId;
  final GroupModel? group;

  const EditGroupInformationScreen({
    super.key,
    required this.groupId,
    this.group,
  });

  @override
  ConsumerState<EditGroupInformationScreen> createState() =>
      _EditGroupInformationScreenState();
}

class _EditGroupInformationScreenState
    extends ConsumerState<EditGroupInformationScreen> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  bool _saving = false;
  bool _initialized = false;
  File? _pickedPhoto;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.group?.name ?? '');
    _description =
        TextEditingController(text: widget.group?.description ?? '');
    _initialized = widget.group != null;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null && mounted) {
      if (rejectOversizedMedia(
        context,
        picked,
        maxBytes: MediaSizeLimits.avatarMaxImageBytes,
        mediaLabel: 'group photo',
      )) {
        return;
      }
      setState(() => _pickedPhoto = File(picked.path));
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Group name cannot be empty')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final repo = ref.read(groupRepositoryProvider);
      if (_pickedPhoto != null) {
        await repo.updateGroupPhoto(
          groupId: widget.groupId,
          photo: _pickedPhoto!,
        );
      }
      await repo.updateGroupInfo(
        groupId: widget.groupId,
        name: name,
        description: _description.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Group updated')),
      );
      context.pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update group.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const purplePrimary = Color(0xFF6D28D9);
    final groupAsync = ref.watch(_groupStreamProvider(widget.groupId));
    final liveGroup = groupAsync.valueOrNull ?? widget.group;
    if (!_initialized && liveGroup != null) {
      _initialized = true;
      _name.text = liveGroup.name;
      _description.text = liveGroup.description ?? '';
    }

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new,
              color: context.palette.textPrimary, size: 20),
          onPressed: () => context.pop(),
        ),
        title: AppBarTitleWithLogo(child: Text('Edit Group Information',
            style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.bold))),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save',
                    style: TextStyle(
                        color: purplePrimary,
                        fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: GestureDetector(
              onTap: _saving ? null : _pickPhoto,
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 44,
                    backgroundColor: context.palette.brandSoft,
                    backgroundImage: _pickedPhoto != null
                        ? FileImage(_pickedPhoto!) as ImageProvider
                        : ((liveGroup?.photoUrl ?? '').isNotEmpty
                            ? NetworkImage(liveGroup!.photoUrl!)
                            : null),
                    child: (_pickedPhoto == null &&
                            (liveGroup?.photoUrl ?? '').isEmpty)
                        ? const Icon(Icons.group,
                            size: 40, color: purplePrimary)
                        : null,
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                        color: purplePrimary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.camera_alt,
                          size: 16, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text('Group Name',
              style: TextStyle(
                  color: context.palette.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextField(
            controller: _name,
            decoration: InputDecoration(
              hintText: 'Enter group name',
              filled: true,
              fillColor: context.palette.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: context.palette.border),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Group Description',
              style: TextStyle(
                  color: context.palette.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextField(
            controller: _description,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: 'What is this group about?',
              filled: true,
              fillColor: context.palette.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: context.palette.border),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// GROUP PERMISSIONS — matching UIUX `x (49).png`
// ═════════════════════════════════════════════════════════════════════════════

class GroupPermissionsScreen extends ConsumerStatefulWidget {
  final String groupId;

  const GroupPermissionsScreen({super.key, required this.groupId});

  @override
  ConsumerState<GroupPermissionsScreen> createState() =>
      _GroupPermissionsScreenState();
}

class _GroupPermissionsScreenState
    extends ConsumerState<GroupPermissionsScreen> {
  bool _loadedFromGroup = false;
  bool _saving = false;

  // Member permissions
  bool _sendMessages = true;
  bool _shareMedia = true;
  bool _addReactions = true;
  String _mentionEveryone = 'Everyone';

  // Content permissions
  String _editGroupInfo = 'Admins & Moderators';
  String _pinMessages = 'Admins Only';
  String _shareLinks = 'Admins & Moderators';
  String _createPoll = 'Everyone';

  // Membership permissions
  bool _inviteNewMembers = true;
  bool _approveJoinRequests = true;
  String _addAdministrators = 'Admins Only';

  // Moderation permissions
  String _deleteMessages = 'Admins & Moderators';
  bool _restrictMembers = true;
  String _manageReports = 'Admins Only';

  void _hydrateFromGroup(GroupModel? group) {
    if (_loadedFromGroup || group == null) return;
    _loadedFromGroup = true;
    final p = group.permissions;
    _sendMessages = (p['sendMessages'] as bool?) ?? true;
    _shareMedia = (p['shareMedia'] as bool?) ?? true;
    _addReactions = (p['addReactions'] as bool?) ?? true;
    _mentionEveryone = (p['mentionEveryone'] as String?) ?? 'Everyone';
    _editGroupInfo = (p['editGroupInfo'] as String?) ?? 'Admins & Moderators';
    _pinMessages = (p['pinMessages'] as String?) ?? 'Admins Only';
    _shareLinks = (p['shareLinks'] as String?) ?? 'Admins & Moderators';
    _createPoll = (p['createPoll'] as String?) ?? 'Everyone';
    _inviteNewMembers = (p['inviteNewMembers'] as bool?) ?? true;
    _approveJoinRequests = (p['approveJoinRequests'] as bool?) ?? true;
    _addAdministrators = (p['addAdministrators'] as String?) ?? 'Admins Only';
    _deleteMessages = (p['deleteMessages'] as String?) ?? 'Admins & Moderators';
    _restrictMembers = (p['restrictMembers'] as bool?) ?? true;
    _manageReports = (p['manageReports'] as String?) ?? 'Admins Only';
  }

  Future<void> _savePermissions() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(groupRepositoryProvider).updateGroupPermissions(
        groupId: widget.groupId,
        permissions: {
          'sendMessages': _sendMessages,
          'shareMedia': _shareMedia,
          'addReactions': _addReactions,
          'mentionEveryone': _mentionEveryone,
          'editGroupInfo': _editGroupInfo,
          'pinMessages': _pinMessages,
          'shareLinks': _shareLinks,
          'createPoll': _createPoll,
          'inviteNewMembers': _inviteNewMembers,
          'approveJoinRequests': _approveJoinRequests,
          'addAdministrators': _addAdministrators,
          'deleteMessages': _deleteMessages,
          'restrictMembers': _restrictMembers,
          'manageReports': _manageReports,
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Permissions saved')),
      );
      context.pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save permissions.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const purplePrimary = Color(0xFF6D28D9);
    final groupAsync = ref.watch(_groupStreamProvider(widget.groupId));

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new,
              color: context.palette.textPrimary, size: 20),
          onPressed: () => context.pop(),
        ),
        title: AppBarTitleWithLogo(child: Text('Group Permissions',
            style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold))),
        actions: [
          TextButton(
            onPressed: _saving ? null : _savePermissions,
            child: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save',
                    style: TextStyle(
                        color: purplePrimary, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: groupAsync.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: purplePrimary)),
        error: (e, _) => const _SettingsError(),
        data: (group) {
          _hydrateFromGroup(group);
          return ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          children: [
            // Header card
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.palette.border),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundImage: group?.photoUrl != null
                        ? NetworkImage(group!.photoUrl!)
                        : null,
                    child: group?.photoUrl == null
                        ? const Icon(Icons.group, size: 20)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(group?.name ?? 'Group',
                          style: TextStyle(
                              color: context.palette.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.bold)),
                      Text('${group?.memberUids.length ?? 0} members',
                          style: TextStyle(
                              color: context.palette.textSecondary, fontSize: 11)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Info banner
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.palette.brandSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline,
                      color: purplePrimary, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Permissions control what members can do inside the group. You can customize these settings anytime to keep your community safe, active and well-organized.',
                      style: TextStyle(
                          color: Color(0xFF5B21B6), fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            const _PermSectionLabel('MEMBER PERMISSIONS'),
            _PermSwitch(
                icon: Icons.chat_bubble_outline,
                title: 'Send Messages',
                subtitle: 'Allow members to send messages',
                value: _sendMessages,
                onChanged: (v) => setState(() => _sendMessages = v)),
            _PermSwitch(
                icon: Icons.perm_media_outlined,
                title: 'Share Media',
                subtitle: 'Allow members to share photos, videos, and files',
                value: _shareMedia,
                onChanged: (v) => setState(() => _shareMedia = v)),
            _PermSwitch(
                icon: Icons.emoji_emotions_outlined,
                title: 'Add Reactions',
                subtitle: 'Allow members to react to messages and posts',
                value: _addReactions,
                onChanged: (v) => setState(() => _addReactions = v)),
            _PermDropdown(
                icon: Icons.alternate_email,
                title: 'Mention Everyone',
                subtitle: 'Allow members to @mention others in the group',
                value: _mentionEveryone,
                options: const ['Everyone', 'Admins Only', 'Off'],
                onChanged: (v) => setState(() => _mentionEveryone = v!)),
            const SizedBox(height: 12),

            const _PermSectionLabel('CONTENT PERMISSIONS'),
            _PermDropdown(
                icon: Icons.edit_outlined,
                title: 'Edit Group Information',
                subtitle: 'Allow members to edit the name, description and photo',
                value: _editGroupInfo,
                options: const ['Everyone', 'Admins & Moderators', 'Admins Only'],
                onChanged: (v) => setState(() => _editGroupInfo = v!)),
            _PermDropdown(
                icon: Icons.push_pin_outlined,
                title: 'Pin Messages',
                subtitle: 'Allow members to pin important messages',
                value: _pinMessages,
                options: const ['Everyone', 'Admins & Moderators', 'Admins Only'],
                onChanged: (v) => setState(() => _pinMessages = v!)),
            _PermDropdown(
                icon: Icons.link,
                title: 'Share Group Links',
                subtitle: 'Allow members to share invite and group links',
                value: _shareLinks,
                options: const ['Everyone', 'Admins & Moderators', 'Admins Only'],
                onChanged: (v) => setState(() => _shareLinks = v!)),
            _PermDropdown(
                icon: Icons.poll_outlined,
                title: 'Create Poll',
                subtitle: 'Allow members to create polls in the group',
                value: _createPoll,
                options: const ['Everyone', 'Admins & Moderators', 'Admins Only'],
                onChanged: (v) => setState(() => _createPoll = v!)),
            const SizedBox(height: 12),

            const _PermSectionLabel('MEMBERSHIP PERMISSIONS'),
            _PermSwitch(
                icon: Icons.person_add_alt,
                title: 'Invite New Members',
                subtitle: 'Allow members to invite others to join the group',
                value: _inviteNewMembers,
                onChanged: (v) => setState(() => _inviteNewMembers = v)),
            _PermSwitch(
                icon: Icons.how_to_reg_outlined,
                title: 'Approve Join Requests',
                subtitle: 'Allow members to approve requests to join',
                value: _approveJoinRequests,
                onChanged: (v) => setState(() => _approveJoinRequests = v)),
            _PermDropdown(
                icon: Icons.admin_panel_settings_outlined,
                title: 'Add Administrators',
                subtitle: 'Allow members to add other administrators',
                value: _addAdministrators,
                options: const ['Admins & Moderators', 'Admins Only', 'Owner Only'],
                onChanged: (v) => setState(() => _addAdministrators = v!)),
            const SizedBox(height: 12),

            const _PermSectionLabel('MODERATION PERMISSIONS'),
            _PermDropdown(
                icon: Icons.delete_sweep_outlined,
                title: 'Delete Messages',
                subtitle: 'Allow members to delete their own messages',
                value: _deleteMessages,
                options: const ['Everyone', 'Admins & Moderators', 'Admins Only'],
                onChanged: (v) => setState(() => _deleteMessages = v!)),
            _PermSwitch(
                icon: Icons.block,
                title: 'Restrict Members',
                subtitle: 'Allow members to mute, restrict or ban others',
                value: _restrictMembers,
                onChanged: (v) => setState(() => _restrictMembers = v)),
            _PermDropdown(
                icon: Icons.flag_outlined,
                title: 'Manage Reports',
                subtitle: 'Allow members to handle reported content',
                value: _manageReports,
                options: const ['Admins & Moderators', 'Admins Only', 'Owner Only'],
                onChanged: (v) => setState(() => _manageReports = v!)),
            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : _savePermissions,
                style: ElevatedButton.styleFrom(
                  backgroundColor: purplePrimary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Save Permissions',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 24),
          ],
        );
        },
      ),
    );
  }
}

class _PermSectionLabel extends StatelessWidget {
  final String label;

  const _PermSectionLabel(this.label);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF6D28D9),
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

class _PermSwitch extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _PermSwitch({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.palette.border),
      ),
      child: SwitchListTile(
        value: value,
        onChanged: onChanged,
        activeThumbColor: const Color(0xFF6D28D9),
        secondary: Icon(icon, color: const Color(0xFF6D28D9), size: 22),
        title: Text(title,
            style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle,
            style:
                TextStyle(color: context.palette.textSecondary, fontSize: 11)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      ),
    );
  }
}

class _PermDropdown extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String value;
  final List<String> options;
  final ValueChanged<String?> onChanged;

  const _PermDropdown({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.palette.border),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF6D28D9), size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        color: context.palette.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600)),
                Text(subtitle,
                    style: TextStyle(
                        color: context.palette.textSecondary, fontSize: 11)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          DropdownButton<String>(
            value: value,
            isDense: true,
            underline: const SizedBox.shrink(),
            style: const TextStyle(
                color: Color(0xFF6D28D9),
                fontSize: 11,
                fontWeight: FontWeight.w600),
            items: options
                .map((o) => DropdownMenuItem(
                    value: o,
                    child: Text(o,
                        style: const TextStyle(fontSize: 11))))
                .toList(),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
