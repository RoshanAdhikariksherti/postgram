import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/design_system/components/postgram_nav_bar.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/shared/models/user_profile.dart';
import 'package:timeago/timeago.dart' as timeago;

/// Follow Requests Screen - Shows users who have requested to follow a private account
/// Displays in tabs: Newest, Mutuals, Pending, Hidden
class FollowRequestsScreen extends ConsumerStatefulWidget {
  const FollowRequestsScreen({super.key});

  @override
  ConsumerState<FollowRequestsScreen> createState() =>
      _FollowRequestsScreenState();
}

class _FollowRequestsScreenState extends ConsumerState<FollowRequestsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final List<String> _tabs = const ['Newest', 'Mutuals', 'Pending', 'Hidden'];

  List<UserProfile> _newestRequests = [];
  List<UserProfile> _mutualRequests = [];
  List<UserProfile> _pendingRequests = [];
  List<UserProfile> _hiddenRequests = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    _loadRequests();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadRequests() async {
    setState(() => _isLoading = true);
    try {
      final currentUser = ref.read(authRepositoryProvider).currentUser;
      if (currentUser == null) return;

      final repository = ref.read(followRepositoryProvider);
      final requests = await repository.getFollowRequests(currentUser.uid);

      // Categorize requests
      setState(() {
        _newestRequests = requests;
        _mutualRequests = requests.where((r) => r.mutualFollowers > 0).toList();
        _pendingRequests = requests
            .where((r) => r.mutualFollowers == 0)
            .toList();
        _hiddenRequests = []; // Will be populated from user settings
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _confirmRequest(UserProfile user) async {
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return;

    try {
      await ref
          .read(followRepositoryProvider)
          .approveFollowRequest(
            currentUid: currentUser.uid,
            requesterUid: user.uid,
          );

      if (mounted) {
        setState(() {
          _newestRequests.removeWhere((u) => u.uid == user.uid);
          _mutualRequests.removeWhere((u) => u.uid == user.uid);
          _pendingRequests.removeWhere((u) => u.uid == user.uid);
        });
      }
    } catch (e) {
      // Error handling
    }
  }

  Future<void> _deleteRequest(UserProfile user) async {
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return;

    try {
      await ref
          .read(followRepositoryProvider)
          .rejectFollowRequest(
            currentUid: currentUser.uid,
            requesterUid: user.uid,
          );

      if (mounted) {
        setState(() {
          _newestRequests.removeWhere((u) => u.uid == user.uid);
          _mutualRequests.removeWhere((u) => u.uid == user.uid);
          _pendingRequests.removeWhere((u) => u.uid == user.uid);
        });
      }
    } catch (e) {
      // Error handling
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: cs.onSurface),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Follow Requests',
            style: textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: cs.onSurface,
            ),
          ),
        ),
        centerTitle: true,
        actions: [
          // Request count badge
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: DesignTokens.space2,
              vertical: DesignTokens.space1,
            ),
            decoration: BoxDecoration(
              color: DesignTokens.brand.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
            ),
            child: Text(
              '12',
              style: textTheme.bodySmall?.copyWith(
                color: DesignTokens.brand,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: DesignTokens.space2),
          IconButton(
            icon: Icon(Icons.more_vert_rounded, color: cs.onSurface),
            onPressed: () {
              showModalBottomSheet(
                context: context,
                builder: (context) => SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.sort_rounded),
                        title: const Text('Sort by'),
                        onTap: () => Navigator.pop(context),
                      ),
                      ListTile(
                        leading: const Icon(Icons.search_rounded),
                        title: const Text('Search'),
                        onTap: () => Navigator.pop(context),
                      ),
                      ListTile(
                        leading: const Icon(Icons.filter_list_rounded),
                        title: const Text('Filter'),
                        onTap: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Tab Bar
          Container(
            margin: const EdgeInsets.symmetric(
              horizontal: DesignTokens.space4,
              vertical: DesignTokens.space3,
            ),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
              border: Border.all(
                color: cs.outline.withValues(alpha: 0.2),
                width: 1,
              ),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                color: DesignTokens.brand,
                borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              labelColor: Colors.white,
              labelStyle: textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              unselectedLabelColor: cs.onSurfaceVariant,
              unselectedLabelStyle: textTheme.labelMedium,
              padding: const EdgeInsets.symmetric(
                horizontal: DesignTokens.space2,
                vertical: DesignTokens.space2,
              ),
              tabs: _tabs.map((tab) => Tab(text: tab)).toList(),
            ),
          ),

          // Tab Content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildRequestList(_newestRequests),
                _buildRequestList(_mutualRequests),
                _buildRequestList(_pendingRequests),
                _buildRequestList(_hiddenRequests),
              ],
            ),
          ),

          // Request Management Section
          _buildRequestManagement(),
        ],
      ),
      bottomNavigationBar: const PostgramNavHost(activeIndex: 4),
    );
  }

  Widget _buildRequestList(List<UserProfile> requests) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(DesignTokens.brand),
        ),
      );
    }

    if (requests.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(DesignTokens.space8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.notifications_none_rounded,
                size: 64,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: DesignTokens.space4),
              Text(
                'No follow requests',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: DesignTokens.space2),
              Text(
                'When someone requests to follow you, you\'ll see them here',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(
        horizontal: DesignTokens.space4,
        vertical: DesignTokens.space3,
      ),
      itemCount: requests.length,
      itemBuilder: (context, index) {
        final user = requests[index];
        return FollowRequestCard(
          user: user,
          timeAgo: timeago.format(user.requestedAt),
          onConfirm: () => _confirmRequest(user),
          onDelete: () => _deleteRequest(user),
          onViewProfile: () => context.push('/profile/${user.uid}'),
        );
      },
    );
  }

  Widget _buildRequestManagement() {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Container(
      margin: const EdgeInsets.all(DesignTokens.space4),
      padding: const EdgeInsets.all(DesignTokens.space4),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        border: Border.all(color: cs.outline.withValues(alpha: 0.2), width: 1),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(DesignTokens.space2),
            decoration: BoxDecoration(
              color: DesignTokens.brand.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
            ),
            child: const Icon(
              Icons.group_rounded,
              color: DesignTokens.brand,
              size: 20,
            ),
          ),
          const SizedBox(width: DesignTokens.space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Request Management',
                  style: textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: DesignTokens.space1),
                Text(
                  'You can manage follow requests from your privacy settings. '
                  'Pending requests will expire after 30 days.',
                  style: textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.arrow_forward_ios_rounded,
              color: cs.onSurfaceVariant,
              size: 16,
            ),
            onPressed: () {
              context.go('/settings');
            },
          ),
        ],
      ),
    );
  }
}

/// Follow Request Card - Individual request card with confirm/delete/view buttons
class FollowRequestCard extends StatelessWidget {
  final UserProfile user;
  final String timeAgo;
  final VoidCallback onConfirm;
  final VoidCallback onDelete;
  final VoidCallback onViewProfile;

  const FollowRequestCard({
    super.key,
    required this.user,
    required this.timeAgo,
    required this.onConfirm,
    required this.onDelete,
    required this.onViewProfile,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Container(
      margin: const EdgeInsets.only(bottom: DesignTokens.space3),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        border: Border.all(color: cs.outline.withValues(alpha: 0.2), width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(DesignTokens.space3),
        child: Row(
          children: [
            // Avatar
            GestureDetector(
              onTap: onViewProfile,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                  border: Border.all(
                    color: cs.outline.withValues(alpha: 0.2),
                    width: 1,
                  ),
                ),
                child: CircleAvatar(
                  radius: 24,
                  backgroundImage: user.photoUrl != null
                      ? CachedNetworkImageProvider(user.photoUrl!)
                      : null,
                  child: user.photoUrl == null
                      ? Text(
                          user.displayNameOrUsername.isNotEmpty
                              ? user.displayNameOrUsername[0].toUpperCase()
                              : '?',
                          style: textTheme.bodyMedium,
                        )
                      : null,
                ),
              ),
            ),

            const SizedBox(width: DesignTokens.space3),

            // User info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        user.displayNameOrUsername,
                        style: textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: cs.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (user.isVerified) ...[
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.verified_rounded,
                          color: DesignTokens.brand,
                          size: 16,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  const SizedBox(height: 2),
                  // Mutual followers
                  if (user.mutualFollowers > 0) ...[
                    Row(
                      children: [
                        Icon(
                          Icons.people_alt_outlined,
                          color: cs.onSurfaceVariant,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${user.mutualFollowers} mutual followers',
                          style: textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // Time ago
            Text(
              timeAgo,
              style: textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),

            const SizedBox(width: DesignTokens.space3),

            // Confirm button
            SizedBox(
              width: 100,
              child: FilledButton(
                onPressed: onConfirm,
                style: FilledButton.styleFrom(
                  backgroundColor: DesignTokens.brand,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    vertical: DesignTokens.space1,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Confirm',
                  style: textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),

            const SizedBox(width: DesignTokens.space2),

            // Delete button
            SizedBox(
              width: 80,
              child: OutlinedButton(
                onPressed: onDelete,
                style: OutlinedButton.styleFrom(
                  foregroundColor: cs.onSurface,
                  padding: const EdgeInsets.symmetric(
                    vertical: DesignTokens.space1,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: BorderSide(
                    color: cs.outline.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Text(
                  'Delete',
                  style: textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),

            const SizedBox(width: DesignTokens.space2),

            // View Profile button
            IconButton(
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: cs.surface,
                  borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                  border: Border.all(
                    color: cs.outline.withValues(alpha: 0.2),
                    width: 1,
                  ),
                ),
                child: Icon(
                  Icons.remove_red_eye_outlined,
                  color: cs.onSurfaceVariant,
                  size: 16,
                ),
              ),
              onPressed: onViewProfile,
              tooltip: 'View Profile',
            ),

            const SizedBox(width: DesignTokens.space1),

            // More menu
            IconButton(
              icon: Icon(
                Icons.more_vert_rounded,
                color: cs.onSurfaceVariant,
                size: 18,
              ),
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  builder: (context) => SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          leading: const Icon(Icons.person_add_outlined),
                          title: const Text('View Profile'),
                          onTap: () {
                            Navigator.pop(context);
                            onViewProfile();
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.block_rounded),
                          title: Text('Block ${user.displayNameOrUsername}'),
                          textColor: Colors.red,
                          onTap: () => Navigator.pop(context),
                        ),
                        ListTile(
                          leading: const Icon(Icons.report_rounded),
                          title: const Text('Report'),
                          textColor: Colors.red,
                          onTap: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
