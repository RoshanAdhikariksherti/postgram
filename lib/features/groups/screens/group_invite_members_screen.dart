/// Invite Members — pick people you follow (or search) and send them a group
/// join invitation. Wires the previously-unused [GroupRepository.inviteMembers]
/// so targeted invitations are reachable from the group UI.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/followers/providers/following_provider.dart';
import 'package:postgram/features/groups/repositories/group_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/shared/models/group_model.dart';
import 'package:postgram/shared/models/user_profile.dart';

const _invitePurple = Color(0xFF6D28D9);

final _inviteGroupProvider = StreamProvider.autoDispose
    .family<GroupModel?, String>((ref, groupId) {
      return ref.watch(groupRepositoryProvider).streamGroup(groupId);
    });

/// Resolve the current user's following list into profiles for the picker.
final _inviteCandidatesProvider = FutureProvider.autoDispose
    .family<List<UserProfile>, String>((ref, groupId) async {
      final following = ref.watch(followingUidsProvider).valueOrNull ?? {};
      if (following.isEmpty) return const [];
      final profiles = ref.watch(profileRepositoryProvider);
      final resolved = await Future.wait(
        following.map((uid) async {
          try {
            return await profiles.getUserProfile(uid);
          } catch (_) {
            return null;
          }
        }),
      );
      return resolved.whereType<UserProfile>().toList();
    });

class GroupInviteMembersScreen extends ConsumerStatefulWidget {
  final String groupId;

  const GroupInviteMembersScreen({super.key, required this.groupId});

  @override
  ConsumerState<GroupInviteMembersScreen> createState() =>
      _GroupInviteMembersScreenState();
}

class _GroupInviteMembersScreenState
    extends ConsumerState<GroupInviteMembersScreen> {
  final Set<String> _selected = {};
  final TextEditingController _search = TextEditingController();
  String _query = '';
  bool _sending = false;
  List<UserProfile> _searchResults = const [];
  bool _searching = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String q) async {
    final query = q.trim();
    if (query.isEmpty) {
      setState(() {
        _searchResults = const [];
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    try {
      final results = await ref
          .read(profileRepositoryProvider)
          .searchUsers(query);
      if (mounted) setState(() => _searchResults = results);
    } catch (_) {
      if (mounted) setState(() => _searchResults = const []);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _sendInvites(GroupModel group) async {
    if (_selected.isEmpty || _sending) return;
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    setState(() => _sending = true);
    try {
      final sent = await ref.read(groupRepositoryProvider).inviteMembers(
        groupId: group.id,
        groupName: group.name,
        fromUid: uid,
        toUids: _selected.toList(),
        existingMemberUids: group.memberUids.toSet(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            sent == 0
                ? 'No new invitations to send'
                : 'Invited $sent ${sent == 1 ? 'member' : 'members'}',
          ),
        ),
      );
      setState(() {
        _selected.clear();
        _sending = false;
      });
      context.pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not send invitations. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final groupAsync = ref.watch(_inviteGroupProvider(widget.groupId));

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
        title: const AppBarTitleWithLogo(
          child: Text(
            'Invite Members',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        actions: [
          if (_selected.isNotEmpty)
            TextButton(
              onPressed: _sending
                  ? null
                  : () {
                      final group = groupAsync.valueOrNull;
                      if (group != null) _sendInvites(group);
                    },
              child: _sending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _invitePurple,
                      ),
                    )
                  : Text(
                      'Invite (${_selected.length})',
                      style: const TextStyle(
                        color: _invitePurple,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
        ],
      ),
      body: groupAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: _invitePurple),
        ),
        error: (e, _) => const _Empty(
          icon: Icons.cloud_off_rounded,
          message: 'Could not load group',
        ),
        data: (group) {
          if (group == null) {
            return const _Empty(
              icon: Icons.group_off_outlined,
              message: 'Group not found',
            );
          }
          final memberSet = group.memberUids.toSet()
            ..add(group.ownerUid);
          final myUid = ref.watch(authRepositoryProvider).currentUser?.uid;
          final canInvite =
              group.adminUids.contains(myUid) || group.ownerUid == myUid;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text(
                  canInvite
                      ? 'Send a join invitation to your friends.'
                      : 'Invite permissions are limited to admins for this group.',
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                      const Icon(Icons.search, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _search,
                          onChanged: (v) {
                            setState(() => _query = v);
                            _runSearch(v);
                          },
                          decoration: const InputDecoration(
                            hintText: 'Search people...',
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: _query.trim().isNotEmpty
                    ? _buildList(
                        candidates: _searchResults,
                        memberSet: memberSet,
                        searching: _searching,
                      )
                    : _buildFollowList(memberSet),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFollowList(Set<String> memberSet) {
    final candidatesAsync = ref.watch(_inviteCandidatesProvider(widget.groupId));
    return candidatesAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(strokeWidth: 2.5),
      ),
      error: (e, _) => const _Empty(
        icon: Icons.cloud_off_rounded,
        message: 'Could not load your friends',
      ),
      data: (candidates) {
        if (candidates.isEmpty) {
          return const _Empty(
            icon: Icons.person_search_outlined,
            message: 'No friends to invite yet',
            hint: 'Follow some people, or use search above.',
          );
        }
        return _buildList(
          candidates: candidates,
          memberSet: memberSet,
          searching: false,
        );
      },
    );
  }

  Widget _buildList({
    required List<UserProfile> candidates,
    required Set<String> memberSet,
    required bool searching,
  }) {
    final visible = candidates
        .where((p) => p.uid.isNotEmpty && !memberSet.contains(p.uid))
        .toList();
    if (searching) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    if (visible.isEmpty) {
      return _Empty(
        icon: Icons.group_outlined,
        message: _query.trim().isEmpty
            ? 'No one available to invite'
            : 'No people match "$_query"',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: visible.length,
      separatorBuilder: (_, __) => const SizedBox(height: 6),
      itemBuilder: (context, index) {
        final p = visible[index];
        final isSelected = _selected.contains(p.uid);
        final name = p.displayName.isNotEmpty ? p.displayName : p.username;
        return Container(
          decoration: BoxDecoration(
            color: context.palette.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? _invitePurple : context.palette.border,
            ),
          ),
          child: CheckboxListTile(
            value: isSelected,
            activeColor: _invitePurple,
            onChanged: (v) => setState(() {
              if (v == true) {
                _selected.add(p.uid);
              } else {
                _selected.remove(p.uid);
              }
            }),
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: (p.username).isNotEmpty
                ? Text('@${p.username}', maxLines: 1, overflow: TextOverflow.ellipsis)
                : null,
            secondary: CircleAvatar(
              radius: 18,
              backgroundColor: context.palette.brandSoft,
              backgroundImage: (p.photoUrl ?? '').isNotEmpty
                  ? NetworkImage(p.photoUrl!)
                  : null,
              child: (p.photoUrl ?? '').isEmpty
                  ? Text(
                      name.isEmpty ? '?' : name[0].toUpperCase(),
                      style: const TextStyle(
                        color: _invitePurple,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : null,
            ),
          ),
        );
      },
    );
  }
}

class _Empty extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? hint;

  const _Empty({required this.icon, required this.message, this.hint});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: context.palette.textMuted),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (hint != null) ...[
              const SizedBox(height: 6),
              Text(
                hint!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
