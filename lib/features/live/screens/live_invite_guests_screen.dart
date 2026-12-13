import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/live/repositories/live_stream_repository.dart';
import 'package:postgram/features/notifications/repositories/notification_repository.dart';
import 'package:postgram/shared/models/notification_model.dart';
import 'package:postgram/shared/models/user_profile.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Guest invite flow matching UIUX `a (4).png`, using followed profiles,
/// Firestore invitation records and in-app/push notification events.
class LiveInviteGuestsScreen extends ConsumerStatefulWidget {
  const LiveInviteGuestsScreen({super.key, this.streamId});

  final String? streamId;

  @override
  ConsumerState<LiveInviteGuestsScreen> createState() =>
      _LiveInviteGuestsScreenState();
}

class _LiveInviteGuestsScreenState
    extends ConsumerState<LiveInviteGuestsScreen> {
  static const _purple = Color(0xFF6425ED);
  static const _ink = Color(0xFF201A31);
  static const _muted = Color(0xFF716A80);
  static const _background = Color(0xFFF7F4FF);

  final _searchController = TextEditingController();
  List<UserProfile> _friends = [];
  Set<String> _pending = {};
  final Set<String> _selected = {};
  String _query = '';
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadFriends();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFriends() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = ref.read(authRepositoryProvider).currentUser;
      if (user == null) throw StateError('Sign in to invite guests.');
      final friends = await ref
          .read(followRepositoryProvider)
          .getFollowing(user.uid, limit: 60);
      final pending = widget.streamId == null
          ? <String>{}
          : await ref
                .read(liveStreamRepositoryProvider)
                .getPendingGuestInviteIds(widget.streamId!);
      if (!mounted) return;
      setState(() {
        _friends = friends.where((friend) => !friend.isDeactivated).toList();
        _pending = pending;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  List<UserProfile> get _filteredFriends {
    final query = _query.trim().toLowerCase().replaceFirst('@', '');
    if (query.isEmpty) return _friends;
    return _friends
        .where(
          (user) =>
              user.displayName.toLowerCase().contains(query) ||
              user.username.toLowerCase().contains(query),
        )
        .toList();
  }

  String _initial(UserProfile user) {
    final name = user.displayName.trim();
    return name.isEmpty ? '?' : name.characters.first.toUpperCase();
  }

  Future<void> _sendInvitations() async {
    final streamId = widget.streamId;
    final actor = ref.read(authRepositoryProvider).currentUser;
    if (streamId == null || actor == null || _selected.isEmpty || _sending) {
      return;
    }
    setState(() => _sending = true);
    var sent = 0;
    try {
      final liveRepository = ref.read(liveStreamRepositoryProvider);
      final notifications = ref.read(notificationRepositoryProvider);
      final actorName = actor.displayName?.trim().isNotEmpty == true
          ? actor.displayName!.trim()
          : (actor.email?.split('@').first ?? 'Postgram user');
      final actorUsername = actor.email?.split('@').first ?? actorName;
      final actorPhoto = actor.photoURL;
      final selected = _friends
          .where(
            (user) =>
                _selected.contains(user.uid) && !_pending.contains(user.uid),
          )
          .toList();

      for (final friend in selected) {
        await liveRepository.sendGuestInvite(
          streamId: streamId,
          hostUid: actor.uid,
          inviteeUid: friend.uid,
        );
        await notifications.createNotification(
          NotificationModel(
            id: '',
            targetUid: friend.uid,
            actorUid: actor.uid,
            actorUsername: actorUsername,
            actorDisplayName: actorName,
            actorPhotoUrl: actorPhoto,
            type: NotificationType.liveInvite,
            postId: streamId,
            previewText: 'invited you to join a live broadcast',
            createdAt: DateTime.now(),
          ),
        );
        sent++;
      }
      if (!mounted) return;
      setState(() {
        _pending.addAll(selected.map((user) => user.uid));
        _selected.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '$sent ${sent == 1 ? 'invitation' : 'invitations'} sent',
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not finish sending invitations: $error'),
          ),
        );
        await _loadFriends();
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingFriends = _friends
        .where((user) => _pending.contains(user.uid))
        .toList();
    final suggested = _filteredFriends
        .where((user) => !_pending.contains(user.uid))
        .toList();

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _purple,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: AppBarTitleWithLogo(
          child: const Text(
            'Invite Guests',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh friends',
            onPressed: _loading ? null : _loadFriends,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _purple))
          : _error != null
          ? _emptyState(_error!, retry: true)
          : Column(
              children: [
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.only(top: 10),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(30),
                      ),
                    ),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
                      children: [
                        const Text(
                          'Invite friends to join your live broadcast.',
                          style: TextStyle(
                            color: _ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _searchBox(),
                        if (widget.streamId == null) ...[
                          const SizedBox(height: 12),
                          _note(
                            'Start a live broadcast before sending invitations.',
                          ),
                        ],
                        if (pendingFriends.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          _sectionTitle('Pending Invitations'),
                          const SizedBox(height: 8),
                          ...pendingFriends.map(
                            (user) => _friendRow(user, pending: true),
                          ),
                        ],
                        const SizedBox(height: 22),
                        _sectionTitle('Suggested Friends'),
                        if (suggested.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: Text(
                              _friends.isEmpty
                                  ? 'Follow people to see invite suggestions here.'
                                  : 'No friends match this search.',
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 13,
                              ),
                            ),
                          )
                        else ...[
                          const SizedBox(height: 8),
                          ...suggested.map((user) => _friendRow(user)),
                        ],
                      ],
                    ),
                  ),
                ),
                _inviteFooter(),
              ],
            ),
    );
  }

  Widget _searchBox() => TextField(
    controller: _searchController,
    onChanged: (value) => setState(() => _query = value),
    decoration: InputDecoration(
      hintText: 'Search friends and followers...',
      hintStyle: const TextStyle(color: _muted),
      prefixIcon: const Icon(Icons.search_rounded, color: _muted),
      filled: true,
      fillColor: context.palette.surface,
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: Color(0xFFD8CDEA)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: _purple, width: 1.5),
      ),
    ),
  );

  Widget _sectionTitle(String title) => Text(
    title,
    style: const TextStyle(
      color: _ink,
      fontSize: 16,
      fontWeight: FontWeight.w800,
    ),
  );

  Widget _friendRow(UserProfile user, {bool pending = false}) {
    final selected = _selected.contains(user.uid);
    final image = user.photoUrl;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFEDE8F5))),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 25,
            backgroundColor: const Color(0xFFE8DFFF),
            backgroundImage: image == null || image.isEmpty
                ? null
                : NetworkImage(image),
            child: image == null || image.isEmpty
                ? Text(
                    _initial(user),
                    style: const TextStyle(
                      color: _purple,
                      fontWeight: FontWeight.w800,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${user.followersCount} followers',
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (pending)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF2EAFF),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFC9B1F3)),
              ),
              child: const Text(
                'Pending',
                style: TextStyle(color: _purple, fontWeight: FontWeight.w700),
              ),
            )
          else
            FilledButton.icon(
              onPressed: widget.streamId == null
                  ? null
                  : () => setState(() {
                      selected
                          ? _selected.remove(user.uid)
                          : _selected.add(user.uid);
                    }),
              style: FilledButton.styleFrom(
                backgroundColor: selected ? const Color(0xFFECE7F5) : _purple,
                foregroundColor: selected ? _purple : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 10,
                ),
              ),
              icon: Icon(
                selected ? Icons.check_rounded : Icons.send_rounded,
                size: 16,
              ),
              label: Text(selected ? 'Selected' : 'Invite'),
            ),
        ],
      ),
    );
  }

  Widget _inviteFooter() => Container(
    padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
    decoration: BoxDecoration(
      color: Colors.white,
      border: const Border(top: BorderSide(color: Color(0xFFE8E1F0))),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: .05),
          blurRadius: 14,
          offset: const Offset(0, -4),
        ),
      ],
    ),
    child: Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFCFAFF),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE1D5F3)),
          ),
          child: Row(
            children: [
              const CircleAvatar(
                backgroundColor: _purple,
                child: Icon(Icons.podcasts_rounded, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _selected.isEmpty
                      ? 'Select friends to invite'
                      : '${_selected.length} ${_selected.length == 1 ? 'guest' : 'guests'} selected',
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ..._friends
                  .where((user) => _selected.contains(user.uid))
                  .take(3)
                  .map(
                    (user) => Padding(
                      padding: const EdgeInsets.only(left: 3),
                      child: CircleAvatar(
                        radius: 13,
                        backgroundColor: const Color(0xFFE8DFFF),
                        backgroundImage: user.photoUrl?.isNotEmpty == true
                            ? NetworkImage(user.photoUrl!)
                            : null,
                        child: user.photoUrl?.isNotEmpty == true
                            ? null
                            : Text(
                                _initial(user),
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: _purple,
                                ),
                              ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton.icon(
            onPressed: _sending || _selected.isEmpty ? null : _sendInvitations,
            icon: _sending
                ? const SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.send_rounded),
            label: Text(_sending ? 'Sending…' : 'Send Invitations'),
            style: FilledButton.styleFrom(
              backgroundColor: _purple,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _note(String message) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF8E8),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.info_outline_rounded,
          color: Color(0xFF986D10),
          size: 19,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(color: _ink, fontSize: 12),
          ),
        ),
      ],
    ),
  );

  Widget _emptyState(String message, {bool retry = false}) => Center(
    child: Padding(
      padding: const EdgeInsets.all(26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.people_alt_outlined, color: _purple, size: 46),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, height: 1.4),
          ),
          if (retry)
            TextButton.icon(
              onPressed: _loadFriends,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
        ],
      ),
    ),
  );
}
