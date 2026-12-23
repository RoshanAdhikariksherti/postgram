/// Group Members suite — Manage Members, Group Administrators, and Group
/// Invitations. All member data is loaded from the group document and the
/// matching user profiles; nothing here is sample data.
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/groups/repositories/group_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/shared/models/group_model.dart';
import 'package:postgram/shared/models/user_profile.dart';
import 'package:postgram/core/theme/design_tokens.dart';

final _groupStreamProvider2 = StreamProvider.autoDispose
    .family<GroupModel?, String>((ref, groupId) {
      return ref.watch(groupRepositoryProvider).streamGroup(groupId);
    });

/// Member role inside a group, derived from the group document.
enum GroupMemberRole { owner, admin, member }

/// One group member: resolved profile plus role.
class GroupMemberEntry {
  final String uid;
  final UserProfile? profile;
  final GroupMemberRole role;

  const GroupMemberEntry({
    required this.uid,
    required this.profile,
    required this.role,
  });

  String get name {
    final p = profile;
    if (p == null) return 'Unknown member';
    return p.displayName.isNotEmpty ? p.displayName : p.username;
  }

  String get handle => profile?.displayNameOrUsername ?? '';
}

/// Resolves every member uid in [groupId] to a profile, with its role.
/// Owner first, then admins, then members (alphabetical by name).
final groupMembersProvider = FutureProvider.autoDispose
    .family<List<GroupMemberEntry>, String>((ref, groupId) async {
      final group = await ref.watch(_groupStreamProvider2(groupId).future);
      if (group == null) return const [];
      // Rebuild whenever the group document (members/admins) changes.
      ref.listen(
        _groupStreamProvider2(groupId),
        (_, __) => ref.invalidateSelf(),
      );
      final profiles = ref.watch(profileRepositoryProvider);
      final uids = <String>{
        group.ownerUid,
        ...group.adminUids,
        ...group.memberUids,
      }..remove('');
      final entries = await Future.wait(
        uids.map((uid) async {
          final profile = await profiles.getUserProfile(uid);
          final role = uid == group.ownerUid
              ? GroupMemberRole.owner
              : group.adminUids.contains(uid)
              ? GroupMemberRole.admin
              : GroupMemberRole.member;
          return GroupMemberEntry(uid: uid, profile: profile, role: role);
        }),
      );
      int rank(GroupMemberRole r) => switch (r) {
        GroupMemberRole.owner => 0,
        GroupMemberRole.admin => 1,
        GroupMemberRole.member => 2,
      };
      entries.sort((a, b) {
        final byRole = rank(a.role).compareTo(rank(b.role));
        return byRole != 0
            ? byRole
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      return entries;
    });

String _roleLabel(GroupMemberRole role) => switch (role) {
  GroupMemberRole.owner => 'Owner',
  GroupMemberRole.admin => 'Admin',
  GroupMemberRole.member => 'Member',
};

// ═════════════════════════════════════════════════════════════════════════════
// MANAGE MEMBERS — search, multi-select remove, member menu
// ═════════════════════════════════════════════════════════════════════════════

class GroupMembersScreen extends ConsumerStatefulWidget {
  final String groupId;

  const GroupMembersScreen({super.key, required this.groupId});

  @override
  ConsumerState<GroupMembersScreen> createState() => _GroupMembersScreenState();
}

class _GroupMembersScreenState extends ConsumerState<GroupMembersScreen> {
  final Set<String> _selected = {};
  bool _selectionMode = false;
  bool _busy = false;
  String _query = '';

  List<GroupMemberEntry> _filtered(List<GroupMemberEntry> members) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return members;
    return members
        .where(
          (m) =>
              m.name.toLowerCase().contains(q) ||
              (m.profile?.username.toLowerCase().contains(q) ?? false),
        )
        .toList();
  }

  void _toggleSelect(GroupMemberEntry m) {
    if (m.role == GroupMemberRole.owner) return;
    setState(() {
      if (_selected.remove(m.uid)) {
        if (_selected.isEmpty) _selectionMode = false;
      } else {
        _selected.add(m.uid);
        _selectionMode = true;
      }
    });
  }

  void _showMemberMenu(GroupMemberEntry m) {
    final isOwner = m.role == GroupMemberRole.owner;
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
              leading: const Icon(
                Icons.person_outline,
                color: Color(0xFF6D28D9),
              ),
              title: const Text('View Profile'),
              onTap: () {
                Navigator.pop(ctx);
                context.push('/profile/${m.uid}');
              },
            ),
            if (!isOwner && m.role != GroupMemberRole.admin)
              ListTile(
                leading: const Icon(Icons.upgrade, color: Color(0xFF6D28D9)),
                title: const Text('Promote to admin'),
                onTap: () {
                  Navigator.pop(ctx);
                  _promote(m);
                },
              ),
            if (!isOwner)
              ListTile(
                leading: const Icon(
                  Icons.remove_circle_outline,
                  color: Colors.red,
                ),
                title: const Text(
                  'Remove member',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmRemove([m]);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _promote(GroupMemberEntry m) async {
    await _run(
      () => ref
          .read(groupRepositoryProvider)
          .promoteToAdmin(groupId: widget.groupId, userUid: m.uid),
    );
    if (mounted) _showSnack('${m.name} is now an admin');
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(groupMembersProvider(widget.groupId));
    } catch (e) {
      if (mounted) _showSnack('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showSnack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _confirmRemove(List<GroupMemberEntry> members) {
    if (members.isEmpty) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove member?'),
        content: Text(
          '${members.map((m) => m.name).join(', ')} will no longer be able to access this group, view its content or participate in discussions.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _removeMembers(members);
            },
            child: const Text('Remove', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Future<void> _removeMembers(List<GroupMemberEntry> members) async {
    final currentUid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    await _run(() async {
      final repo = ref.read(groupRepositoryProvider);
      for (final m in members) {
        await repo.removeMember(
          groupId: widget.groupId,
          userUid: m.uid,
          currentUid: currentUid,
        );
      }
    });
    if (!mounted) return;
    _showSnack(
      'Removed ${members.length} member${members.length > 1 ? 's' : ''}',
    );
    setState(() {
      _selected.clear();
      _selectionMode = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    const purplePrimary = Color(0xFF6D28D9);
    final groupAsync = ref.watch(_groupStreamProvider2(widget.groupId));
    final membersAsync = ref.watch(groupMembersProvider(widget.groupId));
    final members = membersAsync.valueOrNull ?? const <GroupMemberEntry>[];
    final visible = _filtered(members);

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new,
            color: context.palette.textPrimary,
            size: 20,
          ),
          onPressed: () => context.pop(),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Manage Members',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add_alt, color: purplePrimary),
            onPressed: () => context.push('/groups/${widget.groupId}/invite'),
          ),
        ],
      ),
      body: Column(
        children: [
          groupAsync.when(
            loading: () => const SizedBox(height: 60),
            error: (e, _) => const SizedBox.shrink(),
            data: (group) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundImage: group?.photoUrl != null
                        ? NetworkImage(group!.photoUrl!)
                        : null,
                    child: group?.photoUrl == null
                        ? const Icon(Icons.group, size: 24)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          group?.name ?? 'Group',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.palette.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${group?.memberUids.length ?? 0} members',
                          style: TextStyle(
                            color: context.palette.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              height: 42,
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(21),
                border: Border.all(color: context.palette.border),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Icon(
                    Icons.search,
                    color: context.palette.textMuted,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'Find a member...',
                        hintStyle: TextStyle(
                          color: context.palette.textMuted,
                          fontSize: 13,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: membersAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              error: (e, _) => _MembersEmptyState(
                icon: Icons.cloud_off_rounded,
                title: 'Could not load members',
                subtitle: 'Check your connection and try again.',
                onRetry: () =>
                    ref.invalidate(groupMembersProvider(widget.groupId)),
              ),
              data: (_) => visible.isEmpty
                  ? _MembersEmptyState(
                      icon: Icons.group_outlined,
                      title: _query.isEmpty ? 'No members yet' : 'No matches',
                      subtitle: _query.isEmpty
                          ? 'Invite people to join this group.'
                          : 'No member matches "$_query".',
                    )
                  : RefreshIndicator(
                      onRefresh: () async =>
                          ref.invalidate(groupMembersProvider(widget.groupId)),
                      child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: visible.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (context, index) {
                        final m = visible[index];
                        final isSelected = _selected.contains(m.uid);
                        final isOwner = m.role == GroupMemberRole.owner;
                        return Container(
                          decoration: BoxDecoration(
                            color: context.palette.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected
                                  ? purplePrimary
                                  : context.palette.border,
                            ),
                          ),
                          child: ListTile(
                            onTap: () => _selectionMode
                                ? _toggleSelect(m)
                                : context.push('/profile/${m.uid}'),
                            onLongPress: () => _toggleSelect(m),
                            leading: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_selectionMode && !isOwner)
                                  Icon(
                                    isSelected
                                        ? Icons.check_circle
                                        : Icons.circle_outlined,
                                    color: isSelected
                                        ? purplePrimary
                                        : context.palette.textMuted,
                                    size: 22,
                                  ),
                                const SizedBox(width: 4),
                                CircleAvatar(
                                  radius: 18,
                                  backgroundImage: m.profile?.photoUrl != null
                                      ? NetworkImage(m.profile!.photoUrl!)
                                      : null,
                                  child: m.profile?.photoUrl == null
                                      ? Text(
                                          m.name.isEmpty
                                              ? '?'
                                              : m.name[0].toUpperCase(),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        )
                                      : null,
                                ),
                              ],
                            ),
                            title: Text(
                              m.name,
                              style: TextStyle(
                                color: context.palette.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (m.role != GroupMemberRole.member)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEDE9FE),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      _roleLabel(m.role),
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: purplePrimary,
                                      ),
                                    ),
                                  ),
                                if (!isOwner)
                                  IconButton(
                                    icon: Icon(
                                      Icons.more_horiz,
                                      size: 18,
                                      color: context.palette.textMuted,
                                    ),
                                    onPressed: _busy
                                        ? null
                                        : () => _showMemberMenu(m),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    ),
            ),
          ),
          if (_selectionMode)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.palette.background,
                border: Border(top: BorderSide(color: context.palette.border)),
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _confirmRemove(
                          members
                              .where((m) => _selected.contains(m.uid))
                              .toList(),
                        ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  icon: const Icon(Icons.person_remove, size: 18),
                  label: Text(
                    'Remove Selected Members (${_selected.length})',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MembersEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onRetry;

  const _MembersEmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: palette.surface,
                shape: BoxShape.circle,
                border: Border.all(color: palette.border),
              ),
              child: Icon(icon, size: 28, color: palette.textMuted),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textSecondary, fontSize: 13),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 14),
              OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ],
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// GROUP ADMINISTRATORS — owner + admins from the group document
// ═════════════════════════════════════════════════════════════════════════════

class GroupAdministratorsScreen extends ConsumerWidget {
  final String groupId;

  const GroupAdministratorsScreen({super.key, required this.groupId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const purplePrimary = Color(0xFF6D28D9);
    final groupAsync = ref.watch(_groupStreamProvider2(groupId));
    final membersAsync = ref.watch(groupMembersProvider(groupId));
    final currentUid = ref.watch(authRepositoryProvider).currentUser?.uid;

    final members = membersAsync.valueOrNull ?? const <GroupMemberEntry>[];
    final owner = members
        .where((m) => m.role == GroupMemberRole.owner)
        .cast<GroupMemberEntry?>()
        .firstOrNull;
    final admins = members
        .where((m) => m.role == GroupMemberRole.admin)
        .toList();
    final adminCount = admins.length + (owner == null ? 0 : 1);

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new,
            color: context.palette.textPrimary,
            size: 20,
          ),
          onPressed: () => context.pop(),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Group Administrators',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add_alt, color: purplePrimary),
            onPressed: () => context.push('/groups/$groupId/invite'),
          ),
        ],
      ),
      body: groupAsync.when(
        loading: () =>
            const Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
        error: (e, _) => _MembersEmptyState(
          icon: Icons.cloud_off_rounded,
          title: 'Could not load administrators',
          subtitle: 'Check your connection and try again.',
          onRetry: () => ref.invalidate(groupMembersProvider(groupId)),
        ),
        data: (group) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(groupMembersProvider(groupId)),
          child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          children: [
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
                        ? const Icon(Icons.group, size: 22)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          group?.name ?? 'Group',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.palette.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '$adminCount administrator${adminCount == 1 ? '' : 's'}',
                          style: TextStyle(
                            color: context.palette.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const _AdminSectionHeader('Group owner', ''),
            if (owner != null)
              _AdminRow(entry: owner, groupId: groupId, canDemote: false)
            else
              const SizedBox.shrink(),
            const SizedBox(height: 12),
            _AdminSectionHeader(
              'Admins',
              '${admins.length} admin${admins.length == 1 ? '' : 's'}',
            ),
            if (admins.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.palette.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.palette.border),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      color: context.palette.textMuted,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'No admins yet. Promote a member to get started.',
                        style: TextStyle(
                          color: context.palette.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              for (final a in admins)
                _AdminRow(
                  entry: a,
                  groupId: groupId,
                  canDemote: currentUid != null &&
                      group?.ownerUid == currentUid &&
                      a.uid != currentUid,
                ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F3FF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: purplePrimary, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Admins manage group settings and members. Promote members from Manage Members.',
                      style: TextStyle(color: Color(0xFF5B21B6), fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
        ),
      ),
    );
  }
}

class _AdminSectionHeader extends StatelessWidget {
  final String label;
  final String trailing;

  const _AdminSectionHeader(this.label, this.trailing);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              color: context.palette.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Spacer(),
          Text(
            trailing,
            style: TextStyle(color: context.palette.textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _AdminRow extends ConsumerWidget {
  final GroupMemberEntry entry;
  final String groupId;
  final bool canDemote;

  const _AdminRow({
    required this.entry,
    required this.groupId,
    required this.canDemote,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const purplePrimary = Color(0xFF6D28D9);
    final isOwner = entry.role == GroupMemberRole.owner;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.palette.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundImage: entry.profile?.photoUrl != null
                ? NetworkImage(entry.profile!.photoUrl!)
                : null,
            child: entry.profile?.photoUrl == null
                ? Text(
                    entry.name.isEmpty ? '?' : entry.name[0].toUpperCase(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  )
                : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.name,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFEDE9FE),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isOwner ? Icons.workspace_premium : Icons.shield_outlined,
                  size: 12,
                  color: purplePrimary,
                ),
                const SizedBox(width: 4),
                Text(
                  isOwner ? 'Owner' : 'Admin',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: purplePrimary,
                  ),
                ),
              ],
            ),
          ),
          if (canDemote)
            PopupMenuButton<String>(
              icon: Icon(
                Icons.more_horiz,
                size: 18,
                color: context.palette.textMuted,
              ),
              onSelected: (value) async {
                if (value == 'profile') {
                  context.push('/profile/${entry.uid}');
                } else if (value == 'demote') {
                  try {
                    await ref.read(groupRepositoryProvider).demoteAdmin(
                          groupId: groupId,
                          userUid: entry.uid,
                        );
                    ref.invalidate(groupMembersProvider(groupId));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('${entry.name} removed from admins'),
                        ),
                      );
                    }
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Could not update admin role.'),
                        ),
                      );
                    }
                  }
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'profile', child: Text('View profile')),
                PopupMenuItem(
                  value: 'demote',
                  child: Text('Remove admin role'),
                ),
              ],
            )
          else
            IconButton(
              icon: Icon(
                Icons.chevron_right,
                size: 18,
                color: context.palette.textMuted,
              ),
              onPressed: () => context.push('/profile/${entry.uid}'),
            ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// GROUP INVITATIONS — Received / Sent / Expired tabs
// ═════════════════════════════════════════════════════════════════════════════

class GroupInvitationsScreen extends ConsumerStatefulWidget {
  const GroupInvitationsScreen({super.key});

  @override
  ConsumerState<GroupInvitationsScreen> createState() =>
      _GroupInvitationsScreenState();
}

class _GroupInvitationsScreenState
    extends ConsumerState<GroupInvitationsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    const purplePrimary = Color(0xFF6D28D9);
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: Color(0xFF0F172A),
            size: 20,
          ),
          onPressed: () => context.pop(),
        ),
        title: const AppBarTitleWithLogo(
          child: Text(
            'Group Invitations',
            style: TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search, color: Color(0xFF0F172A)),
            onPressed: () => context.push('/search'),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              'Manage invitations sent to people to join your groups.',
              style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: 12,
              ),
            ),
          ),

          // Tabs
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                for (final (i, label) in [
                  (0, 'Received'),
                  (1, 'Sent'),
                  (2, 'Expired'),
                ])
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _tab = i),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _tab == i ? purplePrimary : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _tab == i
                                ? purplePrimary
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _tab == i
                                ? Colors.white
                                : context.palette.textSecondary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          Expanded(
            child: _tab == 0
                ? _ReceivedInvitations(uid: uid)
                : _tab == 1
                ? _SentInvitations(uid: uid)
                : const _ExpiredInvitations(),
          ),
        ],
      ),
    );
  }
}

class _ReceivedInvitations extends ConsumerWidget {
  final String? uid;

  const _ReceivedInvitations({required this.uid});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const purplePrimary = Color(0xFF6D28D9);
    final uid = this.uid;
    final invitesAsync = uid == null
        ? const AsyncValue<List<Map<String, dynamic>>>.data([])
        : ref.watch(_receivedInvitesProvider(uid));

    return invitesAsync.when(
      loading: () =>
          const Center(child: CircularProgressIndicator(color: purplePrimary)),
      error: (e, _) => Center(
        child: Text(
          'Could not load invitations',
          style: TextStyle(color: context.palette.textSecondary),
        ),
      ),
      data: (invites) {
        if (invites.isEmpty) {
          return const _InvitesEmpty(
            message: 'No invitations received',
            icon: Icons.mail_outline,
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          itemCount: invites.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final inv = invites[index];
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEDE9FE),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.group,
                          color: purplePrimary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              inv['groupName'] ?? 'Group',
                              style: const TextStyle(
                                color: Color(0xFF0F172A),
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Invited recently',
                              style: TextStyle(
                                color: context.palette.textMuted,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEDE9FE),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'O Invited',
                          style: TextStyle(
                            color: purplePrimary,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            if (uid != null) {
                              ref
                                  .read(groupRepositoryProvider)
                                  .declineInvitation(inv['id'] as String);
                            }
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: context.palette.textSecondary,
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          child: const Text(
                            'Decline',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            if (uid != null) {
                              ref
                                  .read(groupRepositoryProvider)
                                  .acceptInvitation(inv);
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: purplePrimary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          child: const Text(
                            'Accept',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

final _receivedInvitesProvider = StreamProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, uid) {
      return ref.watch(groupRepositoryProvider).streamReceivedInvitations(uid);
    });

final _sentInvitesProvider = StreamProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, uid) {
      return ref.watch(groupRepositoryProvider).streamSentInvitations(uid);
    });

class _SentInvitations extends ConsumerWidget {
  final String? uid;

  const _SentInvitations({required this.uid});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const purplePrimary = Color(0xFF6D28D9);
    final uid = this.uid;
    final invitesAsync = uid == null
        ? const AsyncValue<List<Map<String, dynamic>>>.data([])
        : ref.watch(_sentInvitesProvider(uid));

    return invitesAsync.when(
      loading: () =>
          const Center(child: CircularProgressIndicator(color: purplePrimary)),
      error: (e, _) => Center(
        child: Text(
          'Could not load sent invitations',
          style: TextStyle(color: context.palette.textSecondary),
        ),
      ),
      data: (invites) {
        if (invites.isEmpty) {
          return const _InvitesEmpty(
            message: 'No sent invitations',
            icon: Icons.send_outlined,
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          itemCount: invites.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final inv = invites[index];
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEDE9FE),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.group,
                      color: purplePrimary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          inv['groupName'] ?? 'Group',
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'To: ${inv['toUid'] ?? 'member'} • ${inv['status'] ?? 'pending'}',
                          style: TextStyle(
                            color: context.palette.textMuted,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF7ED),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'Pending',
                      style: TextStyle(
                        color: Color(0xFFC2410C),
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _ExpiredInvitations extends StatelessWidget {
  const _ExpiredInvitations();

  @override
  Widget build(BuildContext context) {
    return const _InvitesEmpty(
      message: 'No expired invitations',
      icon: Icons.history,
    );
  }
}

class _InvitesEmpty extends StatelessWidget {
  final String message;
  final IconData icon;

  const _InvitesEmpty({required this.message, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 56, color: context.palette.textMuted),
          const SizedBox(height: 12),
          Text(
            message,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Invite people to grow your community',
            style: TextStyle(
              color: context.palette.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
