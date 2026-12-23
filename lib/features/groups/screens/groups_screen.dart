import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/groups/providers/group_discovery_provider.dart';
import 'package:postgram/features/groups/repositories/group_repository.dart';
import 'package:postgram/shared/models/group_model.dart';

/// Groups discovery + "My Groups", per UIUX references a(36) (Communities &
/// Group tabs) and a(54) (Recommended Communities cards).
class GroupsScreen extends ConsumerStatefulWidget {
  const GroupsScreen({super.key});

  @override
  ConsumerState<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends ConsumerState<GroupsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
    length: 2,
    vsync: this,
  );

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final currentUser = ref.watch(authRepositoryProvider).currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const AppBarTitleWithLogo(child: Text('Groups')),
        actions: [
          IconButton(
            icon: const Icon(Icons.search_rounded),
            tooltip: 'Search groups',
            onPressed: () => context.go('/search'),
          ),
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: 'Create group',
            onPressed: () => context.go('/groups/create'),
          ),
          const SizedBox(width: DesignTokens.space2),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: cs.primary,
          unselectedLabelColor: cs.onSurfaceVariant,
          indicatorColor: cs.primary,
          indicatorWeight: 3,
          tabs: const [
            Tab(text: 'My Groups'),
            Tab(text: 'Discover'),
          ],
        ),
      ),
      body: currentUser == null
          ? const SizedBox.shrink()
          : TabBarView(
              controller: _tabController,
              children: [
                _MyGroupsTab(userId: currentUser.uid),
                const _DiscoverTab(),
              ],
            ),
    );
  }
}

class _MyGroupsTab extends ConsumerWidget {
  final String userId;
  const _MyGroupsTab({required this.userId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stream = ref.watch(groupRepositoryProvider).streamUserGroups(userId);
    return StreamBuilder<List<GroupModel>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const _EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Groups unavailable',
            subtitle: 'Please check your connection and try again.',
          );
        }
        final groups = snapshot.data ?? [];
        if (groups.isEmpty) {
          return _EmptyState(
            icon: Icons.group_outlined,
            title: 'No groups yet',
            subtitle: 'Create a group or discover one to join.',
            actionLabel: 'Create a group',
            onAction: () => context.go('/groups/create'),
          );
        }
        return _GroupListView(groups: groups);
      },
    );
  }
}

class _DiscoverTab extends ConsumerWidget {
  const _DiscoverTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(discoverGroupsProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => const _EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'Discovery unavailable',
        subtitle: 'Please check your connection and try again.',
      ),
      data: (groups) {
        if (groups.isEmpty) {
          return RefreshIndicator(
            onRefresh: () => ref.refresh(discoverGroupsProvider.future),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 80),
                _EmptyState(
                  icon: Icons.explore_outlined,
                  title: 'No groups to discover',
                  subtitle: 'Be the first to create a community here.',
                  actionLabel: 'Create a group',
                  onAction: () => context.go('/groups/create'),
                ),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () => ref.refresh(discoverGroupsProvider.future),
          child: _GroupListView(groups: groups),
        );
      },
    );
  }
}

class _GroupListView extends ConsumerWidget {
  final List<GroupModel> groups;
  const _GroupListView({required this.groups});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentUser = ref.watch(authRepositoryProvider).currentUser;
    return ListView.separated(
      padding: const EdgeInsets.symmetric(
        vertical: DesignTokens.space3,
        horizontal: DesignTokens.space4,
      ),
      itemCount: groups.length,
      separatorBuilder: (_, __) => const SizedBox(height: DesignTokens.space3),
      itemBuilder: (context, index) {
        final g = groups[index];
        final isMember =
            currentUser != null && g.memberUids.contains(currentUser.uid);
        return _GroupCard(group: g, isMember: isMember);
      },
    );
  }
}

class _GroupCard extends ConsumerWidget {
  final GroupModel group;
  final bool isMember;
  const _GroupCard({required this.group, required this.isMember});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Material(
      color: cs.surfaceContainerHighest.withValues(alpha: 0.4),
      borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
      child: InkWell(
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        onTap: () => context.push('/groups/${group.id}'),
        child: Padding(
          padding: const EdgeInsets.all(DesignTokens.space3),
          child: Row(
            children: [
              // Group avatar
              CircleAvatar(
                radius: 30,
                backgroundColor: cs.primary.withValues(alpha: 0.15),
                backgroundImage: (group.photoUrl ?? '').isNotEmpty
                    ? NetworkImage(group.photoUrl!)
                    : null,
                child: (group.photoUrl ?? '').isEmpty
                    ? Icon(Icons.groups_rounded, color: cs.primary)
                    : null,
              ),
              const SizedBox(width: DesignTokens.space3),
              // Name + meta
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${group.memberUids.length} ${group.memberUids.length == 1 ? 'member' : 'members'}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    if ((group.description ?? '').isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        group.description!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: DesignTokens.space2),
              // Join / Joined / Open
              if (isMember)
                TextButton(
                  onPressed: () => context.push('/groups/${group.id}'),
                  child: const Text('Open'),
                )
              else if (!group.isOpenJoin)
                const Text(
                  'Invite only',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                )
              else
                FilledButton(
                  onPressed: () => _join(context, ref),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: DesignTokens.space4,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Join'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _join(BuildContext context, WidgetRef ref) async {
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return;
    try {
      await ref.read(groupRepositoryProvider).addMember(
            groupId: group.id,
            userUid: currentUser.uid,
            currentUid: currentUser.uid,
          );
      ref.invalidate(discoverGroupsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Joined ${group.name}')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not join group. Please try again.')),
        );
      }
    }
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(DesignTokens.space6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 56, color: cs.onSurfaceVariant),
            const SizedBox(height: DesignTokens.space4),
            Text(title, style: theme.textTheme.titleLarge),
            const SizedBox(height: DesignTokens.space2),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: DesignTokens.space5),
              FilledButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.group_add_rounded, size: 18),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
