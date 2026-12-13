import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/core/design_system/components/postgram_nav_bar.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:timeago/timeago.dart' as timeago;

/// Pinned Posts Screen — streams real pinned posts for the target user from
/// Firestore and lets the profile owner unpin or open any post.
class PinnedPostsScreen extends ConsumerWidget {
  final String userId;
  final String username;
  final String displayName;
  final List<PostModel> pinnedPosts;

  const PinnedPostsScreen({
    super.key,
    this.userId = '',
    this.username = '',
    this.displayName = '',
    this.pinnedPosts = const [],
  });

  String _resolveUid() {
    if (userId.isNotEmpty) return userId;
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final textTheme = theme.textTheme;
    final effectiveUid = _resolveUid();
    final currentUid = () {
      try {
        return FirebaseAuth.instance.currentUser?.uid ?? '';
      } catch (_) {
        return '';
      }
    }();
    final isOwnProfile = effectiveUid.isNotEmpty && effectiveUid == currentUid;

    final profile = effectiveUid.isNotEmpty
        ? ref.watch(profileStreamProvider(effectiveUid)).valueOrNull
        : null;
    final resolvedDisplayName = profile?.displayName.isNotEmpty == true
        ? profile!.displayName
        : (displayName.isNotEmpty ? displayName : 'User');
    final resolvedUsername = profile?.username.isNotEmpty == true
        ? profile!.username
        : username;

    final Query<Map<String, dynamic>> pinnedQuery = FirebaseFirestore.instance
        .collection(AppConstants.postsCollection)
        .where('authorUid', isEqualTo: effectiveUid)
        .where('isPinned', isEqualTo: true);
    // Pinned posts of another account are limited to public ones by the rules.
    final Stream<List<PostModel>> stream =
        (pinnedPosts.isNotEmpty || effectiveUid.isEmpty)
        ? Stream.value(pinnedPosts)
        : (isOwnProfile
                  ? pinnedQuery
                  : pinnedQuery.where('audience', isEqualTo: 'public'))
              .snapshots()
              .map(
                (snap) =>
                    snap.docs
                        .map((d) => PostModel.fromMap(d.data(), d.id))
                        .toList()
                      ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
              );

    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: cs.onSurface),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/profile'),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Pinned Posts',
            style: textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: cs.onSurface,
            ),
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(
                  Icons.push_pin_rounded,
                  size: 16,
                  color: DesignTokens.brand,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    resolvedUsername.isNotEmpty
                        ? 'Pinned posts by $resolvedDisplayName (@$resolvedUsername)'
                        : 'Pinned posts by $resolvedDisplayName',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: StreamBuilder<List<PostModel>>(
              stream: stream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final posts = snapshot.data ?? const <PostModel>[];
                if (posts.isEmpty) {
                  return _buildEmptyState(context);
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: posts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 16),
                  itemBuilder: (context, index) => _buildPinnedPostCard(
                    context,
                    posts[index],
                    canUnpin: isOwnProfile,
                  ),
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: const PostgramNavHost(activeIndex: 4),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: DesignTokens.brandSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.push_pin_outlined,
                size: 48,
                color: DesignTokens.brand,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No Pinned Posts Yet',
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Posts pinned to this profile will appear here.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _unpinPost(BuildContext context, PostModel post) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await FirebaseFirestore.instance
          .collection(AppConstants.postsCollection)
          .doc(post.id)
          .update({'isPinned': false});
      messenger.showSnackBar(
        const SnackBar(content: Text('Post unpinned from profile')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not unpin post: $e')),
      );
    }
  }

  Widget _buildPinnedPostCard(
    BuildContext context,
    PostModel post, {
    required bool canUnpin,
  }) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: () => context.push('/post/${Uri.encodeComponent(post.id)}'),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: DesignTokens.brandSoft.withValues(alpha: 0.5),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.push_pin_rounded,
                    size: 14,
                    color: DesignTokens.brand,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Pinned',
                    style: textTheme.labelSmall?.copyWith(
                      color: DesignTokens.brand,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  if (canUnpin)
                    GestureDetector(
                      onTap: () => _unpinPost(context, post),
                      child: Text(
                        'Unpin',
                        style: textTheme.labelSmall?.copyWith(
                          color: cs.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: DesignTokens.brandSoft,
                        backgroundImage:
                            post.authorPhotoUrl != null &&
                                post.authorPhotoUrl!.isNotEmpty
                            ? CachedNetworkImageProvider(post.authorPhotoUrl!)
                            : null,
                        child:
                            post.authorPhotoUrl == null ||
                                post.authorPhotoUrl!.isEmpty
                            ? Text(
                                post.authorDisplayName.isNotEmpty
                                    ? post.authorDisplayName[0].toUpperCase()
                                    : 'U',
                                style: const TextStyle(
                                  color: DesignTokens.brand,
                                  fontWeight: FontWeight.bold,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    post.authorDisplayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                if (post.authorIsVerified) ...[
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.verified_rounded,
                                    size: 14,
                                    color: DesignTokens.brand,
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              timeago.format(post.createdAt),
                              style: textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (post.content.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      post.content,
                      style: textTheme.bodyMedium?.copyWith(height: 1.4),
                    ),
                  ],
                  if (post.mediaUrls.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: CachedNetworkImage(
                        imageUrl: post.mediaUrls.first,
                        height: 180,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
