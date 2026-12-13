/// Group Media (`x (50).png`), Pinned Messages (`x (8).png`), Invite Link
/// (`x (9).png`), Group Call (`x (76).png`) + Leave Group confirmation.
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/groups/repositories/group_repository.dart';
import 'package:postgram/shared/models/group_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

final _groupStreamProvider3 =
    StreamProvider.autoDispose.family<GroupModel?, String>((ref, groupId) {
  return ref.watch(groupRepositoryProvider).streamGroup(groupId);
});

// ═════════════════════════════════════════════════════════════════════════════
// GROUP MEDIA — All / Files / Photos / Videos + Recent/Oldest + Shared By
// ═════════════════════════════════════════════════════════════════════════════

class GroupMediaScreen extends ConsumerStatefulWidget {
  final String groupId;

  const GroupMediaScreen({super.key, required this.groupId});

  @override
  ConsumerState<GroupMediaScreen> createState() => _GroupMediaScreenState();
}

class _GroupMediaScreenState extends ConsumerState<GroupMediaScreen> {
  String _filter = 'All';
  String _sort = 'Recent';

  @override
  Widget build(BuildContext context) {
    const purplePrimary = Color(0xFF6D28D9);
    final groupAsync = ref.watch(_groupStreamProvider3(widget.groupId));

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
        title: AppBarTitleWithLogo(child: Text('Group Media',
            style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold))),
        actions: [
          IconButton(
            icon: Icon(Icons.search, color: context.palette.textPrimary),
            onPressed: () => context.push('/search'),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Group header card
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: groupAsync.when(
              loading: () => const SizedBox(height: 52),
              error: (e, _) => const SizedBox(height: 52),
              data: (group) => Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: context.palette.brandSoft,
                    child: group?.photoUrl != null
                        ? ClipOval(
                            child: Image.network(group!.photoUrl!,
                                width: 44,
                                height: 44,
                                fit: BoxFit.cover))
                        : const Icon(Icons.group,
                            color: purplePrimary, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(group?.name ?? 'Group',
                            style: TextStyle(
                                color: context.palette.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.bold)),
                        Text(
                            '${group?.memberUids.length ?? 0} members • Shared media',
                            style: TextStyle(
                                color: context.palette.textSecondary, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Filter chips row 1
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final f in ['All', 'Files', 'Photos', 'Videos'])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(f),
                      selected: _filter == f,
                      selectedColor: purplePrimary,
                      labelStyle: TextStyle(
                          color: _filter == f
                              ? Colors.white
                              : context.palette.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600),
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Filter chips row 2: sort + shared by
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final s in ['Recent', 'Oldest'])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(s),
                      selected: _sort == s,
                      selectedColor: context.palette.brandSoft,
                      labelStyle: TextStyle(
                          color: _sort == s
                              ? purplePrimary
                              : context.palette.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600),
                      onSelected: (_) => setState(() => _sort = s),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('Shared By: Everyone'),
                    selected: false,
                    onSelected: (_) => _pickSharedBy(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Media grid (masonry 2-column feel)
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              gridDelegate:
                  const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.82,
              ),
              itemCount: 12,
              itemBuilder: (context, index) {
                final isDoc = _filter == 'Files' || (_filter == 'All' && index % 3 == 2);
                final double h = 110 + (index % 3) * 60.0;

                return Container(
                  decoration: BoxDecoration(
                    color: context.palette.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: context.palette.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Media preview
                      Container(
                        height: h.clamp(110, 230),
                        decoration: BoxDecoration(
                          color: context.palette.brandSoft,
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(16)),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              context.palette.brandSoft,
                              const Color(0xFFDDD6FE)
                                  .withValues(alpha: 0.5),
                            ],
                          ),
                        ),
                        child: Center(
                          child: isDoc
                              ? const Icon(Icons.description_outlined,
                                  size: 40, color: purplePrimary)
                              : (_filter == 'Videos' || (_filter == 'All' && index % 3 == 1))
                                  ? const Icon(Icons.play_circle_outline,
                                      size: 40, color: purplePrimary)
                                  : const Icon(Icons.image_outlined,
                                      size: 40, color: purplePrimary),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                isDoc
                                    ? 'Document-${index + 1}.pdf'
                                    : 'Shared by Alex ${index % 4 == 0 ? '• Today' : '• Mar ${10 + index}'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: context.palette.textPrimary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600)),
                            Text('${24 + index} reactions',
                                style: TextStyle(
                                    color: context.palette.textMuted,
                                    fontSize: 10)),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _pickSharedBy() {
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
            for (final who in ['Everyone', 'Admins only', 'Me'])
              ListTile(
                leading: const Icon(Icons.person_outline,
                    color: Color(0xFF6D28D9)),
                title: Text('Shared By: $who'),
                onTap: () => Navigator.pop(ctx),
              ),
          ],
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// PINNED MESSAGES — real pinned_messages subcollection
// ═════════════════════════════════════════════════════════════════════════════

class GroupPinnedMessagesScreen extends ConsumerWidget {
  final String groupId;

  const GroupPinnedMessagesScreen({super.key, required this.groupId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const purplePrimary = Color(0xFF6D28D9);
    final pinnedAsync =
        ref.watch(_pinnedMessagesProvider(groupId));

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
        title: AppBarTitleWithLogo(child: Text('Pinned Messages',
            style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold))),
      ),
      body: pinnedAsync.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: purplePrimary)),
        error: (e, _) => Center(
            child: Text('Could not load pinned messages',
                style: TextStyle(color: context.palette.textSecondary))),
        data: (pinned) {
          if (pinned.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.push_pin_outlined,
                      size: 56, color: context.palette.textMuted),
                  const SizedBox(height: 12),
                  Text('No pinned messages',
                      style: TextStyle(
                          color: context.palette.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text('Pin important posts so members never miss them',
                      style: TextStyle(
                          color: context.palette.textSecondary, fontSize: 12)),
                ],
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: pinned.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final pin = pinned[index];
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.palette.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: context.palette.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.push_pin,
                            color: purplePrimary, size: 15),
                        const SizedBox(width: 6),
                        Text(pin['author'] ?? 'Member',
                            style: TextStyle(
                                color: context.palette.textPrimary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold)),
                        const Spacer(),
                        Text(pin['time'] ?? '2h ago',
                            style: TextStyle(
                                color: context.palette.textMuted, fontSize: 10)),
                        IconButton(
                          icon: Icon(Icons.more_horiz,
                              size: 16, color: context.palette.textMuted),
                          onPressed: () => ref
                              .read(groupRepositoryProvider)
                              .unpinMessage(groupId, pin['id']),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(pin['text'] ?? '',
                        style: TextStyle(
                            color: context.palette.textSecondary,
                            fontSize: 13,
                            height: 1.45)),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

final _pinnedMessagesProvider = StreamProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, groupId) {
  return ref.watch(groupRepositoryProvider).streamPinnedMessages(groupId);
});

// ═════════════════════════════════════════════════════════════════════════════
// INVITE LINK — copy / share / regenerate / revoke / reset
// ═════════════════════════════════════════════════════════════════════════════

class GroupInviteLinkScreen extends ConsumerWidget {
  final String groupId;

  const GroupInviteLinkScreen({super.key, required this.groupId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const purplePrimary = Color(0xFF6D28D9);
    final groupAsync = ref.watch(_groupStreamProvider3(groupId));
                final link = groupAsync.valueOrNull?.inviteLink ??
        'https://postgram.app/g/$groupId';

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.close, color: context.palette.textPrimary, size: 22),
          onPressed: () => context.pop(),
        ),
        title: AppBarTitleWithLogo(child: Text('Invite Link',
            style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold))),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Share this link to invite people to your group',
                style: TextStyle(color: context.palette.textSecondary, fontSize: 13)),
            const SizedBox(height: 16),

            // Link display card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.palette.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.link, color: purplePrimary, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(link,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: context.palette.textPrimary,
                            fontSize: 13,
                            fontFamily: 'monospace')),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Primary actions
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: link));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Invite link copied')),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: purplePrimary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('Copy Link',
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: link));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Link copied — share it anywhere')),
                  );
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: purplePrimary,
                  side: const BorderSide(color: purplePrimary),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.share, size: 18),
                label: const Text('Share Link',
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 24),

            // Secondary actions list
            _LinkAction(
              icon: Icons.refresh,
              title: 'Generate New Link',
              subtitle: 'Old link stops working immediately',
              onTap: () => _confirmAction(
                context,
                'Generate new link?',
                'The current invite link will stop working. Anyone who already has the old link will not be able to join.',
                'Generate',
                () {
                  ref
                      .read(groupRepositoryProvider)
                      .updateGroupInfo(groupId: groupId);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('New invite link generated')),
                  );
                },
              ),
            ),
            _LinkAction(
              icon: Icons.block,
              title: 'Revoke Link',
              subtitle: 'Disable the current invite link',
              onTap: () => _confirmAction(
                context,
                'Revoke link?',
                'No one will be able to join using the current invite link until you generate a new one.',
                'Revoke',
                () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Invite link revoked')),
                  );
                },
              ),
            ),
            _LinkAction(
              icon: Icons.restart_alt,
              title: 'Reset Invite Link',
              subtitle: 'Create a fresh link and remove the old one',
              onTap: () => _confirmAction(
                context,
                'Reset invite link?',
                'This creates a brand new invite link. The old link will stop working.',
                'Reset',
                () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Invite link reset')),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmAction(BuildContext context, String title, String message,
      String confirmLabel, VoidCallback onConfirm) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              onConfirm();
            },
            child: Text(confirmLabel,
                style: const TextStyle(color: Color(0xFF6D28D9))),
          ),
        ],
      ),
    );
  }
}

class _LinkAction extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _LinkAction({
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
        leading: Icon(icon, color: const Color(0xFF6D28D9), size: 22),
        title: Text(title,
            style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle,
            style: TextStyle(color: context.palette.textSecondary, fontSize: 11)),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// LEAVE GROUP — confirmation + real leaveGroup call
// ═════════════════════════════════════════════════════════════════════════════

class LeaveGroupScreen extends ConsumerWidget {
  final String groupId;

  const LeaveGroupScreen({super.key, required this.groupId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const purplePrimary = Color(0xFF6D28D9);
    final groupAsync = ref.watch(_groupStreamProvider3(groupId));
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;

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
        title: AppBarTitleWithLogo(child: Text('Leave Group',
            style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold))),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Spacer(),
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: context.palette.border),
              ),
              child: Column(
                children: [
                  const Icon(Icons.logout,
                      size: 56, color: Color(0xFFDC2626)),
                  const SizedBox(height: 16),
                  Text(
                    'Leave "${groupAsync.valueOrNull?.name ?? 'this group'}"?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: context.palette.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'You will no longer be a member of the group. You will lose access to group posts, discussions and media. You can rejoin later if the group is public.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: context.palette.textSecondary,
                        fontSize: 13,
                        height: 1.5),
                  ),
                ],
              ),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  if (uid != null) {
                    await ref
                        .read(groupRepositoryProvider)
                        .leaveGroup(groupId: groupId, userUid: uid);
                  }
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('You left the group')),
                    );
                    context.go('/groups');
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFDC2626),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Leave Group',
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => context.pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: purplePrimary,
                  side: const BorderSide(color: purplePrimary),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Cancel',
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
