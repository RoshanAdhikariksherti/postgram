import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/discovery/models/user_suggestion_model.dart';
import 'package:postgram/features/discovery/providers/discovery_provider.dart';
import 'package:postgram/features/followers/providers/following_provider.dart';
import 'package:postgram/core/theme/design_tokens.dart';

const Color _ink = Color(0xFF181233);
const Color _sub = Color(0xFF8C86A3);
const Color _line = Color(0xFFEAE4F6);
const Color _page = Color(0xFFF7F5FC);
const Color _violet = Color(0xFF6425ED);

/// Live people discovery: suggests real accounts and searches the users
/// collection as the query changes.
class FindPeopleScreen extends ConsumerStatefulWidget {
  const FindPeopleScreen({super.key});

  @override
  ConsumerState<FindPeopleScreen> createState() => _FindPeopleScreenState();
}

class _FindPeopleScreenState extends ConsumerState<FindPeopleScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Map<String, bool> _followOverrides = {};
  final Set<String> _pending = {};
  final Set<String> _requested = {};
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _toggleFollow(
    UserSuggestionModel user,
    bool wasFollowing,
  ) async {
    if (_pending.contains(user.id)) return;
    setState(() => _pending.add(user.id));
    try {
      final notifier = ref.read(followUserProvider.notifier);
      if (wasFollowing) {
        await notifier.unfollowUser(user.id);
        if (mounted) setState(() => _followOverrides[user.id] = false);
      } else {
        final outcome = await notifier.followUser(user.id);
        if (!mounted) return;
        if (outcome == FollowOutcome.requested) {
          _followOverrides.remove(user.id);
          _requested.add(user.id);
          setState(() {});
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Follow request sent')),
          );
        } else {
          _requested.remove(user.id);
          setState(() => _followOverrides[user.id] = true);
        }
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _followOverrides.remove(user.id);
        _requested.remove(user.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update follow right now')),
      );
    } finally {
      if (mounted) setState(() => _pending.remove(user.id));
    }
  }

  Future<void> _cancel(String uid) async {
    if (_pending.contains(uid)) return;
    setState(() => _pending.add(uid));
    try {
      await ref.read(followUserProvider.notifier).cancelFollowRequest(uid);
      if (!mounted) return;
      setState(() => _requested.remove(uid));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Follow request cancelled')),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not cancel request')),
        );
      }
    } finally {
      if (mounted) setState(() => _pending.remove(uid));
    }
  }

  @override
  Widget build(BuildContext context) {
    final followingUids =
        ref.watch(followingUidsProvider).valueOrNull ?? const <String>{};
    final sentRequests =
        ref.watch(sentFollowRequestsProvider).valueOrNull ??
        const <String>{};
    final peopleAsync = _query.trim().isEmpty
        ? ref.watch(userSuggestionsProvider)
        : ref.watch(searchUserSuggestionsProvider(_query.trim()));

    return Scaffold(
      backgroundColor: _page,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: _ink, size: 24),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: const AppBarTitleWithLogo(
          child: Text(
            'Find people',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Find friends from contacts',
            onPressed: () => context.push('/contact-matches'),
            icon: const Icon(Icons.contacts_outlined, color: _violet),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _line),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Container(
              height: 42,
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _line),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded, size: 19, color: _sub),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) => setState(() => _query = value),
                      style: const TextStyle(fontSize: 13, color: _ink),
                      decoration: const InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: 'Search people',
                        hintStyle: TextStyle(fontSize: 13, color: _sub),
                      ),
                    ),
                  ),
                  if (_query.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                      child: const Icon(
                        Icons.close_rounded,
                        size: 17,
                        color: _sub,
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: _violet,
              onRefresh: () async {
                ref.invalidate(userSuggestionsProvider);
                ref.invalidate(searchUserSuggestionsProvider(_query.trim()));
                await Future<void>.delayed(const Duration(milliseconds: 300));
              },
              child: peopleAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: _violet),
                ),
                error: (_, __) => _message(
                  icon: Icons.wifi_off_rounded,
                  title: 'People load हुन सकेन',
                  subtitle: 'इन्टरनेट जाँच गरेर तल तान्नुहोस्।',
                ),
                data: (people) {
                  if (people.isEmpty) {
                    return _message(
                      icon: Icons.person_search_rounded,
                      title: _query.isEmpty
                          ? 'No suggestions yet'
                          : 'No people found',
                      subtitle: _query.isEmpty
                          ? 'Accounts will appear here as people join Postgram.'
                          : 'Try another name or username.',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                    itemCount: people.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, thickness: 1, color: _line),
                    itemBuilder: (context, index) {
                      final user = people[index];
                      return _personTile(
                        user,
                        _followOverrides[user.id] ??
                            followingUids.contains(user.id),
                        _requested.contains(user.id) ||
                            sentRequests.contains(user.id),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _personTile(
    UserSuggestionModel user,
    bool following,
    bool requested,
  ) {
    final pending = _pending.contains(user.id);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => context.push('/profile/${user.id}'),
            child: CircleAvatar(
              radius: 24,
              backgroundColor: _line,
              backgroundImage:
                  (user.avatarUrl != null && user.avatarUrl!.isNotEmpty)
                  ? NetworkImage(user.avatarUrl!)
                  : null,
              child: (user.avatarUrl == null || user.avatarUrl!.isEmpty)
                  ? Text(
                      user.name.isNotEmpty
                          ? user.name.characters.first.toUpperCase()
                          : '?',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _violet,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              onTap: () => context.push('/profile/${user.id}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          user.name.isEmpty ? user.username : user.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: _ink,
                          ),
                        ),
                      ),
                      if (user.isVerified) ...[
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.verified_rounded,
                          size: 14,
                          color: _violet,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  if (user.matchReasonLabel != null)
                    Text(
                      user.matchReasonLabel!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _violet,
                      ),
                    )
                  else
                    Text(
                      '${user.connectionCount} followers',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: _sub),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 32,
            child: (following || requested)
                ? OutlinedButton(
                    onPressed: pending
                        ? null
                        : () => requested
                              ? _cancel(user.id)
                              : _toggleFollow(user, following),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _ink,
                      side: const BorderSide(color: _line),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    child: Text(
                      requested ? 'Requested' : 'Following',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                : FilledButton(
                    onPressed: pending
                        ? null
                        : () => _toggleFollow(user, following),
                    style: FilledButton.styleFrom(
                      backgroundColor: _violet,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    child: pending
                        ? const SizedBox(
                            width: 13,
                            height: 13,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Follow',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _message({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.45,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: _violet.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 25, color: _violet),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 5),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      color: _sub,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
