/// Group Join Requests — admin/owner review of pending join requests for a
/// group that has "Require admin approval" enabled. Approving adds the
/// requester as a member; rejecting records the decision.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/groups/repositories/group_repository.dart';
import 'package:postgram/shared/models/group_model.dart';

const _requestsPurple = Color(0xFF6D28D9);

final _joinRequestsGroupProvider = StreamProvider.autoDispose
    .family<GroupModel?, String>((ref, groupId) {
      return ref.watch(groupRepositoryProvider).streamGroup(groupId);
    });

final groupJoinRequestsProvider = StreamProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, groupId) {
      return ref.watch(groupRepositoryProvider).streamJoinRequests(groupId);
    });

class GroupJoinRequestsScreen extends ConsumerWidget {
  final String groupId;

  const GroupJoinRequestsScreen({super.key, required this.groupId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupAsync = ref.watch(_joinRequestsGroupProvider(groupId));
    final requestsAsync = ref.watch(groupJoinRequestsProvider(groupId));
    final myUid = ref.watch(authRepositoryProvider).currentUser?.uid;

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new,
            color: context.palette.textPrimary,
            size: 20,
          ),
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go('/groups'),
        ),
        title: const AppBarTitleWithLogo(
          child: Text(
            'Join Requests',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
      ),
      body: groupAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: _requestsPurple),
        ),
        error: (e, _) => const _Empty(
          icon: Icons.cloud_off_rounded,
          message: 'Could not load requests',
        ),
        data: (group) {
          if (group == null) {
            return const _Empty(
              icon: Icons.group_off_outlined,
              message: 'Group not found',
            );
          }
          final canManage =
              group.ownerUid == myUid || group.adminUids.contains(myUid);
          if (!canManage) {
            return const _Empty(
              icon: Icons.lock_outline_rounded,
              message: 'Only admins can review join requests',
            );
          }
          return requestsAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            error: (e, _) => const _Empty(
              icon: Icons.cloud_off_rounded,
              message: 'Could not load requests',
            ),
            data: (requests) {
              if (requests.isEmpty) {
                return const _Empty(
                  icon: Icons.how_to_reg_outlined,
                  message: 'No pending requests',
                  hint: 'Join requests for this group will appear here.',
                );
              }
              requests.sort(
                (a, b) =>
                    (b['createdAt'] as String? ?? '').compareTo(
                      a['createdAt'] as String? ?? '',
                    ),
              );
              return RefreshIndicator(
                onRefresh: () async =>
                    ref.invalidate(groupJoinRequestsProvider(groupId)),
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  itemCount: requests.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final req = requests[index];
                    final name =
                        (req['requesterName'] as String?) ?? 'Member';
                    final initial = name.isNotEmpty
                        ? name[0].toUpperCase()
                        : '?';
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.palette.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: context.palette.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 20,
                                backgroundColor: context.palette.brandSoft,
                                child: Text(
                                  initial,
                                  style: const TextStyle(
                                    color: _requestsPurple,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: context.palette.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      _relativeTime(req['createdAt'] as String?),
                                      style: TextStyle(
                                        color: context.palette.textMuted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => _resolve(
                                    context,
                                    ref,
                                    groupId: groupId,
                                    requesterUid:
                                        req['requesterUid'] as String,
                                    approve: false,
                                    name: name,
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFFDC2626),
                                    side: const BorderSide(
                                      color: Color(0xFFFECACA),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                  ),
                                  child: const Text('Reject'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () => _resolve(
                                    context,
                                    ref,
                                    groupId: groupId,
                                    requesterUid:
                                        req['requesterUid'] as String,
                                    approve: true,
                                    name: name,
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _requestsPurple,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.check_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Approve'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _resolve(
    BuildContext context,
    WidgetRef ref, {
    required String groupId,
    required String requesterUid,
    required bool approve,
    required String name,
  }) async {
    try {
      await ref.read(groupRepositoryProvider).resolveJoinRequest(
        groupId: groupId,
        requesterUid: requesterUid,
        approve: approve,
      );
      ref.invalidate(groupJoinRequestsProvider(groupId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              approve ? '$name added to the group' : 'Request declined',
            ),
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update request. Please try again.')),
        );
      }
    }
  }

  String _relativeTime(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    final dt = DateTime.tryParse(raw);
    if (dt == null) return '';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${diff.inDays}d ago';
  }
}

class _Empty extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? hint;

  const _Empty({required this.icon, required this.message, this.hint});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: context.palette.textMuted),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (hint != null) ...[
              const SizedBox(height: 6),
              Text(
                hint!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
