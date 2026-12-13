import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/profiles/models/blocked_user_model.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';

class BlockedAccountsScreen extends ConsumerStatefulWidget {
  const BlockedAccountsScreen({super.key});

  @override
  ConsumerState<BlockedAccountsScreen> createState() =>
      _BlockedAccountsScreenState();
}

class _BlockedAccountsScreenState extends ConsumerState<BlockedAccountsScreen> {
  List<BlockedUserModel> _users = [];
  bool _loading = true;
  String? _error;
  String? _unblockingUid;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      setState(() {
        _loading = false;
        _error = 'Sign in to view blocked accounts.';
      });
      return;
    }
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('blocks')
          .get();
      final profileRepository = ref.read(profileRepositoryProvider);
      final users = await Future.wait(
        snapshot.docs.map((block) async {
          final profile = await profileRepository.getUserProfile(block.id);
          if (profile == null) return null;
          final rawDate = block.data()['blockedAt'];
          final blockedAt = rawDate is Timestamp
              ? rawDate.toDate()
              : DateTime.tryParse(rawDate?.toString() ?? '') ?? DateTime.now();
          return BlockedUserModel(
            id: profile.uid,
            username: profile.username,
            displayName: profile.displayName,
            avatar: profile.photoUrl,
            coverPhoto: profile.coverUrl,
            postCount: profile.postsCount,
            followerCount: profile.followersCount,
            followingCount: profile.followingCount,
            blockedAt: blockedAt,
          );
        }),
      );
      if (!mounted) return;
      setState(() {
        _users = users.whereType<BlockedUserModel>().toList()
          ..sort((a, b) => b.blockedAt.compareTo(a.blockedAt));
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load blocked accounts: $error';
      });
    }
  }

  Future<void> _unblock(BlockedUserModel user) async {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null || _unblockingUid != null) return;
    setState(() => _unblockingUid = user.id);
    try {
      await ref
          .read(followRepositoryProvider)
          .unblockUser(currentUid: currentUid, targetUid: user.id);
      if (!mounted) return;
      setState(() => _users.removeWhere((item) => item.id == user.id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${user.displayNameOrUsername} was unblocked.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not unblock this account: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _unblockingUid = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Pk.page(
      context: context,
      title: 'Blocked Accounts',
      children: [
        Text(
          'People you block cannot follow or message you. Unblocking restores access subject to your privacy settings.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 13,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 14),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          Column(
            children: [
              InfoNote(text: _error!, icon: Icons.cloud_off_outlined),
              const SizedBox(height: 10),
              PrimaryButton(
                label: 'Try Again',
                icon: Icons.refresh_rounded,
                onPressed: _load,
              ),
            ],
          )
        else if (_users.isEmpty)
          const InfoNote(
            text: 'You have not blocked any accounts.',
            icon: Icons.check_circle_outline_rounded,
          )
        else
          ..._users.map(
            (user) => Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: PkCard(
                onTap: () =>
                    context.push('/blocked/${Uri.encodeComponent(user.id)}'),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundImage: user.avatar?.isNotEmpty == true
                          ? NetworkImage(user.avatar!)
                          : null,
                      child: user.avatar?.isNotEmpty == true
                          ? null
                          : Text(
                              user.displayName.isEmpty
                                  ? '?'
                                  : user.displayName[0].toUpperCase(),
                            ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _unblockingUid == user.id
                          ? null
                          : () => _unblock(user),
                      child: Text(_unblockingUid == user.id ? '…' : 'Unblock'),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
