import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/hashtags/repositories/hashtag_repository.dart';
import 'package:postgram/features/trending/models/trending_topic_model.dart';
import 'package:postgram/features/trending/repositories/trending_repository.dart';
import 'package:postgram/core/theme/design_tokens.dart';

class TrendingHashtagsScreen extends ConsumerStatefulWidget {
  const TrendingHashtagsScreen({super.key});

  @override
  ConsumerState<TrendingHashtagsScreen> createState() =>
      _TrendingHashtagsScreenState();
}

class _TrendingHashtagsScreenState
    extends ConsumerState<TrendingHashtagsScreen> {
  int _selectedFilterIndex = 0;
  bool _loading = true;
  String? _error;
  List<TrendingTopic> _topics = const [];
  final Set<String> _following = {};
  String? _uid;

  final _filters = [
    ('Global', Icons.public),
    ('Following', Icons.people_outline),
    ('Location', Icons.location_on_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _uid = ref.read(authRepositoryProvider).currentUser?.uid;
    _loadTopics();
  }

  Future<void> _loadTopics() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final topics = await ref
          .read(trendingRepositoryProvider)
          .fetchTrendingTopics(limit: 50);
      final uid = _uid;
      final followed = <String>{};
      if (uid != null) {
        final hashtagRepository = ref.read(hashtagRepositoryProvider);
        for (final topic in topics) {
          final name = topic.name.replaceAll('#', '');
          if (await hashtagRepository.isFollowingHashtag(name, uid)) {
            followed.add(name.toLowerCase());
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _topics = topics;
        _following
          ..clear()
          ..addAll(followed);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  Future<void> _toggleFollow(TrendingTopic topic) async {
    final uid = _uid;
    if (uid == null) {
      context.go('/login');
      return;
    }
    final name = topic.name.replaceAll('#', '').toLowerCase();
    final wasFollowing = _following.contains(name);
    setState(() {
      if (wasFollowing) {
        _following.remove(name);
      } else {
        _following.add(name);
      }
    });
    try {
      final repository = ref.read(hashtagRepositoryProvider);
      if (wasFollowing) {
        await repository.unfollowHashtag(name, uid);
      } else {
        await repository.followHashtag(name, uid);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (wasFollowing) {
          _following.add(name);
        } else {
          _following.remove(name);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update follow: $error')),
      );
    }
  }

  List<TrendingTopic> get _visibleTopics {
    if (_selectedFilterIndex == 1) {
      return _topics
          .where((topic) =>
              _following.contains(topic.name.replaceAll('#', '').toLowerCase()))
          .toList();
    }
    // Location-based filtering needs a location preference; do not imply one
    // has been applied when the app has no saved location setting.
    return _topics;
  }

  @override
  Widget build(BuildContext context) {
    const primaryViolet = Color(0xFF6425ED);
    final topics = _visibleTopics;

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded,
              color: context.palette.textPrimary, size: 20),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: AppBarTitleWithLogo(child: Text('Trending Hashtags',
            style: TextStyle(
                color: context.palette.textPrimary, fontSize: 18, fontWeight: FontWeight.w700))),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(Icons.search, color: context.palette.textPrimary, size: 24),
            onPressed: () => context.push('/search'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Wrap(
              spacing: 0,
              runSpacing: 8,
              children: List.generate(_filters.length, (index) {
                final selected = index == _selectedFilterIndex;
                final (label, icon) = _filters[index];
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: InkWell(
                    onTap: () => setState(() => _selectedFilterIndex = index),
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 15, vertical: 8),
                      decoration: BoxDecoration(
                        color: selected ? primaryViolet : Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: selected
                              ? Colors.transparent
                              : const Color(0xFFDDD9E8),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(icon,
                              size: 16,
                              color: selected ? Colors.white : context.palette.textPrimary),
                          const SizedBox(width: 6),
                          Text(label,
                              style: TextStyle(
                                  color: selected ? Colors.white : context.palette.textPrimary,
                                  fontSize: 13,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500)),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? _empty(
                        icon: Icons.cloud_off_outlined,
                        title: 'Could not load trending hashtags',
                        subtitle: _error!,
                        action: TextButton(
                            onPressed: _loadTopics, child: const Text('Retry')))
                    : topics.isEmpty
                        ? _empty(
                            icon: Icons.tag_rounded,
                            title: _selectedFilterIndex == 1
                                ? 'No followed hashtags yet'
                                : 'No trending hashtags yet',
                            subtitle: _selectedFilterIndex == 1
                                ? 'Follow a hashtag to see it in this list.'
                                : 'Hashtags from real posts will appear here.')
                        : RefreshIndicator(
                            onRefresh: _loadTopics,
                            child: ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                              itemCount: topics.length + 1,
                              itemBuilder: (context, index) {
                                if (index == topics.length) {
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: OutlinedButton(
                                      onPressed: () =>
                                          context.push('/trending'),
                                      child: const Text(
                                          'See More Trending Hashtags'),
                                    ),
                                  );
                                }
                                return _topicCard(topics[index]);
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _topicCard(TrendingTopic topic) {
    const violet = Color(0xFF6425ED);
    final muted = context.palette.textSecondary;
    final name = topic.name.replaceAll('#', '').toLowerCase();
    final isFollowing = _following.contains(name);
    final directionColor = topic.direction.color;
    return InkWell(
      onTap: () => context.push('/topic/${Uri.encodeComponent(name)}'),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2)),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                  color: const Color(0xFF1E1738),
                  borderRadius: BorderRadius.circular(8)),
              alignment: Alignment.center,
              child: Text('${topic.rank}',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 10),
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                  color: const Color(0xFFECE6F8),
                  borderRadius: BorderRadius.circular(24)),
              child: Icon(TrendingTopic.getPlaceholderIcon(topic.name),
                  color: violet, size: 23),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(topic.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: context.palette.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(topic.category.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: muted, fontSize: 11)),
                  const SizedBox(height: 3),
                  Text(
                      '${topic.postCount} ${topic.postCount == 1 ? 'post' : 'posts'}  ·  ${topic.engagementCount} interactions',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: muted, fontSize: 11)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            // Kept intrinsic-width but the label is clamped so a long "Following"
            // or a big system font scale can never push the row past the card.
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                InkWell(
                  onTap: () => _toggleFollow(topic),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    constraints: const BoxConstraints(maxWidth: 96),
                    decoration: BoxDecoration(
                      color:
                          isFollowing ? const Color(0xFFF1EEF9) : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: isFollowing
                              ? Colors.transparent
                              : const Color(0xFFDDD9E8)),
                    ),
                    child: Text(isFollowing ? 'Following' : 'Follow',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color:
                                isFollowing ? violet : context.palette.textPrimary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(height: 5),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(topic.direction.icon, size: 12, color: directionColor),
                  const SizedBox(width: 2),
                  Text(topic.direction.displayName,
                      style: TextStyle(color: directionColor, fontSize: 9)),
                ]),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? action,
  }) =>
      Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 42, color: const Color(0xFF6425ED)),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(color: context.palette.textSecondary)),
            if (action != null) action,
          ]),
        ),
      );
}
