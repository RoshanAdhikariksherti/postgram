import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/messaging/repositories/chat_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/shared/models/user_profile.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Tag People Screen — real user search to tag in a post.
///
/// Search runs live against Firestore; suggested accounts come from
/// [ProfileRepository]. Selected (tagged) users are real profiles.
class TagPeopleScreen extends ConsumerStatefulWidget {
  const TagPeopleScreen({
    super.key,
    this.previewImageUrl,
    this.previewImageFile,
  });

  final String? previewImageUrl;
  final XFile? previewImageFile;

  @override
  ConsumerState<TagPeopleScreen> createState() => _TagPeopleScreenState();
}

class _TagPeopleScreenState extends ConsumerState<TagPeopleScreen> {
  final TextEditingController _searchController = TextEditingController();
  Future<Uint8List?>? _previewBytes;

  final List<UserProfile> _taggedPeople = [];
  String _query = '';

  @override
  void initState() {
    super.initState();
    final previewFile = widget.previewImageFile;
    if (previewFile != null) _previewBytes = previewFile.readAsBytes();
    _searchController.addListener(() {
      final q = _searchController.text.trim();
      if (q != _query) setState(() => _query = q);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleTag(UserProfile user) {
    setState(() {
      final idx = _taggedPeople.indexWhere((u) => u.uid == user.uid);
      if (idx >= 0) {
        _taggedPeople.removeAt(idx);
      } else {
        _taggedPeople.add(user);
      }
    });
  }

  bool _isTagged(UserProfile user) =>
      _taggedPeople.any((u) => u.uid == user.uid);

  void _done() => context.pop(_taggedPeople);

  @override
  Widget build(BuildContext context) {

    final suggestedAsync = ref.watch(_suggestedProvider);
    final searchAsync = ref.watch(_searchProvider(_query));
    final isSearching = _query.isNotEmpty;
    final currentUser = ref.watch(authStateProvider).valueOrNull;

    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: Column(
          children: [
            _topBar(currentUser?.photoURL),
            Expanded(
              child: isSearching
                  ? _searchResults(searchAsync)
                  : _browsePeople(suggestedAsync),
            ),
            _searchField(currentUser?.photoURL),
          ],
        ),
      ),
    );
  }

  Widget _topBar(String? photoUrl) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => context.pop(),
            padding: EdgeInsets.zero,
            constraints: BoxConstraints.tightFor(width: 38, height: 40),
            icon: Icon(Icons.arrow_back_ios_new_rounded,
                color: context.palette.textPrimary, size: 20),
          ),
          Expanded(
            child: Center(
              child: Text(
                'Postgram',
                style: TextStyle(
                  color: context.palette.brand,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          CircleAvatar(
            radius: 18,
            backgroundColor: context.palette.brandSoft,
            backgroundImage:
                (photoUrl ?? '').isEmpty ? null : NetworkImage(photoUrl!),
            child: (photoUrl ?? '').isEmpty
                ? Icon(Icons.person_rounded,
                    color: context.palette.brand, size: 18)
                : null,
          ),
        ],
      ),
    );
  }

  Widget _browsePeople(AsyncValue<List<UserProfile>> async) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tag People',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Search for people to tag in your post.',
            style: TextStyle(color: context.palette.textSecondary, fontSize: 15),
          ),
          SizedBox(height: 14),
          _previewAndQuickAdd(async),
          SizedBox(height: 14),
          _selectedPeopleCard(),
          SizedBox(height: 18),
          _suggestionCards(async),
        ],
      ),
    );
  }

  Widget _previewAndQuickAdd(AsyncValue<List<UserProfile>> async) {
    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.palette.border),
        boxShadow: [
          BoxShadow(
            color: context.palette.shadow.withValues(alpha: 0.035),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final previewWidth =
              (constraints.maxWidth * 0.42).clamp(118.0, 190.0);
          return Row(
            children: [
              SizedBox(
                width: previewWidth,
                height: 205,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(17),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if ((widget.previewImageUrl ?? '').isNotEmpty)
                        Image.network(
                          widget.previewImageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _previewPlaceholder(),
                        )
                      else if (_previewBytes != null)
                        FutureBuilder<Uint8List?>(
                          future: _previewBytes,
                          builder: (context, snapshot) {
                            final bytes = snapshot.data;
                            if (bytes == null) return _previewPlaceholder();
                            return Image.memory(bytes, fit: BoxFit.cover);
                          },
                        )
                      else
                        _previewPlaceholder(),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              context.palette.shadow.withValues(alpha: 0.66),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 8,
                        right: 8,
                        bottom: 8,
                        child: _taggedPeople.isEmpty
                            ? Text(
                                'Choose people to tag',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: context.palette.onMedia,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600),
                              )
                            : Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 3,
                                children: _taggedPeople.take(4).map((user) {
                                  return CircleAvatar(
                                    radius: 16,
                                    backgroundColor: context.palette.surface,
                                    backgroundImage:
                                        (user.photoUrl ?? '').isEmpty
                                            ? null
                                            : NetworkImage(user.photoUrl!),
                                    child: (user.photoUrl ?? '').isEmpty
                                        ? Text(
                                            user.displayName.isEmpty
                                                ? '?'
                                                : user.displayName[0]
                                                    .toUpperCase(),
                                            style: TextStyle(
                                                color: context.palette.brand,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700),
                                          )
                                        : null,
                                  );
                                }).toList(),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: 10),
              Expanded(child: _quickAddList(async)),
            ],
          );
        },
      ),
    );
  }

  Widget _previewPlaceholder() {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [context.palette.brand, context.palette.brandContainer],
        ),
      ),
      child: Center(
        child: Icon(Icons.photo_outlined, color: context.palette.onMedia, size: 42),
      ),
    );
  }

  Widget _quickAddList(AsyncValue<List<UserProfile>> async) {
    return async.when(
      loading: () => Center(
          child: CircularProgressIndicator(color: context.palette.brand)),
      error: (_, __) => Center(
          child: Text('Suggestions unavailable',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.palette.textSecondary, fontSize: 12))),
      data: (users) {
        if (users.isEmpty) {
          return Center(
              child: Text('No suggestions yet',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.palette.textSecondary, fontSize: 12)));
        }
        return Column(
          children: users.take(3).map(_quickPerson).toList(),
        );
      },
    );
  }

  Widget _quickPerson(UserProfile user) {
    final tagged = _isTagged(user);
    return Expanded(
      child: InkWell(
        onTap: () => _toggleTag(user),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          margin: EdgeInsets.symmetric(vertical: 3),
          padding: EdgeInsets.symmetric(horizontal: 7),
          decoration: BoxDecoration(
            color: context.palette.subtle,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: context.palette.border),
          ),
          child: Row(
            children: [
              _avatar(user, 15),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  user.username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: context.palette.textPrimary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600),
                ),
              ),
              Icon(
                tagged ? Icons.check_circle_rounded : Icons.add_circle_outline,
                color: context.palette.brand,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _selectedPeopleCard() {
    return Container(
      padding: EdgeInsets.fromLTRB(12, 10, 12, 4),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.palette.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_taggedPeople.length} people tagged',
                  style: TextStyle(
                      color: context.palette.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700),
                ),
              ),
              FilledButton(
                onPressed: _done,
                style: FilledButton.styleFrom(
                  backgroundColor: context.palette.brand,
                  padding:
                      EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  minimumSize: Size.zero,
                ),
                child: Text('Done'),
              ),
            ],
          ),
          for (final user in _taggedPeople)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: _avatar(user, 22),
              title: Text(user.username,
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: context.palette.textPrimary)),
              subtitle: Text(user.displayName,
                  style: TextStyle(color: context.palette.textSecondary)),
              trailing: IconButton(
                onPressed: () => _toggleTag(user),
                icon: Icon(Icons.close_rounded, color: context.palette.textMuted),
                tooltip: 'Remove ${user.username}',
              ),
            ),
          if (_taggedPeople.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Text(
                'Choose people from the suggestions or search below.',
                textAlign: TextAlign.center,
                style: TextStyle(color: context.palette.textSecondary, fontSize: 13),
              ),
            ),
        ],
      ),
    );
  }

  Widget _suggestionCards(AsyncValue<List<UserProfile>> async) {
    return async.when(
      loading: () => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: CircularProgressIndicator(color: context.palette.brand),
        ),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (users) {
        if (users.isEmpty) return const SizedBox.shrink();
        // A long list of people scrolls VERTICALLY (like Facebook / Telegram tag
        // pickers) instead of a cramped horizontal strip — horizontal hides
        // most suggestions and is meaningless once there are many users.
        final shown = users.take(40).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Suggestions',
                style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700)),
            SizedBox(height: 10),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: shown.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) => _personTile(shown[index]),
            ),
          ],
        );
      },
    );
  }

  Widget _searchField(String? photoUrl) {
    return Container(
      color: context.palette.background,
      padding: EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 48,
              padding: EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: context.palette.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.search_rounded,
                      color: context.palette.textSecondary, size: 21),
                  SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Search people',
                        hintStyle:
                            TextStyle(color: context.palette.textMuted, fontSize: 14),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                  if (_query.isNotEmpty)
                    IconButton(
                      onPressed: _searchController.clear,
                      icon: Icon(Icons.close_rounded,
                          color: context.palette.textMuted, size: 18),
                      tooltip: 'Clear search',
                      constraints:
                          BoxConstraints.tightFor(width: 30, height: 36),
                      padding: EdgeInsets.zero,
                    ),
                ],
              ),
            ),
          ),
          SizedBox(width: 10),
          CircleAvatar(
            radius: 21,
            backgroundColor: context.palette.brandSoft,
            backgroundImage:
                (photoUrl ?? '').isEmpty ? null : NetworkImage(photoUrl!),
            child: (photoUrl ?? '').isEmpty
                ? Icon(Icons.person_rounded,
                    color: context.palette.brand, size: 20)
                : null,
          ),
        ],
      ),
    );
  }

  Widget _searchResults(AsyncValue<List<UserProfile>> async) {
    return async.when(
      loading: () => Center(
          child: CircularProgressIndicator(color: context.palette.brand)),
      error: (e, _) => Center(
          child: Text('Could not search.', style: TextStyle(color: context.palette.textSecondary))),
      data: (users) {
        if (users.isEmpty) {
          return Center(
              child:
                  Text('No people found.', style: TextStyle(color: context.palette.textSecondary)));
        }
        return ListView.builder(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 20),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          itemCount: users.length,
          itemBuilder: (context, i) => _personTile(users[i]),
        );
      },
    );
  }

  Widget _personTile(UserProfile user) {
    final tagged = _isTagged(user);

    return Card(
      elevation: 0,
      color: context.palette.surface,
      margin: EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: context.palette.border),
      ),
      child: ListTile(
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        leading: _avatar(user, 21),
        title: Row(
          children: [
            Flexible(
              child: Text(user.username,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: context.palette.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700)),
            ),
            if (user.isVerified) ...[
              SizedBox(width: 4),
              Icon(Icons.verified, color: context.palette.brand, size: 14),
            ],
          ],
        ),
        subtitle: Text(user.displayName,
            style: TextStyle(color: context.palette.textSecondary, fontSize: 12)),
        trailing: IconButton.filledTonal(
          onPressed: () => _toggleTag(user),
          tooltip: tagged ? 'Remove tag' : 'Tag ${user.username}',
          style: IconButton.styleFrom(
            foregroundColor: tagged ? context.palette.onBrand : context.palette.brand,
            backgroundColor: tagged ? context.palette.brand : context.palette.brandSoft,
          ),
          icon: Icon(tagged ? Icons.check_rounded : Icons.add_rounded),
        ),
      ),
    );
  }

  Widget _avatar(UserProfile user, double radius) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: context.palette.brandSoft,
      backgroundImage: (user.photoUrl ?? '').isNotEmpty
          ? NetworkImage(user.photoUrl!)
          : null,
      child: (user.photoUrl ?? '').isNotEmpty
          ? null
          : Text(
              user.displayName.isNotEmpty
                  ? user.displayName[0].toUpperCase()
                  : '?',
              style: TextStyle(
                  color: context.palette.brand, fontWeight: FontWeight.w700),
            ),
    );
  }
}

// Tag-People suggestions, ranked with the same affinity idea Facebook and
// Telegram use for "who to suggest": the people you actually interact with
// surface first. Signals, strongest first:
//   1. Direct-chat recency  — exponential decay on hours since the last DM
//      (Telegram ranks forward/tag lists by recent chats).
//   2. Direct-chat frequency — how many conversations you share.
//   3. Connection           — accounts you already follow (Facebook affinity).
//   4. Verified / popularity — small tiebreak so discovery stays sensible.
// Candidate pool = following ∪ recent chat peers ∪ discovered accounts, so the
// list is never empty even for a brand-new account with no DMs yet.
final _suggestedProvider = FutureProvider.autoDispose<List<UserProfile>>((
  ref,
) async {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid ?? '';
  if (uid.isEmpty) return const <UserProfile>[];
  final followRepo = ref.watch(followRepositoryProvider);
  final profileRepo = ref.watch(profileRepositoryProvider);
  final chatRepo = ref.watch(chatRepositoryProvider);

  final results = await Future.wait(<Future<Object?>>[
    followRepo.getFollowing(uid, limit: 50),
    chatRepo.streamConversations(uid).first,
    profileRepo.getSuggestedUsers(limit: 20),
  ]);
  final following = results[0] as List<UserProfile>;
  final conversations = results[1] as List<Map<String, dynamic>>;
  final discovered = results[2] as List<UserProfile>;

  // Per-peer direct-chat signals from the conversation list.
  final lastChat = <String, DateTime>{};
  final chatCount = <String, int>{};
  for (final conv in conversations) {
    final parts = List<String>.from(conv['participants'] as List? ?? const []);
    if (parts.length != 2) continue; // direct chats only, skip group threads
    final peer = parts.firstWhere((p) => p != uid, orElse: () => '');
    if (peer.isEmpty) continue;
    chatCount[peer] = (chatCount[peer] ?? 0) + 1;
    final at = _conversationTime(conv);
    if (at != null) {
      final prev = lastChat[peer];
      if (prev == null || at.isAfter(prev)) lastChat[peer] = at;
    }
  }

  // Candidate pool, then resolve chat peers missing from following/discovered.
  final byUid = <String, UserProfile>{};
  for (final u in following) {
    byUid[u.uid] = u;
  }
  for (final u in discovered) {
    byUid.putIfAbsent(u.uid, () => u);
  }
  final missingPeers = chatCount.keys
      .where((p) => p != uid && !byUid.containsKey(p))
      .take(15)
      .toList();
  if (missingPeers.isNotEmpty) {
    final fetched = await Future.wait(
      missingPeers.map(profileRepo.getUserProfile),
    );
    for (final p in fetched) {
      if (p != null) byUid[p.uid] = p;
    }
  }

  final followingSet = following.map((u) => u.uid).toSet();
  final now = DateTime.now();

  double score(UserProfile u) {
    var s = 0.0;
    final lc = lastChat[u.uid];
    if (lc != null) {
      final hours = now.difference(lc).inHours;
      final capped = hours < 0 ? 0 : (hours > 24 * 60 ? 24 * 60 : hours);
      s += 6.0 * math.exp(-capped / 72); // ~2-day recency half-life feel
    }
    final cc = chatCount[u.uid] ?? 0;
    if (cc > 0) s += math.min(cc, 10) * 0.6;
    if (followingSet.contains(u.uid)) s += 2.5;
    if (u.isVerified) s += 0.5;
    s += (math.log(u.followersCount + 1) / math.ln10) * 0.2;
    return s;
  }

  final candidates = byUid.values.where((u) => u.uid != uid).toList()
    ..sort((a, b) => score(b).compareTo(score(a)));
  return candidates;
});

/// Activity time of a conversation doc: the ISO `lastMessageTime` when present,
/// otherwise the server `updatedAt` timestamp.
DateTime? _conversationTime(Map<String, dynamic> conv) {
  final last = conv['lastMessageTime'];
  if (last is String) return DateTime.tryParse(last)?.toLocal();
  final updated = conv['updatedAt'];
  if (updated is Timestamp) return updated.toDate();
  if (updated is String) return DateTime.tryParse(updated)?.toLocal();
  return null;
}

// Live user search as the query changes.
final _searchProvider =
    FutureProvider.autoDispose.family<List<UserProfile>, String>((ref, query) {
  if (query.trim().isEmpty) return Future.value(<UserProfile>[]);
  return ref.watch(followRepositoryProvider).searchUsers(query.trim()).first;
});
