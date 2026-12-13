import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/design_system/components/postgram_nav_bar.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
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
      bottomNavigationBar: const PostgramNavHost(activeIndex: 2),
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
      loading: () =>
          LinearProgressIndicator(color: context.palette.brand, minHeight: 2),
      error: (_, __) => SizedBox.shrink(),
      data: (users) {
        if (users.isEmpty) return SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Suggestions',
                style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700)),
            SizedBox(height: 10),
            SizedBox(
              height: 112,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: users.take(8).length,
                separatorBuilder: (_, __) => SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final user = users[index];
                  final tagged = _isTagged(user);
                  return SizedBox(
                    width: 116,
                    child: Material(
                      color: context.palette.surface,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        onTap: () => _toggleTag(user),
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  _avatar(user, 20),
                                  const Spacer(),
                                  Icon(
                                    tagged
                                        ? Icons.check_circle_rounded
                                        : Icons.add_circle_outline,
                                    color: context.palette.brand,
                                    size: 19,
                                  ),
                                ],
                              ),
                              const Spacer(),
                              Text(user.username,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: context.palette.textPrimary)),
                              Text(user.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 10.5,
                                      color: context.palette.textSecondary)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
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

// Real suggested accounts.
final _suggestedProvider = FutureProvider.autoDispose<List<UserProfile>>((ref) {
  try {
    return ref.watch(profileRepositoryProvider).getSuggestedUsers(limit: 12);
  } catch (_) {
    // The screen stays usable when the backend is not reachable.
    return <UserProfile>[];
  }
});

// Live user search as the query changes.
final _searchProvider =
    FutureProvider.autoDispose.family<List<UserProfile>, String>((ref, query) {
  if (query.trim().isEmpty) return Future.value(<UserProfile>[]);
  try {
    return ref.watch(followRepositoryProvider).searchUsers(query.trim()).first;
  } catch (_) {
    return Future.value(<UserProfile>[]);
  }
});
