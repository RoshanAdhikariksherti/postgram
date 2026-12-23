import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/channels/models/channel_models.dart';
import 'package:postgram/features/channels/repositories/channel_repository.dart';

// ============================================================================
// CHANNEL MEMBERSHIP SUITE
// Members, bans and the signed-in user's role come from live Firestore streams
// (channels/{id}/members, channels/{id}/bans) through the channel repository.
// ============================================================================

final _channelMembersProvider = StreamProvider.autoDispose
    .family<List<ChannelMember>, String>((ref, id) {
      return ref.watch(channelRepositoryProvider).management.streamMembers(id);
    });

final _channelBansProvider = StreamProvider.autoDispose
    .family<List<ChannelBan>, String>((ref, id) {
      return ref.watch(channelRepositoryProvider).management.streamBans(id);
    });

final _myChannelMemberProvider = StreamProvider.autoDispose
    .family<ChannelMember?, String>((ref, id) {
      final uid = ref.watch(authStateProvider).valueOrNull?.uid;
      if (uid == null) return Stream.value(null);
      return ref
          .watch(channelRepositoryProvider)
          .management
          .streamMember(id, uid);
    });

Color _roleColor(BuildContext context, ChannelRole role) {
  final palette = context.palette;
  return switch (role) {
    ChannelRole.owner => Pk.amber,
    ChannelRole.admin => palette.brand,
    ChannelRole.moderator => Pk.blue,
    ChannelRole.member => palette.textMuted,
  };
}

String _initial(String text) {
  final trimmed = text.trim();
  return trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
}

String _formatDate(DateTime? value) {
  if (value == null) return '—';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[value.month - 1]} ${value.day}, ${value.year}';
}

/// Avatar that shows the member's photo or initial, colored from the palette.
class _MemberAvatar extends StatelessWidget {
  const _MemberAvatar({required this.member});

  final ChannelMember member;
  @override
  Widget build(BuildContext context) {
    const radius = 20.0;
    final palette = context.palette;
    final photo = member.photoUrl ?? '';
    return CircleAvatar(
      radius: radius,
      backgroundColor: palette.brandSoft,
      backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null,
      child: photo.isNotEmpty
          ? null
          : Text(
              _initial(
                member.displayName.isNotEmpty
                    ? member.displayName
                    : member.handle,
              ),
              style: TextStyle(
                color: palette.brand,
                fontWeight: FontWeight.w800,
                fontSize: radius * 0.75,
              ),
            ),
    );
  }
}

/// Small pressable action used on member cards.
class _ActionChip extends StatelessWidget {
  const _ActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Search box that adapts to the active theme.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: TextStyle(color: palette.textPrimary, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: palette.textMuted, fontSize: 13),
        prefixIcon: Icon(
          Icons.search_rounded,
          color: palette.textMuted,
          size: 20,
        ),
        filled: true,
        fillColor: palette.subtle,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

/// Centered message used for empty states.
class _StateMessage extends StatelessWidget {
  const _StateMessage({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 12),
      child: Column(
        children: [
          Icon(icon, size: 44, color: palette.textMuted),
          const SizedBox(height: 10),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// Name, handle and join date for a member row.
class _MemberRowText extends StatelessWidget {
  const _MemberRowText({required this.member, this.trailing});

  final ChannelMember member;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                member.displayName.isNotEmpty
                    ? member.displayName
                    : member.handle,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 6), trailing!],
          ],
        ),
        Text(
          'Joined ${_formatDate(member.joinedAt)}',
          style: TextStyle(color: palette.textMuted, fontSize: 10.5),
        ),
      ],
    );
  }
}

// ============================================================================
// Members
// ============================================================================

class ChannelMembersScreen extends ConsumerStatefulWidget {
  const ChannelMembersScreen({super.key, this.channelId = ''});

  final String channelId;

  @override
  ConsumerState<ChannelMembersScreen> createState() =>
      _ChannelMembersScreenState();
}

class _ChannelMembersScreenState extends ConsumerState<ChannelMembersScreen> {
  static const _filters = ['All', 'Admins', 'Moderators', 'Members'];

  final _searchController = TextEditingController();
  String _filter = 'All';
  String _query = '';
  bool _busy = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesFilter(ChannelMember m) => switch (_filter) {
    'Admins' => m.role == ChannelRole.owner || m.role == ChannelRole.admin,
    'Moderators' => m.role == ChannelRole.moderator,
    'Members' => m.role == ChannelRole.member,
    _ => true,
  };

  bool _matchesQuery(ChannelMember m) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return m.displayName.toLowerCase().contains(q) ||
        m.username.toLowerCase().contains(q);
  }

  Future<void> _run(String success, Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) _snack(context, success);
    } catch (error) {
      if (mounted) _snack(context, 'Action failed: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmBan(ChannelMember target) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Ban ${target.handle}?'),
        content: const Text(
          'They will be removed from the channel and cannot rejoin until unbanned.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Ban',
              style: TextStyle(color: context.palette.negative),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final bannedBy = ref.read(authStateProvider).valueOrNull?.uid ?? '';
    await _run(
      '${target.handle} banned',
      () => ref
          .read(channelRepositoryProvider)
          .management
          .banMember(
            channelId: widget.channelId,
            uid: target.uid,
            bannedBy: bannedBy,
            displayName: target.displayName,
            username: target.username,
          ),
    );
  }

  Future<void> _confirmRemove(ChannelMember target) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove ${target.handle}?'),
        content: const Text(
          'They will be removed from the channel and can rejoin if invited.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Remove',
              style: TextStyle(color: context.palette.negative),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(
      '${target.handle} removed',
      () => ref
          .read(channelRepositoryProvider)
          .management
          .removeMember(channelId: widget.channelId, uid: target.uid),
    );
  }

  Future<void> _confirmTransferOwnership(ChannelMember target) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Transfer ownership to ${target.handle}?'),
        content: const Text(
          'They become the owner with full control. You will become an admin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Transfer',
              style: TextStyle(color: context.palette.brand),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(
      'Ownership transferred to ${target.handle}',
      () => ref
          .read(channelRepositoryProvider)
          .management
          .transferOwnership(channelId: widget.channelId, uid: target.uid),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final membersAsync = ref.watch(_channelMembersProvider(widget.channelId));
    final me = ref
        .watch(_myChannelMemberProvider(widget.channelId))
        .valueOrNull;
    final canManage = me != null && me.role.atLeast(ChannelRole.admin);
    final total = membersAsync.valueOrNull?.length;

    final children = <Widget>[
      Text(
        total == null ? 'Members' : '$total members',
        style: TextStyle(
          color: palette.textPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 12),
      _SearchField(
        controller: _searchController,
        hint: 'Search members…',
        onChanged: (v) => setState(() => _query = v.trim()),
      ),
      const SizedBox(height: 12),
      ChoiceChips(
        options: _filters,
        selected: _filter,
        onSelected: (v) => setState(() => _filter = v),
      ),
      const SectionLabel('Members'),
    ];

    children.addAll(
      membersAsync.when(
        loading: () => [
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator(color: Pk.violet)),
          ),
        ],
        error: (error, _) => [
          InfoNote(
            text: 'Could not load members: $error',
            icon: Icons.cloud_off_outlined,
          ),
        ],
        data: (all) {
          final list = all
              .where((m) => _matchesFilter(m) && _matchesQuery(m))
              .toList();
          if (list.isEmpty) {
            return [
              _StateMessage(
                icon: Icons.group_outlined,
                text: all.isEmpty
                    ? 'No members yet.'
                    : 'No members match this filter.',
              ),
            ];
          }
          return [
            for (final m in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildMemberCard(m, me: me, canManage: canManage),
              ),
          ];
        },
      ),
    );

    return Pk.page(context: context, title: 'Members', children: children);
  }

  Widget _buildMemberCard(
    ChannelMember m, {
    required ChannelMember? me,
    required bool canManage,
  }) {
    final palette = context.palette;
    final outranked = me != null && me.role.rank > m.role.rank;
    final showActions = canManage && outranked && m.uid != me.uid;

    return PkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _MemberAvatar(member: m),
              const SizedBox(width: 12),
              Expanded(
                child: _MemberRowText(
                  member: m,
                  trailing: StatusPill(
                    label: m.role.label,
                    color: _roleColor(context, m.role),
                  ),
                ),
              ),
            ],
          ),
          if (m.isMuted) ...[
            const SizedBox(height: 8),
            Text(
              'Muted${m.mutedUntil == null ? '' : ' until ${_formatDate(m.mutedUntil)}'}',
              style: TextStyle(color: palette.caution, fontSize: 11),
            ),
          ],
          if (showActions) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (m.isMuted)
                  _ActionChip(
                    icon: Icons.volume_up_rounded,
                    label: 'Unmute',
                    color: palette.positive,
                    onTap: _busy
                        ? null
                        : () => _run(
                            '${m.handle} unmuted',
                            () => ref
                                .read(channelRepositoryProvider)
                                .management
                                .unmuteMember(
                                  channelId: widget.channelId,
                                  uid: m.uid,
                                ),
                          ),
                  )
                else
                  _ActionChip(
                    icon: Icons.volume_off_rounded,
                    label: 'Mute 24h',
                    color: palette.caution,
                    onTap: _busy
                        ? null
                        : () => _run(
                            '${m.handle} muted for 24 hours',
                            () => ref
                                .read(channelRepositoryProvider)
                                .management
                                .muteMember(
                                  channelId: widget.channelId,
                                  uid: m.uid,
                                  duration: const Duration(hours: 24),
                                ),
                          ),
                  ),
                _ActionChip(
                  icon: Icons.block_rounded,
                  label: 'Ban',
                  color: palette.negative,
                  onTap: _busy ? null : () => _confirmBan(m),
                ),
                _ActionChip(
                  icon: Icons.person_remove_alt_1_rounded,
                  label: 'Remove',
                  color: palette.negative,
                  onTap: _busy ? null : () => _confirmRemove(m),
                ),
                if (me?.role == ChannelRole.owner &&
                    m.role != ChannelRole.owner)
                  _ActionChip(
                    icon: Icons.workspace_premium_rounded,
                    label: 'Make owner',
                    color: palette.brand,
                    onTap: _busy ? null : () => _confirmTransferOwnership(m),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================================
// Administrators
// ============================================================================

class ChannelAdministratorsScreen extends ConsumerWidget {
  const ChannelAdministratorsScreen({super.key, this.channelId = ''});

  final String channelId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final membersAsync = ref.watch(_channelMembersProvider(channelId));
    final me = ref.watch(_myChannelMemberProvider(channelId)).valueOrNull;
    final isOwner = me?.role == ChannelRole.owner;

    final children = <Widget>[];
    membersAsync.when(
      loading: () => children.add(
        const Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator(color: Pk.violet)),
        ),
      ),
      error: (error, _) => children.add(
        InfoNote(
          text: 'Could not load administrators: $error',
          icon: Icons.cloud_off_outlined,
        ),
      ),
      data: (all) {
        final staff = all.where((m) => m.role != ChannelRole.member).toList();
        int count(ChannelRole role) =>
            staff.where((m) => m.role == role).length;
        children.addAll([
          Text(
            'Total staff (${staff.length})',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Owner ${count(ChannelRole.owner)} • '
            'Administrators ${count(ChannelRole.admin)} • '
            'Moderators ${count(ChannelRole.moderator)}',
            style: TextStyle(color: palette.textSecondary, fontSize: 11.5),
          ),
          const SizedBox(height: 12),
          if (isOwner)
            Text(
              'As the owner you can change roles from each card.',
              style: TextStyle(color: palette.textMuted, fontSize: 11.5),
            ),
          const SectionLabel('Staff'),
        ]);
        if (staff.isEmpty) {
          children.add(
            const _StateMessage(
              icon: Icons.admin_panel_settings_outlined,
              text: 'No administrators or moderators yet.',
            ),
          );
        }
        for (final m in staff) {
          children.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PkCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _MemberAvatar(member: m),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MemberRowText(
                        member: m,
                        trailing: StatusPill(
                          label: m.role.label,
                          color: _roleColor(context, m.role),
                        ),
                      ),
                    ),
                    if (isOwner && m.role != ChannelRole.owner)
                      PopupMenuButton<ChannelRole>(
                        tooltip: 'Change role',
                        icon: Icon(
                          Icons.more_vert_rounded,
                          color: palette.textSecondary,
                        ),
                        onSelected: (role) async {
                          try {
                            await ref
                                .read(channelRepositoryProvider)
                                .management
                                .setMemberRole(
                                  channelId: channelId,
                                  uid: m.uid,
                                  role: role,
                                );
                            if (context.mounted) {
                              _snack(
                                context,
                                '${m.handle} is now ${role.label}',
                              );
                            }
                          } catch (error) {
                            if (context.mounted) {
                              _snack(context, 'Could not change role: $error');
                            }
                          }
                        },
                        itemBuilder: (_) => [
                          for (final role in const [
                            ChannelRole.admin,
                            ChannelRole.moderator,
                            ChannelRole.member,
                          ])
                            if (role != m.role)
                              PopupMenuItem(
                                value: role,
                                child: Text('Make ${role.label}'),
                              ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          );
        }
      },
    );

    return Pk.page(
      context: context,
      title: 'Administrators',
      children: children,
    );
  }
}

class ChannelRolesScreen extends ConsumerWidget {
  const ChannelRolesScreen({super.key, required this.channelId});

  final String channelId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final membersAsync = ref.watch(_channelMembersProvider(channelId));
    final members = membersAsync.valueOrNull;

    int countOf(ChannelRole role) =>
        members?.where((m) => m.role == role).length ?? 0;

    const roles = <(ChannelRole, String, String, IconData, Color)>[
      (
        ChannelRole.owner,
        'Owner',
        'Full control over the channel, including deleting it and managing roles.',
        Icons.workspace_premium_rounded,
        Pk.amber,
      ),
      (
        ChannelRole.admin,
        'Administrator',
        'Manages members, bans and channel settings.',
        Icons.admin_panel_settings_rounded,
        Pk.violet,
      ),
      (
        ChannelRole.moderator,
        'Moderator',
        'Moderates posts and mutes members.',
        Icons.shield_outlined,
        Pk.blue,
      ),
      (
        ChannelRole.member,
        'Member',
        'Reads and posts in the channel.',
        Icons.person_outline_rounded,
        Pk.green,
      ),
    ];

    final children = <Widget>[
      Text(
        'Roles are assigned from the member list. Counts update live.',
        style: TextStyle(color: p.textSecondary, fontSize: 13, height: 1.4),
      ),
      const SizedBox(height: 16),
      for (final (role, label, desc, icon, color) in roles)
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            label,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          members == null
                              ? '…'
                              : '${countOf(role)} ${countOf(role) == 1 ? 'member' : 'members'}',
                          style: TextStyle(
                            color: p.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      desc,
                      style: TextStyle(
                        color: p.textSecondary,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: 8),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () => context.push('/channel/$channelId/members'),
          icon: const Icon(Icons.group_outlined),
          label: const Text('Manage members'),
        ),
      ),
    ];

    return Pk.page(context: context, title: 'Roles', children: children);
  }
}

/// Channel Permissions — per-role permission toggles persisted in Firestore.
class ChannelPermissionsScreen extends ConsumerStatefulWidget {
  const ChannelPermissionsScreen({super.key, this.channelId = ''});

  final String channelId;

  @override
  ConsumerState<ChannelPermissionsScreen> createState() =>
      _ChannelPermissionsScreenState();
}

class _ChannelPermissionsScreenState
    extends ConsumerState<ChannelPermissionsScreen> {
  String _roleGroup = 'Subscriber';
  bool _hydrated = false;
  bool _saving = false;

  final Map<String, Map<String, bool>> _perms = {
    'Subscriber': {
      'View posts': true,
      'Comment': true,
      'React': true,
      'Share': true,
      'Invite members': true,
      'Publish': false,
      'Pin posts': false,
      'Manage members': false,
    },
    'Moderator': {
      'View posts': true,
      'Comment': true,
      'React': true,
      'Share': true,
      'Invite members': true,
      'Publish': true,
      'Pin posts': true,
      'Manage members': false,
    },
    'Administrator': {
      'View posts': true,
      'Comment': true,
      'React': true,
      'Share': true,
      'Invite members': true,
      'Publish': true,
      'Pin posts': true,
      'Manage members': true,
    },
    'Settings': {},
  };

  static const _descriptions = {
    'View posts': 'Can see all channel content',
    'Comment': 'Can comment on posts',
    'React': 'Can react with emojis',
    'Share': 'Can share channel content',
    'Invite members': 'Can invite new members',
    'Publish': 'Can create new posts',
    'Pin posts': 'Can pin messages',
    'Manage members': 'Can manage members and roles',
  };

  void _hydrateFromDoc(Map<String, dynamic> doc) {
    if (_hydrated) return;
    _hydrated = true;
    final rawPerms = doc['permissions'];
    if (rawPerms is Map) {
      for (final role in ['Subscriber', 'Moderator', 'Administrator']) {
        final roleData = rawPerms[role];
        if (roleData is Map) {
          for (final entry in roleData.entries) {
            if (entry.value is bool && _perms[role]!.containsKey(entry.key)) {
              _perms[role]![entry.key as String] = entry.value as bool;
            }
          }
        }
      }
    }
  }

  Future<void> _save() async {
    if (_saving || widget.channelId.isEmpty) return;
    final perms = _perms[_roleGroup];
    if (perms == null || perms.isEmpty) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(channelRepositoryProvider)
          .management
          .updateRolePermissions(
            channelId: widget.channelId,
            role: _roleGroup,
            permissions: Map<String, bool>.from(perms),
          );
      if (!mounted) return;
      _snack(context, '$_roleGroup permissions saved');
      Navigator.of(context).maybePop();
    } catch (error) {
      if (mounted) _snack(context, 'Could not save permissions: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, dynamic>>(
      stream: ref
          .read(channelRepositoryProvider)
          .management
          .streamChannelDoc(widget.channelId),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          _hydrateFromDoc(snapshot.data!);
        }
        final perms = _perms[_roleGroup] ?? {};
        return Pk.page(
          context: context,
          title: 'Channel Permissions',
          children: [
            Text(
              'Manage what each role can do in this channel. You can customize permissions for Subscribers, Moderators and Administrators.',
              style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: 12,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 14),
            ChoiceChips(
              options: const [
                'Subscriber',
                'Moderator',
                'Administrator',
                'Settings',
              ],
              selected: _roleGroup,
              onSelected: (v) => setState(() => _roleGroup = v),
            ),
            const SizedBox(height: 12),
            if (_roleGroup == 'Settings')
              const InfoNote(
                text:
                    'Permission settings are locked for the Settings group. Choose a role group to customize its permissions.',
                icon: Icons.lock_rounded,
              )
            else ...[
              PkCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _roleGroup == 'Subscriber'
                          ? 'Default role for new members.'
                          : _roleGroup == 'Moderator'
                          ? 'Help keep the community safe and active.'
                          : 'Full control over the channel.',
                      style: TextStyle(
                        color: context.palette.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...perms.entries.map(
                      (e) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    e.key,
                                    style: TextStyle(
                                      color: context.palette.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    _descriptions[e.key] ?? '',
                                    style: TextStyle(
                                      color: context.palette.textSecondary,
                                      fontSize: 10.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: e.value,
                              activeThumbColor: context.palette.onBrand,
                              activeTrackColor: Pk.violet,
                              onChanged: _saving
                                  ? null
                                  : (v) => setState(() => perms[e.key] = v),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: _saving ? 'Saving…' : 'Save Permissions',
                icon: Icons.check_rounded,
                onPressed: _saving ? null : _save,
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Banned Members — banned list with reasons, unban + confirm sheet.

// ============================================================================
// Banned members
// ============================================================================

class BannedMembersScreen extends ConsumerStatefulWidget {
  const BannedMembersScreen({super.key, this.channelId = ''});

  final String channelId;

  @override
  ConsumerState<BannedMembersScreen> createState() =>
      _BannedMembersScreenState();
}

class _BannedMembersScreenState extends ConsumerState<BannedMembersScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  bool _busy = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _expiryLabel(ChannelBan ban) {
    if (ban.permanent || ban.expiresAt == null) return 'Permanent';
    return ban.isActive
        ? 'Expires ${_formatDate(ban.expiresAt)}'
        : 'Expired ${_formatDate(ban.expiresAt)}';
  }

  bool _matchesQuery(ChannelBan ban) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return ban.displayName.toLowerCase().contains(q) ||
        ban.username.toLowerCase().contains(q) ||
        (ban.reason ?? '').toLowerCase().contains(q);
  }

  Future<void> _unban(ChannelBan ban) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Unban ${ban.handle}?'),
        content: const Text(
          'They will be able to rejoin and see this channel again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Unban',
              style: TextStyle(color: context.palette.positive),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(channelRepositoryProvider)
          .management
          .unbanMember(channelId: widget.channelId, uid: ban.uid);
      if (mounted) _snack(context, '${ban.handle} unbanned');
    } catch (error) {
      if (mounted) _snack(context, 'Could not unban: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bansAsync = ref.watch(_channelBansProvider(widget.channelId));
    final me = ref
        .watch(_myChannelMemberProvider(widget.channelId))
        .valueOrNull;
    final canManage = me != null && me.role.atLeast(ChannelRole.admin);

    final children = <Widget>[
      Text(
        'Banned members',
        style: TextStyle(
          color: palette.textPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 12),
      _SearchField(
        controller: _searchController,
        hint: 'Search by name, handle or reason…',
        onChanged: (v) => setState(() => _query = v.trim()),
      ),
      const SizedBox(height: 12),
      if (me != null && !canManage) ...[
        const InfoNote(
          text: 'Only administrators can lift bans.',
          icon: Icons.lock_outline_rounded,
        ),
        const SizedBox(height: 12),
      ],
      const SectionLabel('Bans'),
    ];

    children.addAll(
      bansAsync.when(
        loading: () => [
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator(color: Pk.violet)),
          ),
        ],
        error: (error, _) => [
          InfoNote(
            text: 'Could not load bans: $error',
            icon: Icons.cloud_off_outlined,
          ),
        ],
        data: (all) {
          final list = all.where(_matchesQuery).toList();
          if (list.isEmpty) {
            return [
              _StateMessage(
                icon: Icons.gavel_rounded,
                text: all.isEmpty
                    ? 'No one is banned from this channel.'
                    : 'No bans match your search.',
              ),
            ];
          }
          return [
            for (final ban in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: PkCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: palette.negativeSoft,
                            child: Text(
                              _initial(ban.handle),
                              style: TextStyle(
                                color: palette.negative,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ban.displayName.isNotEmpty
                                      ? ban.displayName
                                      : ban.handle,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  ban.reason?.trim().isNotEmpty == true
                                      ? ban.reason!.trim()
                                      : 'No reason given',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                    fontSize: 12,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          StatusPill(
                            label: _expiryLabel(ban),
                            color: ban.isActive
                                ? palette.negative
                                : palette.textMuted,
                          ),
                          if (ban.createdAt != null)
                            Text(
                              'Banned ${_formatDate(ban.createdAt)}',
                              style: TextStyle(
                                color: palette.textMuted,
                                fontSize: 10.5,
                              ),
                            ),
                          if (canManage && ban.isActive)
                            _ActionChip(
                              icon: Icons.lock_open_rounded,
                              label: 'Unban',
                              color: palette.positive,
                              onTap: _busy ? null : () => _unban(ban),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ];
        },
      ),
    );

    return Pk.page(context: context, title: 'Banned', children: children);
  }
}

class MutedMembersScreen extends ConsumerStatefulWidget {
  const MutedMembersScreen({super.key, this.channelId = ''});

  final String channelId;

  @override
  ConsumerState<MutedMembersScreen> createState() => _MutedMembersScreenState();
}

class _MutedMembersScreenState extends ConsumerState<MutedMembersScreen> {
  static const _filters = ['All', 'Temporary', 'Indefinite'];

  final _searchController = TextEditingController();
  String _filter = 'All';
  String _query = '';
  bool _busy = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _isIndefinite(ChannelMember m) => m.mutedUntil == null;

  bool _matchesFilter(ChannelMember m) => switch (_filter) {
    'Temporary' => !_isIndefinite(m),
    'Indefinite' => _isIndefinite(m),
    _ => true,
  };

  bool _matchesQuery(ChannelMember m) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return m.displayName.toLowerCase().contains(q) ||
        m.username.toLowerCase().contains(q);
  }

  Future<void> _run(String success, Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) _snack(context, success);
    } catch (error) {
      if (mounted) _snack(context, 'Action failed: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeDuration(
    ChannelMember m,
    Duration? duration,
    String label,
  ) {
    return _run(
      '${m.handle} muted $label',
      () => ref
          .read(channelRepositoryProvider)
          .management
          .muteMember(
            channelId: widget.channelId,
            uid: m.uid,
            duration: duration,
          ),
    );
  }

  Future<void> _unmute(ChannelMember m) {
    return _run(
      '${m.handle} unmuted',
      () => ref
          .read(channelRepositoryProvider)
          .management
          .unmuteMember(channelId: widget.channelId, uid: m.uid),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final mutedAsync = ref.watch(
      _channelMembersProvider(widget.channelId).select(
        (v) => v.whenData((all) => all.where((m) => m.isMuted).toList()),
      ),
    );
    final me = ref
        .watch(_myChannelMemberProvider(widget.channelId))
        .valueOrNull;
    final canManage = me != null && me.role.atLeast(ChannelRole.moderator);

    final children = <Widget>[
      Text(
        'Members who can’t send messages in this channel. '
        'You can unmute them or change the duration.',
        style: TextStyle(
          color: palette.textSecondary,
          fontSize: 12,
          height: 1.5,
        ),
      ),
      const SizedBox(height: 12),
      _SearchField(
        controller: _searchController,
        hint: 'Search muted members…',
        onChanged: (v) => setState(() => _query = v.trim()),
      ),
      const SizedBox(height: 12),
      ChoiceChips(
        options: _filters,
        selected: _filter,
        onSelected: (v) => setState(() => _filter = v),
      ),
      const SectionLabel('Muted Members'),
    ];

    children.addAll(
      mutedAsync.when(
        loading: () => [
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator(color: Pk.violet)),
          ),
        ],
        error: (error, _) => [
          InfoNote(
            text: 'Could not load muted members: $error',
            icon: Icons.cloud_off_outlined,
          ),
        ],
        data: (all) {
          final list = all
              .where((m) => _matchesFilter(m) && _matchesQuery(m))
              .toList();
          if (list.isEmpty) {
            return [
              _StateMessage(
                icon: Icons.volume_off_rounded,
                text: all.isEmpty
                    ? 'No muted members.'
                    : 'No muted members match this filter.',
              ),
            ];
          }
          return [
            for (final m in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildMuteCard(m, canManage: canManage),
              ),
          ];
        },
      ),
    );

    return Pk.page(
      context: context,
      title: 'Muted Members',
      children: children,
    );
  }

  Widget _buildMuteCard(ChannelMember m, {required bool canManage}) {
    final palette = context.palette;
    final indefinite = _isIndefinite(m);
    final statusColor = indefinite ? palette.negative : palette.caution;

    return PkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _MemberAvatar(member: m),
              const SizedBox(width: 12),
              Expanded(
                child: _MemberRowText(
                  member: m,
                  trailing: StatusPill(
                    label: indefinite ? 'Indefinite' : 'Temporary',
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            indefinite
                ? 'No expiration'
                : 'Expires ${_formatDate(m.mutedUntil)}',
            style: TextStyle(color: palette.textMuted, fontSize: 10.5),
          ),
          if (canManage) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ActionChip(
                  icon: Icons.timer_outlined,
                  label: 'Edit duration',
                  color: Pk.violet,
                  onTap: _busy ? null : () => _showDurationSheet(m),
                ),
                _ActionChip(
                  icon: Icons.volume_up_rounded,
                  label: 'Unmute',
                  color: palette.positive,
                  onTap: _busy ? null : () => _unmute(m),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showDurationSheet(ChannelMember m) async {
    final choice = await showModalBottomSheet<(Duration?, String)>(
      context: context,
      builder: (ctx) {
        final palette = ctx.palette;
        final options = <(String, Duration?, String)>[
          ('1 hour', const Duration(hours: 1), '1 hour'),
          ('24 hours', const Duration(hours: 24), '24 hours'),
          ('7 days', const Duration(days: 7), '7 days'),
          ('Indefinite', null, 'indefinitely'),
        ];
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Text(
                  'Mute duration for ${m.handle}',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              for (final o in options)
                ListTile(
                  title: Text(
                    o.$1,
                    style: TextStyle(color: palette.textPrimary),
                  ),
                  onTap: () => Navigator.of(ctx).pop((o.$2, o.$3)),
                ),
            ],
          ),
        );
      },
    );
    if (choice == null || !mounted) return;
    await _changeDuration(m, choice.$1, choice.$2);
  }
}

void _snack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}
