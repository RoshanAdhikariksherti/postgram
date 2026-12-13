import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/channels/repositories/channel_repository.dart';
import 'package:postgram/shared/models/channel_model.dart';

/// ============================================================================
/// HOME CHANNELS SECTION
/// ============================================================================
///
/// Replaces the old "Reels" entry in the Home feed tabs. Tapping a channel
/// card (or the "Channels" tab) opens this section inline on Home:
///
///   1. a "Channels" header with a "See all" shortcut to `/channels`,
///   2. a horizontally scrollable category rail (All, Travel, Lifestyle ...),
///   3. the channels filtered by the selected category, laid out as
///      full-width cards (the Discover tab used horizontal cards).
///
/// The category rail and the list both track [_selectedCategory], and every
/// card opens `/channel/{id}` — the only persistence layer involved is
/// `ChannelRepository.streamChannels()`.
///
/// ============================================================================

final _homeChannelsProvider = StreamProvider.autoDispose<List<ChannelModel>>((
  ref,
) {
  return ref.watch(channelRepositoryProvider).streamChannels();
});

/// Channel categories shown in the horizontal rail on the Home tab.
const List<(String, IconData)> homeChannelCategories = [
  ('All', Icons.explore_rounded),
  ('Travel', Icons.flight_takeoff_rounded),
  ('Lifestyle', Icons.favorite_rounded),
  ('Food', Icons.restaurant_rounded),
  ('Technology', Icons.computer_rounded),
  ('Art', Icons.palette_rounded),
  ('Gaming', Icons.sports_esports_rounded),
  ('Music', Icons.music_note_rounded),
  ('Sports', Icons.sports_soccer_rounded),
  ('Education', Icons.school_rounded),
  ('Blog', Icons.article_rounded),
  ('Vlog', Icons.videocam_rounded),
];

/// Normalizes the freeform `category` stored on a channel document.
String homeChannelCategoryOf(ChannelModel channel) =>
    normalizeChannelCategory(channel.category);

/// Lets the "Channels" feed tab scroll straight to this section.
final GlobalKey homeChannelsKey = GlobalKey();

class HomeChannelsSection extends ConsumerStatefulWidget {
  const HomeChannelsSection({super.key});

  @override
  ConsumerState<HomeChannelsSection> createState() => _HomeChannelsSection();
}

class _HomeChannelsSection extends ConsumerState<HomeChannelsSection> {
  String _selectedCategory = 'All';

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final channelsAsync = ref.watch(_homeChannelsProvider);

    // Only show categories that actually have public channels.
    final liveCategories =
        channelsAsync.valueOrNull
            ?.where((c) => !c.isPrivate)
            .map(homeChannelCategoryOf)
            .toSet() ??
        <String>{};
    final categoryRail = [
      for (final entry in homeChannelCategories)
        if (entry.$1 == 'All' || liveCategories.contains(entry.$1)) entry,
    ];
    if (_selectedCategory != 'All' &&
        !categoryRail.any((e) => e.$1 == _selectedCategory)) {
      _selectedCategory = 'All';
    }

    return Container(
      color: palette.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              DesignTokens.space4,
              DesignTokens.space3,
              DesignTokens.space2,
              DesignTokens.space1,
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(DesignTokens.space1),
                  decoration: BoxDecoration(
                    color: palette.brand.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                  ),
                  child: Icon(
                    Icons.campaign_rounded,
                    size: 16,
                    color: palette.brand,
                  ),
                ),
                const SizedBox(width: DesignTokens.space2),
                Text(
                  'Channels',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => context.push('/channels'),
                  style: TextButton.styleFrom(
                    foregroundColor: palette.brand,
                    minimumSize: const Size(64, 40),
                  ),
                  child: const Text('See all'),
                ),
              ],
            ),
          ),
          // Category rail (horizontally scrollable).
          SizedBox(
            height: 42,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: DesignTokens.space4,
                vertical: DesignTokens.space1,
              ),
              itemCount: categoryRail.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(width: DesignTokens.space2),
              itemBuilder: (context, index) {
                final (label, icon) = categoryRail[index];
                final selected = _selectedCategory == label;
                return ChoiceChip(
                  selected: selected,
                  showCheckmark: false,
                  avatar: Icon(
                    icon,
                    size: 16,
                    color: selected ? palette.onBrand : palette.brand,
                  ),
                  label: Text(label),
                  labelStyle: TextStyle(
                    fontSize: DesignTokens.fontCaption - 0.5,
                    fontWeight: FontWeight.w600,
                    color: selected ? palette.onBrand : palette.textPrimary,
                  ),
                  backgroundColor: palette.surface,
                  selectedColor: palette.brand,
                  side: BorderSide(
                    color: selected ? palette.brand : palette.border,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: DesignTokens.space3,
                    vertical: 2,
                  ),
                  onSelected: (_) => setState(() => _selectedCategory = label),
                );
              },
            ),
          ),
          channelsAsync.when(
            loading: () => const _Skeleton(),
            error: (error, _) => _Error(
              message: 'Channels could not be loaded.',
              onRetry: () => ref.invalidate(_homeChannelsProvider),
            ),
            data: (channels) {
              final visible = channels
                  .where((c) => !c.isPrivate)
                  .where(
                    (c) =>
                        _selectedCategory == 'All' ||
                        homeChannelCategoryOf(c) == _selectedCategory,
                  )
                  .toList();
              if (visible.isEmpty) {
                return _Error(
                  message: _selectedCategory == 'All'
                      ? 'No public creator channels yet.'
                      : 'No ${_selectedCategory.toLowerCase()} channels yet.',
                );
              }
              return Column(
                children: [
                  const SizedBox(height: DesignTokens.space2),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: DesignTokens.space4,
                    ),
                    child: Column(
                      children: [
                        for (int i = 0; i < visible.length; i++)
                          Padding(
                            padding: EdgeInsets.only(
                              bottom: i == visible.length - 1
                                  ? 0
                                  : DesignTokens.space2,
                            ),
                            child: _ChannelCard(
                              channel: visible[i],
                              onTap: () =>
                                  context.push('/channel/${visible[i].id}'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.all(DesignTokens.space4),
      child: Column(
        children: List.generate(
          3,
          (i) => Padding(
            padding: EdgeInsets.only(bottom: i == 2 ? 0 : DesignTokens.space2),
            child: Container(
              height: 74,
              decoration: BoxDecoration(
                color: palette.skeleton.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Error extends StatelessWidget {
  const _Error({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.all(DesignTokens.space4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: palette.textMuted,
                fontSize: DesignTokens.fontCaption,
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: palette.brand,
                minimumSize: const Size(56, 32),
              ),
              child: const Text('Retry'),
            ),
        ],
      ),
    );
  }
}

class _ChannelCard extends StatelessWidget {
  const _ChannelCard({required this.channel, required this.onTap});

  final ChannelModel channel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final category = homeChannelCategoryOf(channel);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(DesignTokens.space3),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Center(
                  child: SizedBox(
                    width: 38,
                    height: 38,
                    child: CircleAvatar(
                      backgroundColor: palette.brand.withValues(alpha: 0.14),
                      backgroundImage: (channel.photoUrl ?? '').isNotEmpty
                          ? NetworkImage(channel.photoUrl!)
                          : null,
                      child: (channel.photoUrl ?? '').isEmpty
                          ? Icon(
                              Icons.campaign_rounded,
                              size: 19,
                              color: palette.brand,
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: DesignTokens.space2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        channel.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: DesignTokens.fontBodySm,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '$category · @${channel.channelUsername}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textMuted,
                          fontSize: DesignTokens.fontMicro,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: DesignTokens.space2),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: palette.brandSoft,
                    borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                  ),
                  child: Text(
                    category,
                    style: TextStyle(
                      color: palette.brand,
                      fontSize: DesignTokens.fontMicro,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: DesignTokens.space2),
                Expanded(
                  child: Text(
                    '${channel.subscribersCount} followers · View posts',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: DesignTokens.fontMicro,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Latest visible post of [channelId], surfaced inline on its card.
class HomeChannelLatestPost extends StatelessWidget {
  const HomeChannelLatestPost({
    super.key,
    required this.channelId,
    this.height = 44,
  });

  final String channelId;
  final double height;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final postStream = FirebaseFirestore.instance
        .collection('channels')
        .doc(channelId)
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .limit(1)
        .snapshots();
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: postStream,
      builder: (context, snapshot) {
        final post = snapshot.data?.docs.firstOrNull?.data();
        final content = (post?['content'] as String?)?.trim() ?? '';
        if (content.isEmpty) return const SizedBox.shrink();
        return SizedBox(
          height: height,
          child: Text(
            content,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: DesignTokens.fontCaption,
              height: 1.3,
            ),
          ),
        );
      },
    );
  }
}
