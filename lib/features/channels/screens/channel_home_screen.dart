import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/channels/repositories/channel_repository.dart';
import 'package:postgram/shared/models/channel_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// CHANNEL HOME
/// ============================================================================
///
/// Real channel profile backed by `channels/{channelId}` with its posts from
/// `channels/{channelId}/posts`. Join/leave goes through the channel
/// repository transaction; only administrators see compose/settings actions.
/// ============================================================================

class ChannelHomeScreen extends ConsumerStatefulWidget {
  const ChannelHomeScreen({super.key, this.channelId});

  final String? channelId;

  @override
  ConsumerState<ChannelHomeScreen> createState() => _ChannelHomeScreenState();
}

class ChannelPost {
  const ChannelPost({
    required this.id,
    required this.content,
    this.mediaUrl,
    this.publisherUid = '',
    this.viewsCount = 0,
    this.createdAt,
  });

  final String id;
  final String content;
  final String? mediaUrl;
  final String publisherUid;
  final int viewsCount;
  final DateTime? createdAt;

  static ChannelPost fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final rawCreatedAt = data['createdAt'];
    DateTime? createdAt;
    if (rawCreatedAt is Timestamp) {
      createdAt = rawCreatedAt.toDate();
    } else if (rawCreatedAt is String) {
      createdAt = DateTime.tryParse(rawCreatedAt);
    }
    return ChannelPost(
      id: doc.id,
      content: (data['content'] ?? '').toString(),
      mediaUrl: (data['mediaUrl'] as String?)?.isNotEmpty == true
          ? data['mediaUrl'] as String
          : null,
      publisherUid: (data['publisherUid'] ?? '').toString(),
      viewsCount: (data['viewsCount'] as num?)?.toInt() ?? 0,
      createdAt: createdAt,
    );
  }
}

class _ChannelHomeScreenState extends ConsumerState<ChannelHomeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 3, vsync: this);
  bool _busy = false;

  String get _id => widget.channelId ?? '';

  ChannelRepository get _repository => ref.read(channelRepositoryProvider);

  Stream<List<ChannelPost>> _postStream() {
    return FirebaseFirestore.instance
        .collection('channels')
        .doc(_id)
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(ChannelPost.fromDoc).toList());
  }

  bool _isAdmin(ChannelModel channel, String? uid) =>
      uid != null && channel.adminUids.contains(uid);

  Future<void> _toggleMembership(ChannelModel channel) async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null || _busy) return;
    setState(() => _busy = true);
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('channels')
          .doc(channel.id)
          .get();
      final members = List<String>.from(
          snapshot.data()?['subscriberUids'] as List? ?? [channel.ownerUid]);
      final isMember = members.contains(uid);
      if (isMember) {
        await _repository.unsubscribeChannel(
            channelId: channel.id, userUid: uid);
      } else {
        await _repository.subscribeChannel(channelId: channel.id, userUid: uid);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isMember
            ? 'You left ${channel.name}.'
            : 'You joined ${channel.name}.'),
      ));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update membership: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_id.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const AppBarTitleWithLogo(child: Text('Channel'))),
        body: const Center(child: Text('No channel selected.')),
      );
    }
    return StreamBuilder<ChannelModel?>(
      stream: _repository.streamChannel(_id),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const AppBarTitleWithLogo(child: Text('Channel'))),
            body: Center(
              child: Text('Could not load the channel: ${snapshot.error}'),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: Pk.violet)),
          );
        }
        final channel = snapshot.data;
        if (channel == null) {
          return Scaffold(
            appBar: AppBar(title: const AppBarTitleWithLogo(child: Text('Channel'))),
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.podcasts_outlined,
                      size: 52, color: context.palette.textMuted),
                  const SizedBox(height: 12),
                  const Text('This channel no longer exists.'),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => context.go('/channels'),
                    child: const Text('Browse channels'),
                  ),
                ],
              ),
            ),
          );
        }
        return _buildChannelPage(channel);
      },
    );
  }

  Widget _buildChannelPage(ChannelModel channel) {
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final isAdmin = _isAdmin(channel, uid);
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('channels')
          .doc(channel.id)
          .snapshots(),
      builder: (context, rawSnapshot) {
        final rawData = rawSnapshot.data?.data() ?? <String, dynamic>{};
        final members =
            List<String>.from(rawData['subscriberUids'] as List? ?? []);
        final isMember = uid != null &&
            (members.contains(uid) ||
                channel.adminUids.contains(uid) ||
                channel.ownerUid == uid);
        return Scaffold(
          backgroundColor: context.palette.background,
          appBar: AppBar(
            backgroundColor: context.palette.surface,
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            leading: IconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: Icon(Icons.arrow_back_rounded,
                  color: context.palette.textPrimary),
            ),
            titleSpacing: 0,
            title: Row(
              children: [
                CircleAvatar(
                  radius: 19,
                  backgroundColor:
                      context.palette.brandSoft,
                  backgroundImage: (channel.photoUrl ?? '').isNotEmpty
                      ? NetworkImage(channel.photoUrl!)
                      : null,
                  child: (channel.photoUrl ?? '').isEmpty
                      ? const Icon(Icons.podcasts_rounded,
                          color: Pk.violet, size: 20)
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(channel.name,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.palette.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          )),
                      Text(
                        '@${channel.channelUsername} · ${_compact(channel.subscribersCount)} subscribers',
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
            actions: [
              if (isAdmin)
                IconButton(
                  tooltip: 'Channel settings',
                  onPressed: () =>
                      context.push('/channel/${channel.id}/settings'),
                  icon: Icon(Icons.settings_outlined,
                      color: context.palette.textPrimary),
                ),
            ],
            bottom: TabBar(
              controller: _tab,
              labelColor: Pk.violet,
              unselectedLabelColor:
                  context.palette.textSecondary,
              indicatorColor: Pk.violet,
              indicatorWeight: 3,
              labelStyle:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              tabs: const [
                Tab(text: 'Posts'),
                Tab(text: 'Media'),
                Tab(text: 'About'),
              ],
            ),
          ),
          body: Pk.bodyFrame(
            child: TabBarView(
              controller: _tab,
              children: [
                _postsTab(channel, isMember: isMember, isAdmin: isAdmin),
                _mediaTab(),
                _aboutTab(channel),
              ],
            ),
          ),
          floatingActionButton: isAdmin
              ? FloatingActionButton.extended(
                  onPressed: () =>
                      context.push('/channel/${channel.id}/compose'),
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  label: const Text('Post'),
                )
              : null,
        );
      },
    );
  }

  // ------------------------------------------------------------------ posts
  Widget _postsTab(ChannelModel channel,
      {required bool isMember, required bool isAdmin}) {
    return StreamBuilder<List<ChannelPost>>(
      stream: _postStream(),
      builder: (context, snapshot) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            _joinCard(channel, isMember: isMember),
            const SizedBox(height: 12),
            if (snapshot.hasError)
              InfoNote(
                text: 'Could not load channel posts: ${snapshot.error}',
                icon: Icons.cloud_off_outlined,
              )
            else if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData)
              const Padding(
                padding: EdgeInsets.all(32),
                child:
                    Center(child: CircularProgressIndicator(color: Pk.violet)),
              )
            else if ((snapshot.data ?? []).isEmpty)
              _emptyPosts(channel, isAdmin)
            else
              for (final post in snapshot.data!) _postCard(channel, post),
          ],
        );
      },
    );
  }

  Widget _joinCard(ChannelModel channel, {required bool isMember}) {
    return PkCard(
      color: context.palette.brandSoft,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMember
                      ? 'You are subscribed to ${channel.name}.'
                      : 'Join ${channel.name} for new posts.',
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_compact(channel.subscribersCount)} subscribers'
                  '${channel.isPrivate ? ' · Private channel' : ' · Public channel'}',
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (!channel.isPrivate || isMember)
            _busy
                ? const SizedBox(
                    width: 34,
                    height: 34,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Pk.violet),
                  )
                : isMember
                    ? OutlinedButton(
                        onPressed: () => _confirmLeave(channel),
                        style: OutlinedButton.styleFrom(
                          foregroundColor:
                              context.palette.textSecondary,
                          side:
                              BorderSide(color: context.palette.border),
                          minimumSize: const Size(0, 38),
                        ),
                        child: const Text('Joined'),
                      )
                    : PrimaryButton(
                        label: 'Join',
                        icon: Icons.add_rounded,
                        onPressed: () => _toggleMembership(channel),
                      ),
          IconButton(
            tooltip: 'Copy channel link',
            onPressed: () async {
              await Clipboard.setData(
                  ClipboardData(text: '/channel/${channel.id}'));
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Channel link copied to clipboard')));
              }
            },
            icon: const Icon(Icons.share_rounded, color: Pk.violet, size: 19),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLeave(ChannelModel channel) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Leave ${channel.name}?'),
        content:
            const Text('You will stop receiving updates from this channel.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Leave', style: TextStyle(color: Pk.red)),
          ),
        ],
      ),
    );
    if (confirmed == true) await _toggleMembership(channel);
  }

  Widget _emptyPosts(ChannelModel channel, bool isAdmin) {
    return PkCard(
      child: Column(
        children: [
          const SizedBox(height: 8),
          Icon(Icons.article_outlined, size: 44, color: context.palette.textMuted),
          const SizedBox(height: 10),
          Text(
            'No posts yet',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isAdmin
                ? 'Share the first update with your subscribers.'
                : 'Posts from ${channel.name} will show up here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.palette.textSecondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          if (isAdmin) ...[
            const SizedBox(height: 14),
            PrimaryButton(
              label: 'Create First Post',
              icon: Icons.add_rounded,
              onPressed: () => context.push('/channel/${channel.id}/compose'),
            ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _postCard(ChannelModel channel, ChannelPost post) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PkCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor:
                      context.palette.brandSoft,
                  backgroundImage: (channel.photoUrl ?? '').isNotEmpty
                      ? NetworkImage(channel.photoUrl!)
                      : null,
                  child: (channel.photoUrl ?? '').isEmpty
                      ? const Icon(Icons.podcasts_rounded,
                          color: Pk.violet, size: 17)
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(channel.name,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: context.palette.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w700)),
                      Text(_when(post.createdAt),
                          style: TextStyle(
                            color:
                                context.palette.textSecondary,
                            fontSize: 11.5,
                          )),
                    ],
                  ),
                ),
                if (post.viewsCount > 0)
                  Row(
                    children: [
                      Icon(Icons.visibility_outlined,
                          size: 13,
                          color:
                              context.palette.textSecondary),
                      const SizedBox(width: 4),
                      Text(_compact(post.viewsCount),
                          style: TextStyle(
                            color:
                                context.palette.textSecondary,
                            fontSize: 11.5,
                          )),
                    ],
                  ),
              ],
            ),
            if (post.content.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                post.content,
                style: TextStyle(
                  color: context.palette.textPrimary,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
            ],
            if (post.mediaUrl != null) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Image.network(
                    post.mediaUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color:
                          context.palette.subtle,
                      child: Center(
                        child:
                            Icon(Icons.broken_image_outlined, color: context.palette.textMuted),
                      ),
                    ),
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return Container(
                        color: context.palette.subtle,
                        child: const Center(
                          child: CircularProgressIndicator(
                              color: Pk.violet, strokeWidth: 2),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ media
  Widget _mediaTab() {
    return StreamBuilder<List<ChannelPost>>(
      stream: _postStream(),
      builder: (context, snapshot) {
        final mediaPosts = (snapshot.data ?? [])
            .where((post) => post.mediaUrl != null)
            .toList();
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(
              child: CircularProgressIndicator(color: Pk.violet));
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: InfoNote(
                text: 'Could not load media: ${snapshot.error}',
                icon: Icons.cloud_off_outlined,
              ),
            ),
          );
        }
        if (mediaPosts.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: InfoNote(
                text: 'Photos and videos shared in this channel appear here.',
                icon: Icons.photo_library_outlined,
              ),
            ),
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
          ),
          itemCount: mediaPosts.length,
          itemBuilder: (context, index) => ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(
              mediaPosts[index].mediaUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                color: context.palette.subtle,
                child: Icon(Icons.broken_image_outlined, color: context.palette.textMuted),
              ),
            ),
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------------ about
  Widget _aboutTab(ChannelModel channel) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        PkCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('About this channel',
                  style: TextStyle(
                      color: context.palette.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(
                (channel.description ?? '').trim().isNotEmpty
                    ? channel.description!.trim()
                    : 'No description added yet.',
                style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 12.5,
                    height: 1.55),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        PkCard(
          child: Column(
            children: [
              _aboutRow(
                icon: Icons.alternate_email_rounded,
                label: 'Username',
                value: '@${channel.channelUsername}',
              ),
              const SizedBox(height: 10),
              _aboutRow(
                icon: channel.isPrivate
                    ? Icons.lock_rounded
                    : Icons.public_rounded,
                label: 'Visibility',
                value: channel.isPrivate ? 'Private' : 'Public',
              ),
              if (channel.category != null && channel.category!.isNotEmpty) ...[
                const SizedBox(height: 10),
                _aboutRow(
                  icon: Icons.category_outlined,
                  label: 'Category',
                  value: channel.category!,
                ),
              ],
              if (channel.website != null && channel.website!.isNotEmpty) ...[
                const SizedBox(height: 10),
                _aboutRow(
                  icon: Icons.link_rounded,
                  label: 'Website',
                  value: channel.website!,
                ),
              ],
              const SizedBox(height: 10),
              _aboutRow(
                icon: Icons.groups_rounded,
                label: 'Subscribers',
                value: _compact(channel.subscribersCount),
              ),
              const SizedBox(height: 10),
              _aboutRow(
                icon: Icons.calendar_month_rounded,
                label: 'Created',
                value: _date(channel.createdAt),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _aboutRow(
      {required IconData icon, required String label, required String value}) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Pk.violet),
        const SizedBox(width: 10),
        Text(label,
            style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: 12)),
        const Spacer(),
        Flexible(
          child: Text(value,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: context.palette.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  static String _compact(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  static String _when(DateTime? value) {
    if (value == null) return '';
    final diff = DateTime.now().difference(value);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes} min ago';
    if (diff.inDays < 1) return '${diff.inHours} h ago';
    if (diff.inDays < 7) return '${diff.inDays} d ago';
    return _date(value);
  }

  static String _date(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}
