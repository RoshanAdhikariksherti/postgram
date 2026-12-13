import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/features/channels/repositories/channel_repository.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/shared/models/channel_model.dart';

/// ============================================================================
/// CHANNEL SETTINGS SUITE
/// ============================================================================
///
/// - [ChannelSettingsHubScreen]        — UIUX "Channel Settings" reference.
/// - [EditChannelInformationScreen]    — UIUX "Edit Channel Information".
/// - [ChannelNotificationSettingsScreen] — UIUX "Channel Notification Settings".
/// - [ChannelRulesScreen]              — UIUX "Channel Rules".
/// - [ChannelInviteLinkScreen]         — UIUX "Channel Invite Link".
/// - [InviteToChannelScreen]           — UIUX "Invite to Channel".
/// ============================================================================

class ChannelSettingsHubScreen extends ConsumerWidget {
  const ChannelSettingsHubScreen({super.key, this.channelId});

  final String? channelId;

  String get _id => channelId ?? 'wandermore';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Pk.page(context: context, title: 'Channel Settings', children: [
      StreamBuilder(
        stream: ref.watch(channelRepositoryProvider).streamChannel(_id),
        builder: (context, snapshot) {
          final channel = snapshot.data;
          return PkCard(
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                      shape: BoxShape.circle, gradient: Pk.brandGradient),
                  child: const Center(
                      child: Icon(Icons.landscape_rounded,
                          color: Colors.white, size: 22)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                                channel?.name ??
                                    (snapshot.hasError
                                        ? 'Channel unavailable'
                                        : 'Loading channel…'),
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color:
                                        Theme.of(context).colorScheme.onSurface,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800)),
                          ),
                          const SizedBox(width: 4),
                          if (channel != null) const VerifiedSeal(size: 14),
                        ],
                      ),
                      Text(
                          channel == null
                              ? ''
                              : '@${channel.channelUsername} • ${channel.subscribersCount} subscribers • ${channel.isPrivate ? 'Private' : 'Public'} channel',
                          style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              fontSize: 10.5)),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
      const SectionLabel('Channel Information'),
      NavRow(
        icon: Icons.edit_note_rounded,
        title: 'Edit Channel Details',
        subtitle: 'Update name, description, category and cover photo.',
        onTap: () => context.push('/channel/$_id/edit'),
      ),
      const SizedBox(height: 8),
      NavRow(
        icon: Icons.link_rounded,
        title: 'Channel Link',
        subtitle: 'Manage your channel link and share it with others.',
        onTap: () => context.push('/channel/$_id/invite-link'),
      ),
      const SizedBox(height: 8),
      NavRow(
        icon: Icons.rule_rounded,
        title: 'Channel Rules',
        subtitle: 'Set the rules members should follow.',
        onTap: () => context.push('/channel/$_id/rules'),
      ),
      const SizedBox(height: 8),
      NavRow(
        icon: Icons.push_pin_outlined,
        title: 'Pinned Posts',
        subtitle: 'View and manage pinned channel posts.',
        onTap: () => context.push('/channel/$_id/pinned'),
      ),
      const SectionLabel('Privacy'),
      NavRow(
        icon: Icons.lock_rounded,
        title: 'Privacy Settings',
        subtitle: 'Control who can view, join and interact with your channel.',
        onTap: () => context.push('/settings/privacy'),
      ),
      const SizedBox(height: 8),
      NavRow(
        icon: Icons.visibility_off_rounded,
        title: 'Hidden Members',
        subtitle: 'Manage members who are hidden from the public list.',
        onTap: () => context.push('/channel/$_id/members'),
      ),
      const SectionLabel('Permissions'),
      NavRow(
        icon: Icons.admin_panel_settings_rounded,
        title: 'Member Permissions',
        subtitle: 'Set what members can do in your channel.',
        onTap: () => context.push('/channel/$_id/permissions'),
      ),
      const SizedBox(height: 8),
      NavRow(
        icon: Icons.person_add_alt_rounded,
        title: 'Invite Permissions',
        subtitle: 'Control who can invite new members.',
        onTap: () => context.push('/channel/$_id/permissions'),
      ),
      const SectionLabel('Notifications'),
      NavRow(
        icon: Icons.notifications_rounded,
        title: 'Channel Notifications',
        subtitle: 'Manage alerts for new posts, mentions and activity.',
        onTap: () => context.push('/channel/$_id/notifications'),
      ),
      const SizedBox(height: 8),
      NavRow(
        icon: Icons.alternate_email_rounded,
        title: 'Mentions & Replies',
        subtitle: 'Choose how you want to be notified.',
        onTap: () => context.push('/channel/$_id/notifications'),
      ),
      const SectionLabel('Administrators'),
      NavRow(
        icon: Icons.supervisor_account_rounded,
        title: 'Channel Administrators',
        subtitle: 'View and manage admin roles.',
        onTap: () => context.push('/channel/$_id/administrators'),
      ),
      const SizedBox(height: 8),
      NavRow(
        icon: Icons.gpp_maybe_rounded,
        title: 'Moderators',
        subtitle: 'Manage moderators and their permissions.',
        onTap: () => context.push('/channel/$_id/roles'),
      ),
      const SectionLabel('Moderation'),
      NavRow(
        icon: Icons.flag_rounded,
        title: 'Content Moderation',
        subtitle: 'Review and manage reported content.',
        onTap: () => context.push('/channel/$_id/moderation'),
      ),
      const SizedBox(height: 8),
      NavRow(
        icon: Icons.block_rounded,
        title: 'Blocked Users',
        subtitle: 'Manage blocked members and accounts.',
        onTap: () => context.push('/channel/$_id/banned'),
      ),
      const SizedBox(height: 8),
      NavRow(
        icon: Icons.volume_off_rounded,
        title: 'Muted Members',
        subtitle: 'Members who can’t send messages in this channel.',
        onTap: () => context.push('/channel/$_id/muted'),
      ),
      const SectionLabel('Invitations'),
      NavRow(
        icon: Icons.qr_code_rounded,
        title: 'Invite Links',
        subtitle: 'Create and manage invite links for your channel.',
        onTap: () => context.push('/channel/$_id/invite-link'),
      ),
      const SizedBox(height: 8),
      NavRow(
        icon: Icons.mark_email_unread_rounded,
        title: 'Pending Invites',
        subtitle: 'View and manage pending invitations.',
        onTap: () => context.push('/channel/$_id/invite'),
      ),
      const SectionLabel('Advanced Settings'),
      NavRow(
        icon: Icons.extension_rounded,
        title: 'Channel Features',
        subtitle: 'Manage advanced features and integrations.',
        onTap: () => context.push('/channel/$_id/analytics'),
      ),
      const SizedBox(height: 8),
      NavRow(
        icon: Icons.download_rounded,
        title: 'Data & Export',
        subtitle: 'Download your channel data or export content.',
        onTap: () => _snack(context, 'Preparing your channel data export…'),
      ),
      const SizedBox(height: 8),
      NavRow(
        icon: Icons.delete_forever_rounded,
        iconColor: context.palette.negative,
        title: 'Delete Channel',
        subtitle: 'Permanently delete this channel and all its content.',
        onTap: () => _confirmDelete(context),
      ),
      const SizedBox(height: 8),
      NavRow(
        icon: Icons.schedule_rounded,
        title: 'Scheduled Posts',
        subtitle: 'Manage scheduled channel posts.',
        onTap: () => context.push('/channel/$_id/scheduled'),
      ),
    ]);
  }

  void _confirmDelete(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.palette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Delete this channel?',
            style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w800)),
        content: Text(
          'All posts, members and content will be permanently removed. This action cannot be undone.',
          style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
              height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _snack(context, 'Channel deletion requires owner verification');
            },
            child: Text('Delete Channel',
                style: TextStyle(color: context.palette.negative, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

/// Edit Channel Information — name, username w/ availability, description,
/// category, website, visibility and cover change.
class EditChannelInformationScreen extends ConsumerStatefulWidget {
  const EditChannelInformationScreen({super.key, required this.channelId});

  final String channelId;

  @override
  ConsumerState<EditChannelInformationScreen> createState() =>
      _EditChannelInformationScreenState();
}

class _EditChannelInformationScreenState
    extends ConsumerState<EditChannelInformationScreen> {
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _websiteController = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String _visibility = 'Public';
  String _category = 'Travel';

  @override
  void initState() {
    super.initState();
    _loadChannel();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _descriptionController.dispose();
    _websiteController.dispose();
    super.dispose();
  }

  Future<void> _loadChannel() async {
    try {
      final channel =
          await ref.read(channelRepositoryProvider).getChannel(widget.channelId);
      if (channel != null && mounted) {
        _nameController.text = channel.name;
        _usernameController.text = channel.channelUsername;
        _descriptionController.text = channel.description ?? '';
        _websiteController.text = channel.website ?? '';
        _category = normalizeChannelCategory(channel.category);
        _visibility = channel.isPrivate ? 'Private' : 'Public';
      }
    } catch (_) {
      if (mounted) _snack(context, 'Could not load channel details');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveChannel() async {
    if (_saving || widget.channelId.isEmpty) return;
    if (_nameController.text.trim().isEmpty ||
        _usernameController.text.trim().isEmpty) {
      _snack(context, 'Channel name and username are required');
      return;
    }
    final username =
        _usernameController.text.trim().replaceFirst('@', '').toLowerCase();
    if (!RegExp(r'^[a-z0-9_.]{3,32}$').hasMatch(username)) {
      _snack(context,
          'Use 3–32 lowercase letters, numbers, dots or underscores for the username');
      return;
    }
    setState(() => _saving = true);
    try {
      final repository = ref.read(channelRepositoryProvider);
      final available = await repository.isUsernameAvailable(
        username,
        excludingChannelId: widget.channelId,
      );
      if (!available) {
        if (mounted) _snack(context, 'That channel username is already taken');
        return;
      }
      await repository.updateChannelDetails(
        channelId: widget.channelId,
        name: _nameController.text,
        channelUsername: _usernameController.text,
        description: _descriptionController.text,
        isPrivate: _visibility == 'Private',
        category: _category,
        website: _websiteController.text,
      );
      if (!mounted) return;
      _snack(context, 'Channel details saved');
      context.pop();
    } catch (_) {
      if (mounted) {
        _snack(context, 'Could not save channel details. Check admin access.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Pk
        .page(context: context, title: 'Edit Channel Information', actions: [
      TextButton(
        onPressed: _saving ? null : _saveChannel,
        child: Text(_saving ? 'Saving…' : 'Save Changes',
            style:
                TextStyle(color: context.palette.brand, fontWeight: FontWeight.w700)),
      ),
    ], children: [
      if (_loading) const LinearProgressIndicator(minHeight: 2),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 110,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [context.palette.brand, context.palette.link],
                ),
              ),
              child: Center(
                child: TextButton.icon(
                  onPressed: () => _snack(
                      context, 'Channel cover editing is not available yet'),
                  style: TextButton.styleFrom(
                      foregroundColor: context.palette.onMedia,
                      backgroundColor: context.palette.scrim),
                  icon: const Icon(Icons.photo_camera_rounded, size: 18),
                  label: const Text('Change Cover'),
                ),
              ),
            ),
          ],
        ),
      ),
      const SectionLabel('Channel Name'),
      _FieldCard(
        controller: _nameController,
        hint: 'This is your channel’s display name.',
        maxLength: 50,
      ),
      const SectionLabel('Username'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: context.palette.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: TextField(
                controller: _usernameController,
                maxLength: 32,
                textCapitalization: TextCapitalization.none,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  prefixText: '@',
                  prefixStyle: TextStyle(
                      color: context.palette.textPrimary,
                      fontSize: 13.5),
                  hintText: 'your_channel',
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Icon(Icons.info_outline_rounded,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant
                      ,
                  size: 15),
              const SizedBox(width: 5),
              Expanded(
                child: Text('Availability is checked when you save.',
                    style: TextStyle(
                        color: context.palette.textSecondary,
                        fontSize: 11)),
              ),
              Text('${_usernameController.text.length}/32',
                  style: TextStyle(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurfaceVariant
                          ,
                      fontSize: 10.5)),
            ]),
            const SizedBox(height: 6),
            Text(
                'This is your unique channel link: postgram.com/@${_usernameController.text.trim().isEmpty ? 'your_channel' : _usernameController.text.trim().replaceFirst('@', '')}',
                style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 11)),
          ],
        ),
      ),
      const SectionLabel('Description'),
      _FieldCard(
        controller: _descriptionController,
        hint: 'Tell people what your channel is about.',
        maxLength: 500,
        maxLines: 4,
      ),
      const SectionLabel('Category'),
      PkCard(
        child: DropdownButtonFormField<String>(
          key: ValueKey('category-$_loading'),
          initialValue: _category,
          decoration: const InputDecoration(
            labelText: 'Channel category',
            prefixIcon: Icon(Icons.category_rounded),
            border: InputBorder.none,
          ),
          items: channelCategoryOptions
              .map((category) => DropdownMenuItem(
                    value: category,
                    child: Text(category),
                  ))
              .toList(),
          onChanged: _loading || _saving
              ? null
              : (value) {
                  if (value != null) setState(() => _category = value);
                },
        ),
      ),
      const SectionLabel('Website'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: context.palette.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: TextField(
                controller: _websiteController,
                maxLength: 100,
                decoration: const InputDecoration(
                  hintText: 'https://yourwebsite.com',
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(vertical: 13),
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text('Include https:// for your website link.',
                      style: TextStyle(
                          color: context.palette.textSecondary,
                          fontSize: 11)),
                ),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _websiteController,
                  builder: (context, value, _) => Text(
                    '${value.text.length}/100',
                    style: TextStyle(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurfaceVariant
                            ,
                        fontSize: 10.5),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      const SectionLabel('Channel Visibility'),
      PkCard(
        child: Column(
          children: [
            _visTile('Public', 'Anyone can find and join your channel.'),
            const Divider(height: 1),
            _visTile('Private', 'Only invited members can join your channel.'),
          ],
        ),
      ),
      const SizedBox(height: 16),
      PrimaryButton(
        label: 'Save Changes',
        icon: Icons.check_rounded,
        onPressed: _saving ? null : _saveChannel,
      ),
    ]);
  }

  Widget _visTile(String value, String subtitle) {
    final sel = _visibility == value;
    return GestureDetector(
      onTap: () => setState(() => _visibility = value),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(
              sel
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: sel
                  ? context.palette.brand
                  : Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant
                      ,
              size: 21,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value,
                      style: TextStyle(
                          color: context.palette.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700)),
                  Text(subtitle,
                      style: TextStyle(
                          color: context.palette.textSecondary,
                          fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldCard extends StatelessWidget {
  const _FieldCard({
    required this.controller,
    required this.hint,
    this.maxLength = 50,
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final String hint;
  final int maxLength;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return PkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: context.palette.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: TextFormField(
              controller: controller,
              maxLines: maxLines,
              maxLength: maxLength,
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 13),
                counterText: '',
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(hint,
                    style: TextStyle(
                        color: context.palette.textSecondary,
                        fontSize: 11)),
              ),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) => Text(
                  '${value.text.length}/$maxLength',
                  style: TextStyle(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurfaceVariant
                          ,
                      fontSize: 10.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Channel Notification Settings — per-event mute + frequency controls.
class ChannelNotificationSettingsScreen extends StatefulWidget {
  const ChannelNotificationSettingsScreen({super.key});

  @override
  State<ChannelNotificationSettingsScreen> createState() =>
      _ChannelNotificationSettingsScreenState();
}

class _ChannelNotificationSettingsScreenState
    extends State<ChannelNotificationSettingsScreen> {
  final Map<String, bool> _muted = {
    'All Posts': false,
    'Important Announcements': false,
    'Mentions': false,
    'Replies': false,
    'Live Events': false,
    'New Media': false,
  };

  static const _events = [
    ('All Posts', 'Get notified about all new posts from this channel.'),
    (
      'Important Announcements',
      'Get notified about important updates and key announcements from this channel.'
    ),
    ('Mentions', 'Get notified when someone mentions you in this channel.'),
    ('Replies', 'Get notified about replies to your messages in this channel.'),
    (
      'Live Events',
      'Get notified when this channel goes live or starts a live event.'
    ),
    (
      'New Media',
      'Get notified when new photos, videos or files are posted in this channel.'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Pk.page(context: context, title: 'Channel Notifications', children: [
      PkCard(
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: const BoxDecoration(
                  shape: BoxShape.circle, gradient: Pk.brandGradient),
              child: const Center(
                  child: Icon(Icons.landscape_rounded,
                      color: Colors.white, size: 21)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text('Tech Horizons',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontSize: 14,
                                fontWeight: FontWeight.w800)),
                      ),
                      const SizedBox(width: 4),
                      const VerifiedSeal(size: 13),
                    ],
                  ),
                  Text('1.2M members',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 10.5)),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      const InfoNote(
        text:
            'Choose what you want to be notified about and how often you want to receive updates from this channel.',
        icon: Icons.notifications_active_rounded,
      ),
      const SectionLabel('Notifications'),
      ..._events.map((e) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PkCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.$1,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(e.$2,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 11,
                          height: 1.4)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => setState(
                            () => _muted[e.$1] = !(_muted[e.$1] ?? false)),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: (_muted[e.$1] ?? false)
                                ? context.palette.negative.withValues(alpha: 0.1)
                                : Theme.of(context)
                                    .colorScheme
                                    .primaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            (_muted[e.$1] ?? false) ? 'Muted' : 'Mute for',
                            style: TextStyle(
                                color: (_muted[e.$1] ?? false)
                                    ? context.palette.negative
                                    : context.palette.brand,
                                fontSize: 11,
                                fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text((_muted[e.$1] ?? false) ? 'Muted' : 'Not muted',
                          style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              fontSize: 11)),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => _snack(context, 'Frequency: Instantly'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Theme.of(context).scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('Frequency: Instantly',
                                  style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(width: 4),
                              Icon(Icons.keyboard_arrow_down_rounded,
                                  size: 15,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          )),
    ]);
  }
}

/// Channel Rules — rule cards, acknowledgement checkbox, edit/got-it actions.
class ChannelRulesScreen extends StatefulWidget {
  const ChannelRulesScreen({super.key});

  @override
  State<ChannelRulesScreen> createState() => _ChannelRulesScreenState();
}

class _ChannelRulesScreenState extends State<ChannelRulesScreen> {
  bool _ack = false;

  static const _rules = [
    (
      'Be Respectful',
      'Treat everyone with kindness and respect. No harassment, hate speech or personal attacks.'
    ),
    (
      'No Spam',
      'Avoid repetitive messages, unsolicited promotions or misleading links. Keep the channel valuable for everyone.'
    ),
    (
      'No Illegal Content',
      'Do not share content that is illegal, dangerous, self-harm related or violates any laws.'
    ),
    (
      'Protect Privacy',
      'Do not share personal information about yourself or others without consent. Respect everyone’s privacy.'
    ),
    (
      'Keep It Relevant',
      'Share content that is related to the channel’s topic. Off-topic content may be removed.'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Pk.page(context: context, title: 'Channel Rules', children: [
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(
                      shape: BoxShape.circle, gradient: Pk.brandGradient),
                  child: const Center(
                      child: Icon(Icons.campaign_rounded,
                          color: Colors.white, size: 21)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text('Postgram News',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color:
                                        Theme.of(context).colorScheme.onSurface,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800)),
                          ),
                          const SizedBox(width: 4),
                          const VerifiedSeal(size: 13),
                        ],
                      ),
                      Text('@postgramnews • 48.2K members • Public Channel',
                          style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              fontSize: 10.5)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Official channel for the latest updates, product news, and community highlights. Stay informed, stay connected.',
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 11.5,
                  height: 1.5),
            ),
          ],
        ),
      ),
      const SectionLabel('Channel Rules'),
      Text(
        'These rules help keep our community safe, respectful and enjoyable for everyone.',
        style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12,
            height: 1.5),
      ),
      const SizedBox(height: 12),
      ..._rules.map((r) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PkCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.$1,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(r.$2,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                          height: 1.5)),
                ],
              ),
            ),
          )),
      const SizedBox(height: 6),
      PkCard(
        onTap: () => setState(() => _ack = !_ack),
        child: Row(
          children: [
            Icon(
              _ack
                  ? Icons.check_box_rounded
                  : Icons.check_box_outline_blank_rounded,
              color: _ack
                  ? context.palette.brand
                  : Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant
                      .withValues(alpha: 0.72),
              size: 21,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                  'I Acknowledge the Rules — By joining this channel, you confirm that you have read, understood and agree to follow these rules.',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 11.5,
                      height: 1.5)),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _snack(context, 'Rule editor opened'),
              style: OutlinedButton.styleFrom(
                foregroundColor: context.palette.brand,
                side: BorderSide(color: context.palette.brand),
                minimumSize: const Size(0, 50),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.edit_rounded, size: 18),
              label: const Text('Edit Rules'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: PrimaryButton(
              label: 'Got it',
              icon: Icons.check_rounded,
              onPressed: _ack
                  ? () {
                      _snack(context, 'Rules acknowledged — welcome!');
                      Navigator.of(context).maybePop();
                    }
                  : null,
            ),
          ),
        ],
      ),
    ]);
  }
}

/// Channel Invite Link — link display, copy + QR, permissions, expiry, uses,
/// generate & revoke.
class ChannelInviteLinkScreen extends StatefulWidget {
  const ChannelInviteLinkScreen({super.key});

  @override
  State<ChannelInviteLinkScreen> createState() =>
      _ChannelInviteLinkScreenState();
}

class _ChannelInviteLinkScreenState extends State<ChannelInviteLinkScreen> {
  String _permission = 'Allow new members';

  @override
  Widget build(BuildContext context) {
    return Pk.page(context: context, title: 'Channel Invite Link', children: [
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(
                      shape: BoxShape.circle, gradient: Pk.brandGradient),
                  child: const Center(
                      child: Icon(Icons.explore_rounded,
                          color: Colors.white, size: 21)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('The Daily Explorers',
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 14,
                              fontWeight: FontWeight.w800)),
                      Text('@dailyexplorers • Travel • Nature • Adventure',
                          style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              fontSize: 10.5)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
                'Real places. Better stories. Join our community of travel lovers and explore the world together.',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11,
                    height: 1.4)),
          ],
        ),
      ),
      const SectionLabel('Invitation Link'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Share this link to invite people to join this channel.',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11.5)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'https://postgram.app/channel/dailyexplorers/invite/7f3a9c',
                style: TextStyle(
                    color: context.palette.brand,
                    fontSize: 12,
                    fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        _snack(context, 'Invite link copied to clipboard'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.palette.brand,
                      side: BorderSide(color: context.palette.brand),
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.copy_rounded, size: 17),
                    label: const Text('Copy Link'),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(Icons.qr_code_2_rounded,
                        color: context.palette.brand, size: 34),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Scan to join',
                style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant
                        .withValues(alpha: 0.72),
                    fontSize: 10.5)),
          ],
        ),
      ),
      const SectionLabel('Invitation Permissions'),
      PkCard(
        child: Column(
          children: [
            _permTile('Allow new members', 'Let people join using the link.'),
            const Divider(height: 1),
            _permTile('Require approval', 'Review members before they join.'),
            const Divider(height: 1),
            _permTile('Allow admin invitation only',
                'Only admins can invite new members.'),
          ],
        ),
      ),
      const SectionLabel('Link Status'),
      const ValueRow(
          icon: Icons.schedule_rounded,
          label: 'Link Expires',
          value: 'Apr 25, 2025 at 9:41 AM (in 7 days)'),
      const SizedBox(height: 8),
      const ValueRow(
          icon: Icons.people_rounded, label: 'Total Uses', value: '0 / 100'),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _snack(context, 'New invite link generated'),
              style: OutlinedButton.styleFrom(
                foregroundColor: context.palette.brand,
                side: BorderSide(color: context.palette.brand),
                minimumSize: const Size(0, 50),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Generate New Link'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _snack(context, 'Invite link revoked'),
              style: OutlinedButton.styleFrom(
                foregroundColor: context.palette.negative,
                side: BorderSide(color: context.palette.negative),
                minimumSize: const Size(0, 50),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.link_off_rounded, size: 18),
              label: const Text('Revoke Link'),
            ),
          ),
        ],
      ),
    ]);
  }

  Widget _permTile(String title, String subtitle) {
    final sel = _permission == title;
    return GestureDetector(
      onTap: () => setState(() => _permission = title),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(
              sel
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: sel
                  ? context.palette.brand
                  : Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant
                      .withValues(alpha: 0.72),
              size: 21,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 13,
                          fontWeight: FontWeight.w700)),
                  Text(subtitle,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void _snack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}
