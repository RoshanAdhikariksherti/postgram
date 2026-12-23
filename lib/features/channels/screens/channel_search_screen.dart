import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/channels/repositories/channel_repository.dart';
import 'package:postgram/shared/models/channel_model.dart';

/// Live Channel Search — streams real channels from Firestore, filters by query
/// and category/type, sorts, and supports real subscribe/unsubscribe actions.
class ChannelSearchScreen extends ConsumerStatefulWidget {
  const ChannelSearchScreen({super.key});

  @override
  ConsumerState<ChannelSearchScreen> createState() =>
      _ChannelSearchScreenState();
}

class _ChannelSearchScreenState extends ConsumerState<ChannelSearchScreen> {
  final TextEditingController _query = TextEditingController();
  String _filter = 'All';
  String _sort = 'Most Relevant';
  final Map<String, bool> _followOverrides = {};
  final Set<String> _pending = {};

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _toggleSubscribe(ChannelModel channel, bool wasFollowing) async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      context.go('/login');
      return;
    }
    if (_pending.contains(channel.id)) return;
    setState(() {
      _pending.add(channel.id);
      _followOverrides[channel.id] = !wasFollowing;
    });
    try {
      final repo = ref.read(channelRepositoryProvider);
      if (wasFollowing) {
        await repo.unsubscribeChannel(channelId: channel.id, userUid: uid);
      } else {
        await repo.subscribeChannel(channelId: channel.id, userUid: uid);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _followOverrides[channel.id] = wasFollowing);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update subscription: $e')),
      );
    } finally {
      if (mounted) setState(() => _pending.remove(channel.id));
    }
  }

  List<ChannelModel> _filterAndSort(List<ChannelModel> channels) {
    final q = _query.text.trim().toLowerCase();
    var list = channels.where((c) {
      if (_filter == 'Public' && c.isPrivate) return false;
      if (_filter == 'Private' && !c.isPrivate) return false;
      if (_filter == 'Popular' && c.subscribersCount < 10) return false;
      if (q.isEmpty) return true;
      return c.name.toLowerCase().contains(q) ||
          c.channelUsername.toLowerCase().contains(q) ||
          (c.description ?? '').toLowerCase().contains(q) ||
          (c.category ?? '').toLowerCase().contains(q);
    }).toList();

    if (_sort == 'Most Subscribers') {
      list.sort((a, b) => b.subscribersCount.compareTo(a.subscribersCount));
    } else if (_sort == 'Newest') {
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(channelRepositoryProvider);
    final channelsStream = repo.streamChannels();
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid ?? '';
    final subscribedStream = repo.streamSubscribedChannelIds(uid);

    return Pk.page(
      context: context,
      title: 'Search Channels',
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: context.palette.surface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(Icons.search_rounded,
                  color: context.palette.textSecondary
                      .withValues(alpha: 0.72),
                  size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _query,
                  style: TextStyle(
                      color: context.palette.textPrimary,
                      fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: 'Search channels by name, @handle, or topic...',
                    hintStyle: TextStyle(
                        color: context.palette.textSecondary
                            .withValues(alpha: 0.72),
                        fontSize: 13),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                ),
              ),
              if (_query.text.isNotEmpty)
                GestureDetector(
                  onTap: () => setState(() => _query.clear()),
                  child: Icon(Icons.close_rounded,
                      color: context.palette.textSecondary
                          .withValues(alpha: 0.72),
                      size: 18),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['All', 'Public', 'Popular', 'Private']
                .map((f) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChips(
                        options: [f],
                        selected: _filter,
                        onSelected: (v) => setState(() => _filter = v),
                      ),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 12),
        StreamBuilder<List<ChannelModel>>(
          stream: channelsStream,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final results = _filterAndSort(snapshot.data ?? const []);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('${results.length} channels',
                        style: TextStyle(
                            color: context.palette.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800)),
                    const Spacer(),
                    PopupMenuButton<String>(
                      onSelected: (v) => setState(() => _sort = v),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                            value: 'Most Relevant', child: Text('Most Relevant')),
                        PopupMenuItem(
                            value: 'Most Subscribers',
                            child: Text('Most Subscribers')),
                        PopupMenuItem(value: 'Newest', child: Text('Newest')),
                      ],
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: context.palette.surface,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_sort,
                                style: const TextStyle(
                                    color: Pk.violet,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700)),
                            const SizedBox(width: 4),
                            const Icon(Icons.keyboard_arrow_down_rounded,
                                size: 15, color: Pk.violet),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (results.isEmpty)
                  PkCard(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Center(
                        child: Text(
                          'No matching channels found.',
                          style: TextStyle(
                            color:
                                context.palette.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  StreamBuilder<Set<String>>(
                    stream: subscribedStream,
                    builder: (context, subSnap) {
                      final subscribedIds = subSnap.data ?? const <String>{};
                      return Column(
                        children: [
                          for (final channel in results) ...[
                            _channelCard(
                              channel,
                              isFollowing: _followOverrides[channel.id] ??
                                  subscribedIds.contains(channel.id),
                            ),
                            const SizedBox(height: 8),
                          ],
                        ],
                      );
                    },
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _channelCard(ChannelModel channel, {required bool isFollowing}) {
    final isPending = _pending.contains(channel.id);
    final meta = [
      '${channel.subscribersCount} subscribers',
      if ((channel.category ?? '').isNotEmpty) channel.category!,
    ].join(' • ');

    return InkWell(
      onTap: () => context.push('/channel/${Uri.encodeComponent(channel.id)}'),
      borderRadius: BorderRadius.circular(16),
      child: PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                      shape: BoxShape.circle, gradient: Pk.brandGradient),
                  child: Center(
                    child: Text(
                      (channel.name.isNotEmpty ? channel.name[0] : 'C')
                          .toUpperCase(),
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(channel.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: context.palette.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700)),
                      Text('@${channel.channelUsername} · $meta',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: context.palette.textSecondary,
                              fontSize: 11.5)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: isPending ? null : () => _toggleSubscribe(channel, isFollowing),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isFollowing
                        ? context.palette.surface
                        : Pk.violet,
                    foregroundColor: isFollowing ? Pk.violet : Colors.white,
                    elevation: 0,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999)),
                  ),
                  child: Text(isFollowing ? 'Following' : 'Follow',
                      style: const TextStyle(
                          fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            if ((channel.description ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                channel.description!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
