import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/calls/repositories/call_settings_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/shared/models/user_profile.dart';

class BlockedCallersScreen extends ConsumerStatefulWidget {
  const BlockedCallersScreen({super.key});

  @override
  ConsumerState<BlockedCallersScreen> createState() =>
      _BlockedCallersScreenState();
}

class _BlockedCallersScreenState extends ConsumerState<BlockedCallersScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<UserProfile> _callers = [];
  Set<String> _blockedUids = {};
  bool _loading = true;
  String? _error;
  String? _updatingUid;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<Object>([
        ref.read(profileRepositoryProvider).getCallEligibleUsers(limit: 500),
        ref.read(callSettingsRepositoryProvider).getBlockedCallerUids(),
      ]);
      if (!mounted) return;
      final currentUid = ref.read(authRepositoryProvider).currentUser?.uid;
      setState(() {
        _callers = (results[0] as List<UserProfile>)
            .where((user) => user.uid != currentUid)
            .toList(growable: false);
        _blockedUids = (results[1] as List<String>).toSet();
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load blocked callers.';
      });
    }
  }

  Future<void> _toggleBlocked(UserProfile user) async {
    if (_updatingUid != null) return;
    setState(() => _updatingUid = user.uid);
    final wasBlocked = _blockedUids.contains(user.uid);
    try {
      final repository = ref.read(callSettingsRepositoryProvider);
      if (wasBlocked) {
        await repository.unblockCaller(user.uid);
      } else {
        await repository.blockCaller(user.uid);
      }
      if (!mounted) return;
      setState(() {
        if (wasBlocked) {
          _blockedUids.remove(user.uid);
        } else {
          _blockedUids.add(user.uid);
        }
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update this caller.')),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingUid = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final query = _searchController.text.trim().toLowerCase();
    final visibleCallers = _callers
        .where(
          (user) =>
              user.displayName.toLowerCase().contains(query) ||
              user.username.toLowerCase().contains(query),
        )
        .toList(growable: false);
    final usersById = {for (final user in _callers) user.uid: user};
    final blockedUsers = _blockedUids
        .map((uid) => usersById[uid])
        .whereType<UserProfile>()
        .toList(growable: false);
    final unknownBlocked = _blockedUids
        .where((uid) => !usersById.containsKey(uid))
        .toList(growable: false);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        foregroundColor: palette.textPrimary,
        title: AppBarTitleWithLogo(
          child: Text(
            'Blocked Callers',
            style: TextStyle(color: palette.textPrimary),
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, style: TextStyle(color: palette.textPrimary)),
                  TextButton(onPressed: _load, child: const Text('Retry')),
                ],
              ),
            )
          : CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                  sliver: SliverToBoxAdapter(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(color: palette.textPrimary),
                      decoration: InputDecoration(
                        hintText: 'Find Postgram accounts',
                        hintStyle: TextStyle(color: palette.textMuted),
                        prefixIcon: const Icon(Icons.search_rounded),
                        filled: true,
                        fillColor: palette.card,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ),
                _sectionTitle(context, 'Blocked (${_blockedUids.length})'),
                if (_blockedUids.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
                      child: Text(
                        'No callers are blocked.',
                        style: TextStyle(color: palette.textSecondary),
                      ),
                    ),
                  )
                else ...[
                  SliverList.builder(
                    itemCount: blockedUsers.length,
                    itemBuilder: (context, index) {
                      return _callerTile(
                        context,
                        blockedUsers[index],
                        isBlocked: true,
                      );
                    },
                  ),
                  if (unknownBlocked.isNotEmpty)
                    SliverList.builder(
                      itemCount: unknownBlocked.length,
                      itemBuilder: (context, index) => ListTile(
                        title: Text(
                          'User ${unknownBlocked[index]}',
                          style: TextStyle(color: palette.textPrimary),
                        ),
                        subtitle: Text(
                          'Phone number is no longer linked',
                          style: TextStyle(color: palette.textMuted),
                        ),
                        trailing: TextButton(
                          onPressed: _updatingUid == null
                              ? () => _toggleBlocked(
                                  UserProfile(
                                    uid: unknownBlocked[index],
                                    email: '',
                                    username: '',
                                    displayName:
                                        'User ${unknownBlocked[index]}',
                                    createdAt: DateTime.now(),
                                  ),
                                )
                              : null,
                          child: const Text('Unblock'),
                        ),
                      ),
                    ),
                ],
                _sectionTitle(context, 'Available accounts'),
                if (visibleCallers.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
                      child: Text(
                        'No accounts match your search.',
                        style: TextStyle(color: palette.textSecondary),
                      ),
                    ),
                  )
                else
                  SliverList.builder(
                    itemCount: visibleCallers.length,
                    itemBuilder: (context, index) {
                      final user = visibleCallers[index];
                      return _callerTile(
                        context,
                        user,
                        isBlocked: _blockedUids.contains(user.uid),
                      );
                    },
                  ),
              ],
            ),
    );
  }

  SliverToBoxAdapter _sectionTitle(BuildContext context, String title) =>
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
          child: Text(
            title,
            style: TextStyle(
              color: context.palette.brand,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: .5,
            ),
          ),
        ),
      );

  Widget _callerTile(
    BuildContext context,
    UserProfile user, {
    required bool isBlocked,
  }) => ListTile(
    leading: CircleAvatar(
      backgroundColor: context.palette.brandSoft,
      backgroundImage: user.photoUrl?.isNotEmpty == true
          ? NetworkImage(user.photoUrl!)
          : null,
      child: user.photoUrl?.isNotEmpty == true
          ? null
          : Text(
              user.displayName.isEmpty
                  ? '?'
                  : user.displayName[0].toUpperCase(),
              style: TextStyle(color: context.palette.textPrimary),
            ),
    ),
    title: Text(
      user.displayName,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: context.palette.textPrimary),
    ),
    subtitle: Text(
      user.displayNameOrUsername,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: context.palette.textMuted),
    ),
    trailing: _updatingUid == user.uid
        ? const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : TextButton(
            onPressed: () => _toggleBlocked(user),
            child: Text(isBlocked ? 'Unblock' : 'Block'),
          ),
  );
}
