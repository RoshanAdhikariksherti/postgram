import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/posts/repositories/post_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/shared/models/comment_model.dart';
import 'package:postgram/shared/models/post_model.dart' as shared;
import 'package:postgram/core/theme/design_tokens.dart';

/// Profile Replies Screen matching a (70).png
/// Real data: the user's replies stream, each with its embedded original post.
class ProfileRepliesScreen extends ConsumerStatefulWidget {
  final String uid;

  const ProfileRepliesScreen({super.key, this.uid = ''});

  @override
  ConsumerState<ProfileRepliesScreen> createState() =>
      _ProfileRepliesScreenState();
}

final _originalPostProvider = FutureProvider.family<shared.PostModel?, String>((
  ref,
  postId,
) {
  if (postId.isEmpty) return Future.value(null);
  return ref.watch(postRepositoryProvider).getSharedPost(postId);
});

class _ProfileRepliesScreenState extends ConsumerState<ProfileRepliesScreen> {
  String _uid = '';

  @override
  void initState() {
    super.initState();
    _uid = widget.uid.isNotEmpty
        ? widget.uid
        : ref.read(authRepositoryProvider).currentUser?.uid ?? '';
  }

  String _relTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${time.day}/${time.month}/${time.year}';
  }

  @override
  Widget build(BuildContext context) {
    final repliesAsync = ref.watch(profileRepliesProvider(_uid));
    final profile = ref.watch(profileStreamProvider(_uid)).value;

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: context.palette.textPrimary,
          ),
          onPressed: () => context.pop(),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                profile?.displayNameOrUsername ?? '',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                color: context.palette.textPrimary,
              ),
            ),
            ),
            if (profile?.isVerified ?? false) ...[
              SizedBox(width: 6),
              Icon(Icons.verified, size: 18, color: context.palette.brand),
            ],
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(Icons.more_horiz, color: context.palette.textPrimary),
            onPressed: () => context.push('/profile/$_uid'),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(
            27 + 15 * 1.4 * MediaQuery.textScalerOf(context).scale(1.0),
          ),
          child: Container(
            color: context.palette.surface,
            child: Row(
              children: [
                _tab('Posts', false, '/profile/$_uid'),
                _tab('Replies', true, ''),
                _tab('Media', false, '/profile/$_uid/media'),
              ],
            ),
          ),
        ),
      ),
      body: repliesAsync.when(
        loading: () => Center(
          child: CircularProgressIndicator(color: context.palette.brand),
        ),
        error: (e, _) => Center(
          child: Text(
            'Could not load replies.',
            style: TextStyle(color: context.palette.textSecondary),
          ),
        ),
        data: (replies) {
          if (replies.isEmpty) {
            return Center(
              child: Text(
                'No replies yet.',
                style: TextStyle(color: context.palette.textSecondary),
              ),
            );
          }
          return Stack(
            children: [
              ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                itemCount: replies.length,
                separatorBuilder: (_, __) => const SizedBox(height: 16),
                itemBuilder: (context, index) =>
                    _buildReplyCard(replies[index]),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _tab(String label, bool isSelected, String route) {
    return Expanded(
      child: InkWell(
        onTap: isSelected ? null : () => context.go(route),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? context.palette.brand
                      : context.palette.textSecondary,
                ),
              ),
            ),
            Container(
              height: 3,
              decoration: BoxDecoration(
                color: isSelected ? context.palette.brand : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReplyCard(CommentModel reply) {
    return GestureDetector(
      onTap: () => context.push('/post/${reply.postId}'),
      child: Container(
        padding: EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.palette.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x06000000),
              blurRadius: 10,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Author reply row
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: context.palette.brand,
                  backgroundImage: (reply.authorPhotoUrl ?? '').isNotEmpty
                      ? CachedNetworkImageProvider(reply.authorPhotoUrl!)
                      : null,
                  child: (reply.authorPhotoUrl ?? '').isNotEmpty
                      ? null
                      : Text(
                          reply.authorDisplayName.isNotEmpty
                              ? reply.authorDisplayName[0]
                              : '?',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                ),
                const SizedBox(width: 10),
                Text(
                  reply.displayNameOrUsername,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: context.palette.textPrimary,
                  ),
                ),
                SizedBox(width: 6),
                Text(
                  '• ${_relTime(reply.createdAt)}',
                  style: TextStyle(
                    fontSize: 13,
                    color: context.palette.textMuted,
                  ),
                ),
              ],
            ),
            SizedBox(height: 8),
            Text(
              reply.content,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: context.palette.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            _OriginalPostCard(postId: reply.postId, relTime: _relTime),
          ],
        ),
      ),
    );
  }
}

class _OriginalPostCard extends ConsumerWidget {
  final String postId;
  final String Function(DateTime) relTime;

  const _OriginalPostCard({required this.postId, required this.relTime});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final originalAsync = ref.watch(_originalPostProvider(postId));
    final post = originalAsync.value;

    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.palette.border),
      ),
      child: post == null
          ? SizedBox(
              height: 40,
              child: Center(
                child: Text(
                  'View original post',
                  style: TextStyle(
                    fontSize: 13,
                    color: context.palette.textSecondary,
                  ),
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 12,
                      backgroundColor: context.palette.border,
                      backgroundImage: (post.authorPhotoUrl ?? '').isNotEmpty
                          ? CachedNetworkImageProvider(post.authorPhotoUrl!)
                          : null,
                      child: (post.authorPhotoUrl ?? '').isNotEmpty
                          ? null
                          : Text(
                              post.authorDisplayName.isNotEmpty
                                  ? post.authorDisplayName[0].toUpperCase()
                                  : '?',
                              style: TextStyle(
                                fontSize: 10,
                                color: context.palette.textSecondary,
                              ),
                            ),
                    ),
                    SizedBox(width: 8),
                    Text(
                      post.displayNameOrUsername,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: context.palette.textPrimary,
                      ),
                    ),
                    SizedBox(width: 4),
                    Text(
                      '• ${relTime(post.createdAt)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.palette.textMuted,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                if (post.content.isNotEmpty) ...[
                  Text(
                    post.content,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: context.palette.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
                if (post.mediaUrls.isNotEmpty) ...[
                  SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: CachedNetworkImage(
                      imageUrl: post.mediaUrls.first,
                      height: 140,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => Container(
                        height: 140,
                        color: context.palette.border,
                        child: Icon(
                          Icons.image_rounded,
                          size: 48,
                          color: context.palette.textMuted,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    _counter(
                      context,
                      Icons.chat_bubble_outline_rounded,
                      post.commentsCount,
                    ),
                    const SizedBox(width: 16),
                    _counter(
                      context,
                      Icons.favorite_border_rounded,
                      post.likesCount,
                    ),
                    const SizedBox(width: 16),
                    _counter(context, Icons.repeat_rounded, post.repostsCount),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _counter(BuildContext context, IconData icon, int count) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: context.palette.textSecondary),
        SizedBox(width: 4),
        Text(
          '$count',
          style: TextStyle(fontSize: 12, color: context.palette.textSecondary),
        ),
      ],
    );
  }
}
