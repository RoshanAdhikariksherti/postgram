import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/channels/repositories/channel_repository.dart';
import 'package:postgram/shared/models/channel_model.dart';

/// Live set of channel ids the signed-in user is subscribed to, so the list can
/// show an accurate Subscribe / Subscribed state per tile (and unsubscribe).
final _subscribedChannelIdsProvider = StreamProvider.autoDispose
    .family<Set<String>, String>((ref, uid) {
  if (uid.isEmpty) return Stream.value(const <String>{});
  return ref.watch(channelRepositoryProvider).streamSubscribedChannelIds(uid);
});

class ChannelsScreen extends ConsumerWidget {
  const ChannelsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.bar,
        title: const AppBarTitleWithLogo(child: Text('Channels')),
        actions: [
          IconButton(
            icon: const Icon(Icons.search_rounded),
            tooltip: 'Search channels',
            onPressed: () => context.push('/channels/search'),
          ),
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: 'Create channel',
            onPressed: () => context.push('/channels/create'),
          ),
          const SizedBox(width: DesignTokens.space2),
        ],
      ),
      body: StreamBuilder<List<ChannelModel>>(
        stream: ref.watch(channelRepositoryProvider).streamChannels(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator(color: p.brand));
          }
          if (snapshot.hasError) {
            return _empty(
              context,
              Icons.cloud_off_outlined,
              'Channels unavailable',
              'Something went wrong while loading channels. Please try again.',
              showCreate: false,
            );
          }
          final channels = snapshot.data ?? [];
          if (channels.isEmpty) {
            return _empty(
              context,
              Icons.podcasts_outlined,
              'No channels yet',
              'Create a broadcast channel to get started',
            );
          }
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  vertical: DesignTokens.space2,
                ),
                itemCount: channels.length,
                separatorBuilder: (context, index) => Divider(
                  height: DesignTokens.hairline,
                  thickness: DesignTokens.hairline,
                  color: p.border,
                  indent: DesignTokens.space6 + 6,
                ),
                itemBuilder: (context, index) =>
                    _ChannelTile(channel: channels[index]),
              ),
            ),
          );
        },
      ),
    );
  }

  static Widget _empty(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle, {
    bool showCreate = true,
  }) {
    final p = context.palette;
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(DesignTokens.space6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 56, color: p.textMuted),
              const SizedBox(height: DesignTokens.space4),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: p.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: DesignTokens.space2),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: p.textSecondary,
                ),
              ),
              if (showCreate) ...[
                const SizedBox(height: DesignTokens.space5),
                FilledButton.icon(
                  onPressed: () => context.go('/channels/create'),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.brand,
                    foregroundColor: p.onBrand,
                  ),
                  icon: const Icon(Icons.campaign_rounded, size: 18),
                  label: const Text('Create a channel'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ChannelTile extends ConsumerWidget {
  const _ChannelTile({required this.channel});

  final ChannelModel channel;

  Future<void> _toggleSubscribe(
    BuildContext context,
    WidgetRef ref,
    bool subscribed,
  ) async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (subscribed) {
        await ref
            .read(channelRepositoryProvider)
            .unsubscribeChannel(channelId: channel.id, userUid: uid);
        messenger.showSnackBar(
          SnackBar(content: Text('Unsubscribed from ${channel.name}')),
        );
      } else {
        await ref
            .read(channelRepositoryProvider)
            .subscribeChannel(channelId: channel.id, userUid: uid);
        messenger.showSnackBar(
          SnackBar(content: Text('Subscribed to ${channel.name}')),
        );
      }
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not update subscription: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final theme = Theme.of(context);
    final c = channel;
    final hasPhoto = (c.photoUrl ?? '').isNotEmpty;
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid ?? '';
    final subscribedIds = ref.watch(_subscribedChannelIdsProvider(uid)).valueOrNull;
    final subscribed = subscribedIds != null && subscribedIds.contains(c.id);

    return InkWell(
      onTap: () => context.push('/channel/${c.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.space4,
          vertical: DesignTokens.space3,
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: p.brandSoft,
              backgroundImage: hasPhoto ? NetworkImage(c.photoUrl!) : null,
              child: hasPhoto
                  ? null
                  : Icon(Icons.campaign_rounded, color: p.brand),
            ),
            const SizedBox(width: DesignTokens.space3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: p.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '@${c.channelUsername} · ${_compact(c.subscribersCount)} subscribers',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: DesignTokens.space2),
            if (c.isPrivate)
              Chip(
                avatar: Icon(Icons.lock_outline, size: 16, color: p.textSecondary),
                label: Text('Private', style: TextStyle(color: p.textSecondary)),
                visualDensity: VisualDensity.compact,
                backgroundColor: p.subtle,
                side: BorderSide(color: p.border),
              )
            else if (subscribed)
              OutlinedButton.icon(
                onPressed: () => _toggleSubscribe(context, ref, true),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  foregroundColor: p.textSecondary,
                  side: BorderSide(color: p.border),
                ),
                icon: const Icon(Icons.check_rounded, size: 16),
                label: const Text('Subscribed'),
              )
            else
              OutlinedButton(
                onPressed: () => _toggleSubscribe(context, ref, false),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  foregroundColor: p.brand,
                  side: BorderSide(color: p.brand),
                ),
                child: const Text('Subscribe'),
              ),
          ],
        ),
      ),
    );
  }
}

String _compact(int n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
  return '$n';
}
