/// Group Media (`x (50).png`), Pinned Messages (`x (8).png`), Invite Link
/// (`x (9).png`), Group Call (`x (76).png`) + Leave Group confirmation.
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/groups/providers/group_discovery_provider.dart';
import 'package:postgram/features/groups/repositories/group_repository.dart';
import 'package:postgram/shared/models/group_model.dart';
import 'package:postgram/shared/models/post_model.dart';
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

          // Media grid built from real group posts.
          Expanded(
            child: ref
                .watch(groupPostsProvider(widget.groupId))
                .when(
                  loading: () => const Center(
                    child: CircularProgressIndicator(color: purplePrimary),
                  ),
                  error: (e, _) => Center(
                    child: Text(
                      'Could not load group media',
                      style: TextStyle(color: context.palette.textSecondary),
                    ),
                  ),
                  data: (posts) {
                    final items = _buildMediaItems(posts);
                    if (items.isEmpty) {
                      return ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          const SizedBox(height: 80),
                          Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.photo_library_outlined,
                                  size: 56,
                                  color: context.palette.textMuted,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No media shared yet',
                                  style: TextStyle(
                                    color: context.palette.textPrimary,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Photos and videos posted in this group appear here.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: context.palette.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    }
                    return GridView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 0.82,
                      ),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return Container(
                          decoration: BoxDecoration(
                            color: context.palette.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: context.palette.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(16),
                                  ),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Image.network(
                                        item.url,
                                        fit: BoxFit.cover,
                                        cacheWidth: 400,
                                        errorBuilder: (_, __, ___) => Container(
                                          color: context.palette.brandSoft,
                                          child: Icon(
                                            item.isVideo
                                                ? Icons.broken_image_outlined
                                                : Icons.image_outlined,
                                            color: purplePrimary,
                                          ),
                                        ),
                                      ),
                                      if (item.isVideo)
                                        const Center(
                                          child: Icon(
                                            Icons.play_circle_outline,
                                            size: 40,
                                            color: Colors.white,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.sharedBy,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: context.palette.textPrimary,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      item.timeLabel,
                                      style: TextStyle(
                                        color: context.palette.textMuted,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
          ),
        ],
      ),
    );
  }

  /// Flatten a group's posts into displayable media tiles, applying the active
  /// filter (All / Photos / Videos) and sort (Recent / Oldest).
  List<_GroupMediaItem> _buildMediaItems(List<PostModel> posts) {
    final items = <_GroupMediaItem>[];
    for (final post in posts) {
      if (_filter != 'Videos') {
        for (final url in post.mediaUrls) {
          if (url.isNotEmpty) {
            items.add(
              _GroupMediaItem(
                url: url,
                isVideo: false,
                sharedBy: post.displayNameOrUsername,
                createdAt: post.createdAt,
              ),
            );
          }
        }
      }
      if (_filter != 'Photos' &&
          (post.videoUrl ?? '').isNotEmpty) {
        items.add(
          _GroupMediaItem(
            url: post.videoUrl!,
            isVideo: true,
            sharedBy: post.displayNameOrUsername,
            createdAt: post.createdAt,
          ),
        );
      }
    }
    items.sort(
      (a, b) => _sort == 'Oldest'
          ? a.createdAt.compareTo(b.createdAt)
          : b.createdAt.compareTo(a.createdAt),
    );
    return items;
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
              final sender = (pin['senderName'] as String?) ??
                  (pin['author'] as String?) ??
                  'Member';
              final pinText = (pin['text'] as String?) ?? '';
              final timeLabel = _formatPinnedTime(
                pin['pinnedAt'] as String? ?? pin['time'] as String?,
              );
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
                        Expanded(
                          child: Text(sender,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: context.palette.textPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold)),
                        ),
                        if (timeLabel.isNotEmpty)
                          Text(timeLabel,
                              style: TextStyle(
                                  color: context.palette.textMuted, fontSize: 10)),
                        PopupMenuButton<String>(
                          icon: Icon(Icons.more_horiz,
                              size: 16, color: context.palette.textMuted),
                          onSelected: (action) async {
                            if (action == 'copy') {
                              await Clipboard.setData(ClipboardData(text: pinText));
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Message copied')),
                                );
                              }
                            } else if (action == 'unpin') {
                              try {
                                await ref
                                    .read(groupRepositoryProvider)
                                    .unpinMessage(groupId, pin['id'] as String);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Message unpinned')),
                                  );
                                }
                              } catch (_) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content: Text('Could not unpin message')),
                                  );
                                }
                              }
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'copy',
                              child: Text('Copy text'),
                            ),
                            PopupMenuItem(
                              value: 'unpin',
                              child: Text('Unpin message'),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(pinText,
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

/// A single media tile derived from a group post.
class _GroupMediaItem {
  final String url;
  final bool isVideo;
  final String sharedBy;
  final DateTime createdAt;

  const _GroupMediaItem({
    required this.url,
    required this.isVideo,
    required this.sharedBy,
    required this.createdAt,
  });

  String get timeLabel {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${createdAt.year}-${createdAt.month.toString().padLeft(2, '0')}-${createdAt.day.toString().padLeft(2, '0')}';
  }
}

String _formatPinnedTime(String? raw) {
  if (raw == null || raw.isEmpty) return '';
  final dt = DateTime.tryParse(raw);
  if (dt == null) return raw;
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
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
    final rawLink = groupAsync.valueOrNull?.inviteLink;
    final hasActiveLink = rawLink != null && rawLink.isNotEmpty;
    final link = hasActiveLink
        ? rawLink
        : (rawLink == ''
            ? 'Invite link is currently disabled'
            : 'https://postgram.app/join/group/$groupId');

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
                onPressed: rawLink == ''
                    ? null
                    : () {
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
                onPressed: rawLink == ''
                    ? null
                    : () {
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
                () async {
                  try {
                    await ref
                        .read(groupRepositoryProvider)
                        .regenerateInviteLink(groupId);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('New invite link generated')),
                      );
                    }
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Could not generate new invite link')),
                      );
                    }
                  }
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
                () async {
                  try {
                    await ref
                        .read(groupRepositoryProvider)
                        .revokeInviteLink(groupId);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Invite link revoked')),
                      );
                    }
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Could not revoke invite link')),
                      );
                    }
                  }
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
                () async {
                  try {
                    await ref
                        .read(groupRepositoryProvider)
                        .regenerateInviteLink(groupId);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Invite link reset')),
                      );
                    }
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Could not reset invite link')),
                      );
                    }
                  }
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

class LeaveGroupScreen extends ConsumerStatefulWidget {
  final String groupId;

  const LeaveGroupScreen({super.key, required this.groupId});

  @override
  ConsumerState<LeaveGroupScreen> createState() => _LeaveGroupScreenState();
}

class _LeaveGroupScreenState extends ConsumerState<LeaveGroupScreen> {
  bool _leaving = false;

  Future<void> _leave() async {
    if (_leaving) return;
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    setState(() => _leaving = true);
    try {
      await ref
          .read(groupRepositoryProvider)
          .leaveGroup(groupId: widget.groupId, userUid: uid);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You left the group')),
      );
      context.go('/groups');
    } catch (_) {
      if (!mounted) return;
      setState(() => _leaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not leave group. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const purplePrimary = Color(0xFF6D28D9);
    final groupAsync = ref.watch(_groupStreamProvider3(widget.groupId));
    final group = groupAsync.valueOrNull;
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final isOwner = uid != null && group?.ownerUid == uid;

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
                    'Leave "${group?.name ?? 'this group'}"?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: context.palette.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isOwner
                        ? 'You are the owner of this group. If you leave, you will lose access to group posts, discussions and media. You can also delete the group from Group Settings.'
                        : 'You will no longer be a member of the group. You will lose access to group posts, discussions and media. You can rejoin later if the group is public.',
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
                onPressed: _leaving ? null : _leave,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFDC2626),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: _leaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Leave Group',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _leaving ? null : () => context.pop(),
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
