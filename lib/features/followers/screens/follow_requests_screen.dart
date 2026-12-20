import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/shared/models/user_profile.dart';
import 'package:timeago/timeago.dart' as timeago;

enum _FollowRequestSort { newest, mutuals, name }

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
  final List<String> _tabs = const ['Newest', 'Mutuals', 'Pending'];
  final TextEditingController _searchController = TextEditingController();

  bool _showSearch = false;
  String _searchQuery = '';
  _FollowRequestSort _sort = _FollowRequestSort.newest;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  List<UserProfile> _applyFilterAndSort(List<UserProfile> source) {
    final q = _searchQuery.trim().toLowerCase();
    final filtered = q.isEmpty
        ? List<UserProfile>.from(source)
        : source.where((u) {
            return u.displayNameOrUsername.toLowerCase().contains(q) ||
                u.username.toLowerCase().contains(q);
          }).toList();

    switch (_sort) {
      case _FollowRequestSort.newest:
        filtered.sort((a, b) => b.requestedAt.compareTo(a.requestedAt));
        break;
      case _FollowRequestSort.mutuals:
        filtered.sort((a, b) => b.mutualFollowers.compareTo(a.mutualFollowers));
        break;
      case _FollowRequestSort.name:
        filtered.sort(
          (a, b) => a.displayNameOrUsername
              .toLowerCase()
              .compareTo(b.displayNameOrUsername.toLowerCase()),
        );
        break;
    }
    return filtered;
  }

  Future<void> _confirmRequest(UserProfile user) async {
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return;

    try {
      await ref.read(followRepositoryProvider).approveFollowRequest(
            currentUid: currentUser.uid,
            requesterUid: user.uid,
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${user.displayNameOrUsername} is now following you'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to approve request: $e')),
        );
      }
    }
  }

  Future<void> _deleteRequest(UserProfile user) async {
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return;

    try {
      await ref.read(followRepositoryProvider).rejectFollowRequest(
            currentUid: currentUser.uid,
            requesterUid: user.uid,
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete request: $e')),
        );
      }
    }
  }

  Future<void> _blockUser(UserProfile user) async {
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return;
    try {
      await ref.read(followRepositoryProvider).rejectFollowRequest(
            currentUid: currentUser.uid,
            requesterUid: user.uid,
          );
      await ref.read(followRepositoryProvider).blockUser(
            currentUid: currentUser.uid,
            targetUid: user.uid,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Blocked ${user.displayNameOrUsername}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to block user: $e')),
        );
      }
    }
  }

  Future<void> _reportUser(UserProfile user) async {
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return;
    try {
      await FirebaseFirestore.instance.collection('reports').add({
        'reporterUid': currentUser.uid,
        'targetUid': user.uid,
        'targetType': 'user',
        'reason': 'follow_request_spam_or_abuse',
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Reported ${user.displayNameOrUsername}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to submit report: $e')),
        );
      }
    }
  }

  void _showSortSheet() {
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.schedule_rounded),
              title: const Text('Newest first'),
              trailing: _sort == _FollowRequestSort.newest
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () {
                setState(() => _sort = _FollowRequestSort.newest);
                Navigator.pop(sheetContext);
              },
            ),
            ListTile(
              leading: const Icon(Icons.people_outline_rounded),
              title: const Text('Most mutual followers'),
              trailing: _sort == _FollowRequestSort.mutuals
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () {
                setState(() => _sort = _FollowRequestSort.mutuals);
                Navigator.pop(sheetContext);
              },
            ),
            ListTile(
              leading: const Icon(Icons.sort_by_alpha_rounded),
              title: const Text('Name (A-Z)'),
              trailing: _sort == _FollowRequestSort.name
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () {
                setState(() => _sort = _FollowRequestSort.name);
                Navigator.pop(sheetContext);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final textTheme = theme.textTheme;

    final currentUser = ref.watch(authRepositoryProvider).currentUser;
    final requestsAsync = currentUser == null
        ? const AsyncValue<List<UserProfile>>.data(<UserProfile>[])
        : ref.watch(followRequestsStreamProvider(currentUser.uid));
    final allRequests = requestsAsync.valueOrNull ?? const <UserProfile>[];
    final newestRequests = allRequests;
    final mutualRequests = allRequests
        .where((r) => r.mutualFollowers > 0)
        .toList();
    final pendingRequests = allRequests
        .where((r) => r.mutualFollowers == 0)
        .toList();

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
              '${allRequests.length}',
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
                builder: (sheetContext) => SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.sort_rounded),
                        title: const Text('Sort by'),
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _showSortSheet();
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.search_rounded),
                        title: Text(
                          _showSearch ? 'Hide search' : 'Search requests',
                        ),
                        onTap: () {
                          Navigator.pop(sheetContext);
                          setState(() {
                            _showSearch = !_showSearch;
                            if (!_showSearch) {
                              _searchController.clear();
                              _searchQuery = '';
                            }
                          });
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.refresh_rounded),
                        title: const Text('Refresh'),
                        onTap: () {
                          Navigator.pop(sheetContext);
                          if (currentUser != null) {
                            ref.invalidate(
                              followRequestsStreamProvider(currentUser.uid),
                            );
                          }
                        },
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
          if (_showSearch)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DesignTokens.space4,
                DesignTokens.space2,
                DesignTokens.space4,
                0,
              ),
              child: TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (value) => setState(() => _searchQuery = value),
                decoration: InputDecoration(
                  hintText: 'Search follow requests...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                  ),
                  isDense: true,
                ),
              ),
            ),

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
              tabs: _tabs
                  .map(
                    (tab) => Tab(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(tab),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),

          // Tab Content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildRequestList(
                  _applyFilterAndSort(newestRequests),
                  isLoading: requestsAsync.isLoading,
                ),
                _buildRequestList(
                  _applyFilterAndSort(mutualRequests),
                  isLoading: requestsAsync.isLoading,
                ),
                _buildRequestList(
                  _applyFilterAndSort(pendingRequests),
                  isLoading: requestsAsync.isLoading,
                ),
              ],
            ),
          ),

          // Request Management Section
          _buildRequestManagement(),
        ],
      ),
    );
  }

  Future<void> _refresh() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid != null) ref.invalidate(followRequestsStreamProvider(uid));
  }

  Widget _buildRequestList(List<UserProfile> requests, {required bool isLoading}) {
    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(DesignTokens.brand),
        ),
      );
    }

    if (requests.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.all(DesignTokens.space8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 48),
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
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.builder(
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
            onBlock: () => _blockUser(user),
            onReport: () => _reportUser(user),
          );
        },
      ),
    );
  }

  Widget _buildRequestManagement() {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Container(
      margin: const EdgeInsets.all(DesignTokens.space3),
      padding: const EdgeInsets.all(DesignTokens.space3),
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: DesignTokens.space1),
                Text(
                  'You can manage follow requests from your privacy settings. '
                  'Pending requests will expire after 30 days.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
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
  final VoidCallback onBlock;
  final VoidCallback onReport;

  const FollowRequestCard({
    super.key,
    required this.user,
    required this.timeAgo,
    required this.onConfirm,
    required this.onDelete,
    required this.onViewProfile,
    required this.onBlock,
    required this.onReport,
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
              child: GestureDetector(
                onTap: onViewProfile,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            user.displayNameOrUsername,
                            style: textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: cs.onSurface,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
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
            ),

            // Time ago
            Flexible(
              child: Text(
                timeAgo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),

            const SizedBox(width: DesignTokens.space3),

            // Confirm button
            SizedBox(
              width: 84,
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
              width: 72,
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
                  builder: (sheetContext) => SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          leading: const Icon(Icons.person_outline_rounded),
                          title: const Text('View Profile'),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            onViewProfile();
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.block_rounded),
                          title: Text('Block ${user.displayNameOrUsername}'),
                          textColor: Colors.red,
                          onTap: () {
                            Navigator.pop(sheetContext);
                            onBlock();
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.report_rounded),
                          title: const Text('Report'),
                          textColor: Colors.red,
                          onTap: () {
                            Navigator.pop(sheetContext);
                            onReport();
                          },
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
