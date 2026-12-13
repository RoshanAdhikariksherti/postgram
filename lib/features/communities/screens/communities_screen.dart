import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/design_system/components/postgram_nav_bar.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/communities/repositories/community_repository.dart';
import 'package:postgram/shared/models/community_model.dart';

class CommunitiesScreen extends ConsumerWidget {
  const CommunitiesScreen({super.key, this.topic});

  final String? topic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: AppBarTitleWithLogo(child: Text(topic == null ? 'Communities' : '#$topic')),
        actions: [
          IconButton(
            icon: const Icon(Icons.mail_outline_rounded),
            tooltip: 'Group invitations',
            onPressed: () => context.push('/communities/invitations'),
          ),
          IconButton(
            icon: const Icon(Icons.explore_outlined),
            tooltip: 'Discover communities',
            onPressed: () => context.push('/communities/discover'),
          ),
          IconButton(
            icon: const Icon(Icons.insights_rounded),
            tooltip: 'Community activity',
            onPressed: () => context.push('/communities/activity'),
          ),
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: 'Create community',
            onPressed: () => context.go('/communities/create'),
          ),
          const SizedBox(width: DesignTokens.space2),
        ],
      ),
      body: StreamBuilder<List<CommunityModel>>(
        stream: ref.watch(communityRepositoryProvider).streamCommunities(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _empty(
              context,
              Icons.cloud_off_outlined,
              'Communities unavailable',
              '${snapshot.error}',
            );
          }
          final allCommunities = snapshot.data ?? [];
          final communities = topic == null
              ? allCommunities
              : allCommunities
                  .where((community) => community.topics.any(
                      (value) => value.toLowerCase() == topic!.toLowerCase()))
                  .toList();
          if (communities.isEmpty) {
            return _empty(
              context,
              Icons.diversity_3_outlined,
              topic == null
                  ? 'No public communities yet'
                  : 'No communities for #$topic',
              topic == null
                  ? 'Create a community around your interests'
                  : 'Try another topic or create a community for this interest.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: DesignTokens.space2),
            itemCount: communities.length,
            separatorBuilder: (context, index) => Divider(
              height: DesignTokens.hairline,
              thickness: DesignTokens.hairline,
              color: theme.colorScheme.outlineVariant,
              indent: DesignTokens.space6 + 6,
            ),
            itemBuilder: (context, index) {
              final c = communities[index];
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: DesignTokens.space4,
                  vertical: DesignTokens.space1,
                ),
                leading: CircleAvatar(
                  radius: 24,
                  backgroundColor: theme.colorScheme.primary.withValues(
                    alpha: 0.15,
                  ),
                  backgroundImage: (c.bannerUrl ?? '').isNotEmpty
                      ? NetworkImage(c.bannerUrl!)
                      : null,
                  child: (c.bannerUrl ?? '').isEmpty
                      ? Icon(
                          Icons.hub_rounded,
                          color: theme.colorScheme.primary,
                        )
                      : null,
                ),
                title: Text(
                  c.name,
                  style: theme.textTheme.labelLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${c.memberUids.length} members',
                      style: theme.textTheme.bodySmall,
                    ),
                    if (c.topics.isNotEmpty)
                      Text(
                        c.topics.take(3).map((t) => '#$t').join('  '),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
                trailing: _membershipAction(context, ref, c),
              );
            },
          );
        },
      ),
      bottomNavigationBar: const PostgramNavHost(activeIndex: 0),
    );
  }

  Widget _membershipAction(
      BuildContext context, WidgetRef ref, CommunityModel community) {
    final userUid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (userUid == null) {
      return OutlinedButton(
        onPressed: () => context.go('/login'),
        child: const Text('Sign in'),
      );
    }
    if (community.memberUids.contains(userUid)) {
      return OutlinedButton(
        onPressed: () =>
            context.push('/communities/${Uri.encodeComponent(community.id)}'),
        child: const Text('Open'),
      );
    }
    final repository = ref.read(communityRepositoryProvider);
    return StreamBuilder<bool>(
      stream: repository.streamJoinRequest(community.id, userUid),
      builder: (context, snapshot) {
        final pending = snapshot.data == true;
        return OutlinedButton(
          onPressed: () async {
            try {
              if (pending) {
                await repository.cancelJoinRequest(community.id, userUid);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Join request cancelled.')));
                }
              } else {
                final requiresApproval = await repository.joinCommunity(
                  communityId: community.id,
                  userUid: userUid,
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(requiresApproval
                        ? 'Join request sent for ${community.name}.'
                        : 'You joined ${community.name}.'),
                  ));
                }
              }
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Could not update community membership.')));
              }
            }
          },
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36)),
          child: Text(pending ? 'Requested' : 'Join'),
        );
      },
    );
  }

  Widget _empty(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
  ) {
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
            const SizedBox(height: DesignTokens.space5),
            FilledButton.icon(
              onPressed: () => context.go('/communities/create'),
              icon: const Icon(Icons.diversity_3_rounded, size: 18),
              label: const Text('Create a community'),
            ),
          ],
        ),
      ),
    );
  }
}
