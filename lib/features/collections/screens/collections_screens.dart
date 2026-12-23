import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:postgram/features/bookmarks/repositories/bookmark_repository.dart';
import 'package:postgram/features/collections/repositories/collections_repository.dart';
import 'package:postgram/features/posts/repositories/post_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/shared/models/user_profile.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Collections feature matching UIUX `x (35).png` (My Collections),
/// `x (30).png` (Shared Collections), `x (22).png` (Collection detail),
/// `x (43).png` (New Collection) and `x (66).png` (Edit Collection).

int _collectionGridColumns(double width) {
  if (width >= 900) return 4;
  if (width >= 600) return 3;
  return 2;
}

final _savedPostsProvider = StreamProvider.autoDispose
    .family<List<PostModel>, String>((ref, uid) {
      return ref.watch(bookmarkRepositoryProvider).streamBookmarks(uid);
    });

final _collectionPostProvider = StreamProvider.autoDispose
    .family<PostModel?, String>((ref, postId) {
      return ref.watch(postRepositoryProvider).watchPost(postId);
    });

class MyCollectionsScreen extends ConsumerWidget {
  const MyCollectionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collections = ref.watch(collectionsStreamProvider);
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(
            Icons.arrow_back_rounded,
            color: context.palette.textPrimary,
          ),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'My Collections',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        actions: [
          IconButton(
            onPressed: () => context.push('/collections/new'),
            icon: Icon(Icons.add_rounded, color: context.palette.brand),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Text(
              'Organize the posts you love',
              style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: 12.5,
              ),
            ),
          ),
          Expanded(
            child: collections.when(
              loading: () => Center(
                child: CircularProgressIndicator(color: context.palette.brand),
              ),
              error: (e, _) => _state(
                context,
                icon: Icons.error_outline_rounded,
                title: 'Could not load collections',
                message: 'Check your connection and try again.',
                onRetry: () => ref.invalidate(collectionsStreamProvider),
              ),
              data: (list) {
                if (list.isEmpty) {
                  return _state(
                    context,
                    icon: Icons.bookmark_add_outlined,
                    title: 'No collections yet',
                    message: 'Create a collection to organize saved posts.',
                    actionLabel: 'Create Collection',
                    onAction: () => context.push('/collections/new'),
                  );
                }
                return LayoutBuilder(
                  builder: (context, constraints) => GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: _collectionGridColumns(
                        constraints.maxWidth,
                      ),
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.15,
                    ),
                    itemCount: list.length + 1,
                    itemBuilder: (context, i) {
                      if (i == list.length) {
                        return _createCard(context);
                      }
                      final c = list[i];
                      return _collectionCard(context, c);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _state(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
    VoidCallback? onRetry,
  }) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: context.palette.brand, size: 48),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.palette.textSecondary,
              fontSize: 12,
            ),
          ),
          if (onAction != null) ...[
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: onAction,
              style: ElevatedButton.styleFrom(
                backgroundColor: context.palette.brand,
                foregroundColor: context.palette.onBrand,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              child: Text(actionLabel ?? 'Retry'),
            ),
          ] else if (onRetry != null) ...[
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: onRetry,
              style: OutlinedButton.styleFrom(
                foregroundColor: context.palette.brand,
                side: BorderSide(color: context.palette.brand),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              child: const Text('Retry'),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _createCard(BuildContext context) => InkWell(
    onTap: () => context.push('/collections/new'),
    borderRadius: BorderRadius.circular(18),
    child: Container(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: context.palette.brand,
          width: 1.4,
          style: BorderStyle.solid,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_rounded, color: context.palette.brand, size: 38),
          const SizedBox(height: 8),
          Text(
            'Create Collection',
            style: TextStyle(
              color: context.palette.brand,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _collectionCard(BuildContext context, CollectionModel c) =>
      _CollectionGridCard(collection: c);
}

class _CollectionGridCard extends ConsumerWidget {
  const _CollectionGridCard({required this.collection});

  final CollectionModel collection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    final isOwner = collection.ownerId == currentUid;
    final ownerProfile = collection.ownerId == null
        ? null
        : ref.watch(profileStreamProvider(collection.ownerId!)).valueOrNull;

    return InkWell(
      onTap: () => context.push(
        '/collections/detail',
        extra: {'id': collection.id, 'ownerId': collection.ownerId},
      ),
      borderRadius: BorderRadius.circular(18),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (collection.coverUrl?.isNotEmpty == true)
              Image.network(
                collection.coverUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _collectionCoverFallback(context),
              )
            else
              _collectionCoverFallback(context),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.9),
                  ],
                  stops: const [0.22, 1],
                ),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      !collection.isPrivate
                          ? Icons.public_rounded
                          : (collection.sharedWith.isEmpty
                                ? Icons.lock_outline
                                : Icons.people_outline_rounded),
                      color: context.palette.onMedia,
                      size: 14,
                    ),
                    if (!collection.isPrivate) ...[
                      const SizedBox(width: 4),
                      Text(
                        'Public',
                        style: TextStyle(
                          color: context.palette.onMedia,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ] else if (collection.sharedWith.isNotEmpty) ...[
                      const SizedBox(width: 4),
                      Text(
                        '${collection.sharedWith.length}',
                        style: TextStyle(
                          color: context.palette.onMedia,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 11,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    collection.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.palette.onMedia,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      if (!isOwner) ...[
                        CircleAvatar(
                          radius: 9,
                          backgroundImage:
                              ownerProfile?.photoUrl?.isNotEmpty == true
                              ? NetworkImage(ownerProfile!.photoUrl!)
                              : null,
                          child: ownerProfile?.photoUrl?.isNotEmpty == true
                              ? null
                              : const Icon(Icons.person, size: 11),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            ownerProfile == null
                                ? 'Shared with you'
                                : ownerProfile.displayNameOrUsername,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.palette.onMedia,
                              fontSize: 10.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                      ],
                      Icon(
                        Icons.grid_view_rounded,
                        color: context.palette.onMedia,
                        size: 12,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${collection.postCount}',
                        style: TextStyle(
                          color: context.palette.onMedia,
                          fontSize: 10.5,
                        ),
                      ),
                      if (!isOwner) ...[
                        const SizedBox(width: 7),
                        Text(
                          'View only',
                          style: TextStyle(
                            color: context.palette.onMedia,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _collectionCoverFallback(BuildContext context) => ColoredBox(
  color: context.palette.brandSoft,
  child: Center(
    child: Icon(
      Icons.photo_library_outlined,
      color: context.palette.brand,
      size: 38,
    ),
  ),
);

class SharedCollectionsScreen extends ConsumerStatefulWidget {
  const SharedCollectionsScreen({super.key});

  @override
  ConsumerState<SharedCollectionsScreen> createState() =>
      _SharedCollectionsScreenState();
}

class _SharedCollectionsScreenState
    extends ConsumerState<SharedCollectionsScreen> {
  final _searchController = TextEditingController();
  int _selectedTab = 0;
  bool _isSearchVisible = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sharedWithMe = ref.watch(sharedCollectionsStreamProvider);
    final myCollections = ref.watch(collectionsStreamProvider);
    final publicCollections = ref.watch(publicCollectionsStreamProvider);
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(
            Icons.arrow_back_rounded,
            color: context.palette.textPrimary,
          ),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Shared Collections',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Search collections',
            onPressed: () =>
                setState(() => _isSearchVisible = !_isSearchVisible),
            icon: Icon(Icons.search, color: context.palette.brand),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Text(
              'View collections you share and those shared with you.',
              style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: 12.5,
              ),
            ),
          ),
          if (_isSearchVisible)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search collections',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close),
                  ),
                  filled: true,
                  fillColor: context.palette.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Row(
              children: [
                _collectionTab('All', 0),
                _collectionTab('Shared With Me', 1),
                _collectionTab('Shared By Me', 2),
                _collectionTab('Public', 3),
              ],
            ),
          ),
          Expanded(
            child: _buildCollectionResults(
              sharedWithMe,
              myCollections,
              publicCollections,
            ),
          ),
        ],
      ),
    );
  }

  Widget _collectionTab(String label, int index) => Expanded(
    child: Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        selected: _selectedTab == index,
        onSelected: (_) => setState(() => _selectedTab = index),
        selectedColor: context.palette.brand,
        backgroundColor: context.palette.brandSoft,
        labelStyle: TextStyle(
          color: _selectedTab == index
              ? context.palette.onBrand
              : context.palette.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
        showCheckmark: false,
      ),
    ),
  );

  Widget _buildCollectionResults(
    AsyncValue<List<CollectionModel>> sharedWithMe,
    AsyncValue<List<CollectionModel>> myCollections,
    AsyncValue<List<CollectionModel>> publicCollections,
  ) {
    final AsyncValue<List<CollectionModel>> selected;
    if (_selectedTab == 1) {
      selected = sharedWithMe;
    } else if (_selectedTab == 2) {
      selected = myCollections.whenData(
        (list) => list
            .where((collection) => collection.sharedWith.isNotEmpty)
            .toList(),
      );
    } else if (_selectedTab == 3) {
      final currentUid = FirebaseAuth.instance.currentUser?.uid;
      selected = publicCollections.whenData(
        (list) => list.where((c) => c.ownerId != currentUid).toList(),
      );
    } else if (sharedWithMe.hasError) {
      selected = sharedWithMe;
    } else if (myCollections.hasError) {
      selected = myCollections;
    } else if (sharedWithMe.isLoading || myCollections.isLoading) {
      selected = const AsyncLoading<List<CollectionModel>>();
    } else {
      final merged = <String, CollectionModel>{};
      for (final collection in [
        ...?sharedWithMe.valueOrNull,
        ...?myCollections.valueOrNull?.where(
          (collection) => collection.sharedWith.isNotEmpty,
        ),
      ]) {
        merged['${collection.ownerId}/${collection.id}'] = collection;
      }
      selected = AsyncData(merged.values.toList());
    }

    return selected.when(
      loading: () => Center(
        child: CircularProgressIndicator(color: context.palette.brand),
      ),
      error: (_, __) => _collectionMessage(
        context,
        'Could not load collections',
        'Check your connection and retry.',
      ),
      data: (collections) {
        final query = _searchController.text.trim().toLowerCase();
        final filtered = query.isEmpty
            ? collections
            : collections
                  .where(
                    (collection) =>
                        collection.name.toLowerCase().contains(query),
                  )
                  .toList();
        if (filtered.isEmpty) {
          return _collectionMessage(
            context,
            _selectedTab == 2
                ? 'You have not shared a collection'
                : (_selectedTab == 3
                      ? 'No public collections yet'
                      : 'No shared collections found'),
            query.isEmpty
                ? (_selectedTab == 3
                      ? 'Public collections people share appear here.'
                      : 'Collections shared with you or by you appear here.')
                : 'Try a different search.',
          );
        }
        return LayoutBuilder(
          builder: (context, constraints) => GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: _collectionGridColumns(constraints.maxWidth),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.15,
            ),
            itemCount: filtered.length,
            itemBuilder: (context, index) => const MyCollectionsScreen()
                ._collectionCard(context, filtered[index]),
          ),
        );
      },
    );
  }
}

/// Owner managed, read-only access for people invited to a collection.
class CollectionShareScreen extends ConsumerStatefulWidget {
  const CollectionShareScreen({
    super.key,
    required this.collectionId,
    required this.ownerId,
  });

  final String collectionId;
  final String ownerId;

  @override
  ConsumerState<CollectionShareScreen> createState() =>
      _CollectionShareScreenState();
}

class _CollectionShareScreenState extends ConsumerState<CollectionShareScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<UserProfile> _results = const [];
  final Set<String> _busyUids = {};
  String? _error;
  bool _isSearching = false;
  int _searchRevision = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid != widget.ownerId) {
      return Scaffold(
        backgroundColor: context.palette.background,
        appBar: AppBar(
          title: const AppBarTitleWithLogo(child: Text('Share Collection')),
        ),
        body: _collectionMessage(
          context,
          'Owner access required',
          'Only the collection owner can manage sharing.',
        ),
      );
    }
    final collection = ref.watch(
      collectionByIdProvider((
        ownerId: widget.ownerId,
        id: widget.collectionId,
      )),
    );
    return collection.when(
      loading: () => Scaffold(
        backgroundColor: context.palette.background,
        body: Center(
          child: CircularProgressIndicator(color: context.palette.brand),
        ),
      ),
      error: (_, __) => Scaffold(
        backgroundColor: context.palette.background,
        appBar: AppBar(
          title: const AppBarTitleWithLogo(child: Text('Share Collection')),
        ),
        body: _collectionMessage(
          context,
          'Could not load collection',
          'Check your connection and retry.',
        ),
      ),
      data: (value) {
        if (value == null) {
          return Scaffold(
            backgroundColor: context.palette.background,
            appBar: AppBar(
              title: const AppBarTitleWithLogo(child: Text('Share Collection')),
            ),
            body: _collectionMessage(
              context,
              'Collection unavailable',
              'It may have been deleted.',
            ),
          );
        }
        return Scaffold(
          backgroundColor: context.palette.background,
          appBar: AppBar(
            backgroundColor: context.palette.surface,
            elevation: 0,
            leading: IconButton(
              onPressed: () => context.pop(),
              icon: Icon(
                Icons.arrow_back_rounded,
                color: context.palette.textPrimary,
              ),
            ),
            title: AppBarTitleWithLogo(
              child: Text(
                'Share Collection',
                style: TextStyle(
                  color: context.palette.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                value.name,
                style: TextStyle(
                  color: context.palette.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'Invited people get immediate view-only access. Only you can edit; no push notification is sent.',
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 12.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 17),
              TextField(
                controller: _search,
                onChanged: _onSearchChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search by username',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _search.clear();
                            _onSearchChanged('');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                  filled: true,
                  fillColor: context.palette.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              if (_search.text.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                if (_isSearching)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: context.palette.brand,
                      ),
                    ),
                  )
                else if (_search.text.trim().length < 2)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      'Enter at least 2 characters.',
                      style: TextStyle(
                        color: context.palette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  )
                else if (_results.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      'No users found.',
                      style: TextStyle(
                        color: context.palette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  )
                else
                  ..._results.map(
                    (profile) => _personTile(
                      profile,
                      shared: value.sharedWith.contains(profile.uid),
                      onShare: () => _share(profile.uid),
                    ),
                  ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: context.palette.negative),
                ),
              ],
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'People with access',
                      style: TextStyle(
                        color: context.palette.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${value.sharedWith.length}/100',
                    style: TextStyle(
                      color: context.palette.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (value.sharedWith.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                    'No one has access yet.',
                    style: TextStyle(
                      color: context.palette.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                )
              else
                ...value.sharedWith.map(
                  (userId) => _CollectionCollaboratorTile(
                    userId: userId,
                    busy: _busyUids.contains(userId),
                    onRemove: () => _remove(userId),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _personTile(
    UserProfile profile, {
    required bool shared,
    required VoidCallback onShare,
  }) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 2),
    leading: _profileAvatar(profile),
    title: Text(
      profile.displayName,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    trailing: shared
        ? Text(
            'Shared',
            style: TextStyle(
              color: context.palette.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          )
        : FilledButton(
            onPressed: _busyUids.contains(profile.uid) ? null : onShare,
            style: FilledButton.styleFrom(
              backgroundColor: context.palette.brand,
            ),
            child: _busyUids.contains(profile.uid)
                ? SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: context.palette.onBrand,
                    ),
                  )
                : const Text('Share'),
          ),
  );

  Widget _profileAvatar(UserProfile profile) => CircleAvatar(
    backgroundColor: context.palette.brandSoft,
    foregroundImage: profile.photoUrl?.isNotEmpty == true
        ? NetworkImage(profile.photoUrl!)
        : null,
    child: profile.photoUrl?.isNotEmpty == true
        ? null
        : Icon(Icons.person_outline, color: context.palette.brand),
  );

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    final revision = ++_searchRevision;
    setState(() {
      _results = const [];
      _error = null;
      _isSearching = query.trim().length >= 2;
    });
    if (query.trim().length < 2) return;
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      try {
        final users = await ref
            .read(profileRepositoryProvider)
            .searchUsers(query.trim());
        if (!mounted || revision != _searchRevision) return;
        final ownerUid = FirebaseAuth.instance.currentUser?.uid;
        setState(() {
          _results = users
              .where((user) => user.uid != ownerUid && !user.isDeactivated)
              .toList();
          _isSearching = false;
        });
      } catch (error) {
        if (!mounted || revision != _searchRevision) return;
        setState(() {
          _isSearching = false;
          _error = 'Could not search users: $error';
        });
      }
    });
  }

  Future<void> _share(String userId) => _updateAccess(
    userId,
    () => ref
        .read(collectionsRepositoryProvider)
        .shareCollectionWithUser(widget.collectionId, userId),
  );

  Future<void> _remove(String userId) => _updateAccess(
    userId,
    () => ref
        .read(collectionsRepositoryProvider)
        .removeCollectionCollaborator(widget.collectionId, userId),
  );

  Future<void> _updateAccess(
    String userId,
    Future<void> Function() update,
  ) async {
    setState(() {
      _busyUids.add(userId);
      _error = null;
    });
    try {
      await update();
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not update access: $error');
    } finally {
      if (mounted) setState(() => _busyUids.remove(userId));
    }
  }
}

class _CollectionCollaboratorTile extends ConsumerWidget {
  const _CollectionCollaboratorTile({
    required this.userId,
    required this.busy,
    required this.onRemove,
  });

  final String userId;
  final bool busy;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileStreamProvider(userId));
    return profile.when(
      loading: () => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 2),
        leading: CircleAvatar(
          backgroundColor: context.palette.brandSoft,
          child: Icon(Icons.person_outline, color: context.palette.brand),
        ),
        title: const Text('Loading profile…'),
        trailing: _removeButton(context),
      ),
      error: (_, __) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 2),
        leading: CircleAvatar(
          backgroundColor: context.palette.brandSoft,
          child: Icon(Icons.person_outline, color: context.palette.brand),
        ),
        title: const Text('Postgram user'),
        subtitle: const Text('View only'),
        trailing: _removeButton(context),
      ),
      data: (user) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 2),
        leading: CircleAvatar(
          backgroundColor: context.palette.brandSoft,
          foregroundImage: user?.photoUrl?.isNotEmpty == true
              ? NetworkImage(user!.photoUrl!)
              : null,
          child: user?.photoUrl?.isNotEmpty == true
              ? null
              : Icon(Icons.person_outline, color: context.palette.brand),
        ),
        title: Text(
          user?.displayName ?? 'Postgram user',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '${user?.displayNameOrUsername ?? 'Postgram user'} · View only',
        ),
        trailing: _removeButton(context),
      ),
    );
  }

  Widget _removeButton(BuildContext context) => IconButton(
    tooltip: 'Remove access',
    onPressed: busy ? null : onRemove,
    icon: busy
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(
            Icons.person_remove_alt_1_outlined,
            color: context.palette.negative,
          ),
  );
}

/// Collection detail matching UIUX `x (22).png`.
class CollectionDetailScreen extends ConsumerWidget {
  const CollectionDetailScreen({
    super.key,
    required this.collectionId,
    this.ownerId = '',
  });

  final String collectionId;
  final String ownerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collectionOwnerId = ownerId.isNotEmpty
        ? ownerId
        : FirebaseAuth.instance.currentUser?.uid ?? '';
    final collectionAsync = ref.watch(
      collectionByIdProvider((ownerId: collectionOwnerId, id: collectionId)),
    );
    return collectionAsync.when(
      loading: () => Scaffold(
        backgroundColor: context.palette.background,
        body: Center(
          child: CircularProgressIndicator(color: context.palette.brand),
        ),
      ),
      error: (error, _) => Scaffold(
        backgroundColor: context.palette.background,
        appBar: AppBar(
          title: const AppBarTitleWithLogo(child: Text('Collection')),
        ),
        body: _collectionMessage(
          context,
          'Could not load collection',
          'Check your connection and try again.',
        ),
      ),
      data: (collection) => collection == null
          ? Scaffold(
              backgroundColor: context.palette.background,
              appBar: AppBar(
                title: const AppBarTitleWithLogo(child: Text('Collection')),
              ),
              body: _collectionMessage(
                context,
                'Collection unavailable',
                'It may have been deleted.',
              ),
            )
          : _buildCollection(context, ref, collection),
    );
  }

  Widget _buildCollection(
    BuildContext context,
    WidgetRef ref,
    CollectionModel collection,
  ) {
    final isOwner =
        collection.ownerId == FirebaseAuth.instance.currentUser?.uid;
    return Scaffold(
      backgroundColor: context.palette.background,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 180,
            pinned: true,
            backgroundColor: context.palette.brandContainer,
            leading: IconButton(
              onPressed: () => context.pop(),
              icon: Icon(
                Icons.arrow_back_rounded,
                color: context.palette.onBrand,
              ),
            ),
            actions: [
              if (isOwner)
                IconButton(
                  tooltip: 'Share collection',
                  onPressed: () => context.push(
                    '/collections/share',
                    extra: {'id': collection.id, 'ownerId': collection.ownerId},
                  ),
                  icon: Icon(
                    Icons.person_add_alt_1_outlined,
                    color: context.palette.onBrand,
                  ),
                ),
              if (!isOwner)
                IconButton(
                  tooltip: 'Leave collection',
                  onPressed: () => _leaveCollection(context, ref, collection),
                  icon: Icon(Icons.exit_to_app, color: context.palette.onBrand),
                ),
              if (isOwner)
                IconButton(
                  tooltip: 'Edit collection',
                  onPressed: () => context.push(
                    '/collections/edit',
                    extra: {
                      'id': collection.id,
                      'name': collection.name,
                      'ownerId': collection.ownerId,
                    },
                  ),
                  icon: Icon(
                    Icons.edit_outlined,
                    color: context.palette.onBrand,
                  ),
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                collection.name,
                style: TextStyle(
                  color: context.palette.onBrand,
                  fontWeight: FontWeight.w700,
                ),
              ),
              background: collection.coverUrl?.isNotEmpty == true
                  ? Image.network(
                      collection.coverUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          _detailCoverFallback(context),
                    )
                  : _detailCoverFallback(context),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (collection.description?.trim().isNotEmpty == true)
                    Text(
                      collection.description!,
                      style: TextStyle(
                        color: context.palette.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (!isOwner)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Shared with you · View only',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (isOwner)
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => context.push(
                              '/collections/add-items',
                              extra: collection.id,
                            ),
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Add items'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: context.palette.brand,
                              side: BorderSide(color: context.palette.brand),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => context.push(
                              '/collections/share',
                              extra: {
                                'id': collection.id,
                                'ownerId': collection.ownerId,
                              },
                            ),
                            icon: const Icon(Icons.person_add_alt_1_outlined),
                            label: const Text('Share'),
                            style: FilledButton.styleFrom(
                              backgroundColor: context.palette.brand,
                            ),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text(
                        '${collection.postCount} saved post${collection.postCount == 1 ? '' : 's'}',
                        style: TextStyle(
                          color: context.palette.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(width: 10),
                      _privacyChip(context, collection),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (collection.postIds.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _collectionMessage(
                context,
                'No posts saved here',
                'Add posts from your saved bookmarks.',
              ),
            )
          else
            SliverLayoutBuilder(
              builder: (context, constraints) => SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid.builder(
                  itemCount: collection.postIds.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: _collectionGridColumns(
                      constraints.crossAxisExtent,
                    ),
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.12,
                  ),
                  itemBuilder: (context, index) => _CollectionPostTile(
                    postId: collection.postIds[index],
                    collectionId: collection.id,
                    canRemove: isOwner,
                  ),
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  Future<void> _leaveCollection(
    BuildContext context,
    WidgetRef ref,
    CollectionModel collection,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Leave shared collection?'),
        content: const Text(
          'You will lose access to this collection and its saved posts.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(collectionsRepositoryProvider)
          .leaveSharedCollection(
            ownerId: collection.ownerId ?? '',
            collectionId: collection.id,
          );
      if (context.mounted) context.go('/collections/shared');
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not leave collection: $error')),
        );
      }
    }
  }
}

class _CollectionPostTile extends ConsumerWidget {
  const _CollectionPostTile({
    required this.postId,
    required this.collectionId,
    required this.canRemove,
  });

  final String postId;
  final String collectionId;
  final bool canRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(_collectionPostProvider(postId))
        .when(
          loading: () => ColoredBox(
            color: context.palette.brandSoft,
            child: Center(
              child: CircularProgressIndicator(color: context.palette.brand),
            ),
          ),
          error: (_, __) => _missingPostTile(context),
          data: (post) {
            if (post == null) return _missingPostTile(context);
            final imageUrl = post.mediaUrls.isNotEmpty
                ? post.mediaUrls.first
                : post.videoUrl;
            return InkWell(
              onTap: () => context.push('/post/${post.id}'),
              borderRadius: BorderRadius.circular(14),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (post.mediaUrls.isNotEmpty &&
                        post.mediaUrls.first.isNotEmpty)
                      Image.network(
                        imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _missingPostTile(context),
                      )
                    else
                      ColoredBox(
                        color: context.palette.brandSoft,
                        child: Icon(
                          Icons.article_outlined,
                          color: context.palette.brand,
                          size: 38,
                        ),
                      ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        color: Colors.black.withValues(alpha: 0.6),
                        child: Text(
                          post.content.isEmpty
                              ? post.displayNameOrUsername
                              : post.content,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.palette.onBrand,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ),
                    if (canRemove)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: IconButton.filledTonal(
                          tooltip: 'Remove from collection',
                          onPressed: () => _removePost(context, ref),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
  }

  Future<void> _removePost(BuildContext context, WidgetRef ref) async {
    try {
      await ref
          .read(collectionsRepositoryProvider)
          .removePost(collectionId, postId);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not remove post: $error')),
        );
      }
    }
  }

  Widget _missingPostTile(BuildContext context) => ColoredBox(
    color: context.palette.brandSoft,
    child: Center(
      child: Text(
        'Post unavailable',
        style: TextStyle(color: context.palette.textSecondary, fontSize: 12),
      ),
    ),
  );
}

class CollectionSavedPostsScreen extends ConsumerStatefulWidget {
  const CollectionSavedPostsScreen({super.key, required this.collectionId});

  final String collectionId;

  @override
  ConsumerState<CollectionSavedPostsScreen> createState() =>
      _CollectionSavedPostsScreenState();
}

class _CollectionSavedPostsScreenState
    extends ConsumerState<CollectionSavedPostsScreen> {
  Set<String>? _selectedPostIds;
  bool _isSaving = false;

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final collectionAsync = ref.watch(
      collectionByIdProvider((ownerId: uid ?? '', id: widget.collectionId)),
    );
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        title: const AppBarTitleWithLogo(child: Text('Add Saved Posts')),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _saveSelection,
            child: Text(
              _isSaving ? 'Saving…' : 'Save',
              style: TextStyle(color: context.palette.brand),
            ),
          ),
        ],
      ),
      body: uid == null
          ? _collectionMessage(
              context,
              'Sign in required',
              'Sign in to manage saved posts.',
            )
          : collectionAsync.when(
              loading: () => Center(
                child: CircularProgressIndicator(color: context.palette.brand),
              ),
              error: (_, __) => _collectionMessage(
                context,
                'Could not load collection',
                'Try again in a moment.',
              ),
              data: (collection) {
                if (collection == null) {
                  return _collectionMessage(
                    context,
                    'Collection unavailable',
                    'It may have been removed.',
                  );
                }
                _selectedPostIds ??= collection.postIds.toSet();
                return ref
                    .watch(_savedPostsProvider(uid))
                    .when(
                      loading: () => Center(
                        child: CircularProgressIndicator(
                          color: context.palette.brand,
                        ),
                      ),
                      error: (_, __) => _collectionMessage(
                        context,
                        'Could not load saved posts',
                        'Try again in a moment.',
                      ),
                      data: (posts) => posts.isEmpty
                          ? _collectionMessage(
                              context,
                              'No saved posts yet',
                              'Bookmark a post first, then add it to this collection.',
                            )
                          : ListView.separated(
                              itemCount: posts.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 0),
                              itemBuilder: (context, index) {
                                final post = posts[index];
                                final selected = _selectedPostIds!.contains(
                                  post.id,
                                );
                                return CheckboxListTile(
                                  value: selected,
                                  activeColor: context.palette.brand,
                                  onChanged: (value) => setState(() {
                                    if (value == true) {
                                      _selectedPostIds!.add(post.id);
                                    } else {
                                      _selectedPostIds!.remove(post.id);
                                    }
                                  }),
                                  secondary: CircleAvatar(
                                    backgroundImage: post.mediaUrls.isNotEmpty
                                        ? NetworkImage(post.mediaUrls.first)
                                        : null,
                                    child: post.mediaUrls.isEmpty
                                        ? const Icon(Icons.article_outlined)
                                        : null,
                                  ),
                                  title: Text(
                                    post.content.isEmpty
                                        ? post.displayNameOrUsername
                                        : post.content,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              },
                            ),
                    );
              },
            ),
    );
  }

  Future<void> _saveSelection() async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final collection = ref
        .read(collectionByIdProvider((ownerId: uid, id: widget.collectionId)))
        .valueOrNull;
    if (collection == null || _selectedPostIds == null) return;
    setState(() => _isSaving = true);
    try {
      final selected = _selectedPostIds!;
      final toAdd = selected.difference(collection.postIds.toSet());
      final toRemove = collection.postIds.toSet().difference(selected);
      final repository = ref.read(collectionsRepositoryProvider);
      await Future.wait([
        ...toAdd.map((id) => repository.savePost(widget.collectionId, id)),
        ...toRemove.map((id) => repository.removePost(widget.collectionId, id)),
      ]);
      if (mounted) context.pop();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save collection posts: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

Widget _privacyChip(BuildContext context, CollectionModel collection) {
  final isPublic = !collection.isPrivate;
  final color = isPublic ? context.palette.positive : context.palette.brand;
  final label = isPublic
      ? 'Public'
      : (collection.sharedWith.isEmpty
            ? 'Private'
            : 'Shared · ${collection.sharedWith.length}');
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.4)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          isPublic
              ? Icons.public_rounded
              : (collection.sharedWith.isEmpty
                    ? Icons.lock_outline_rounded
                    : Icons.people_outline_rounded),
          size: 13,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

Widget _collectionMessage(
  BuildContext context,
  String title,
  String message,
) => Center(
  child: Padding(
    padding: const EdgeInsets.all(28),
    child: SingleChildScrollView(
      child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.bookmarks_outlined, color: context.palette.brand, size: 46),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: context.palette.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.palette.textSecondary, fontSize: 12),
        ),
      ],
    ),
    ),
  ),
);

Widget _detailCoverFallback(BuildContext context) => DecoratedBox(
  decoration: BoxDecoration(
    gradient: LinearGradient(
      colors: [context.palette.brandContainer, context.palette.brand],
    ),
  ),
  child: Center(
    child: Icon(
      Icons.bookmarks_outlined,
      color: context.palette.onMedia.withValues(alpha: 0.7),
      size: 44,
    ),
  ),
);

/// New / edit collection form matching UIUX `x (43).png` and `x (66).png`.
class CollectionFormScreen extends ConsumerStatefulWidget {
  const CollectionFormScreen({
    super.key,
    this.collectionId,
    this.collectionName,
    this.isEdit = false,
  });

  final String? collectionId;
  final String? collectionName;
  final bool isEdit;

  @override
  ConsumerState<CollectionFormScreen> createState() =>
      _CollectionFormScreenState();
}

class _CollectionFormScreenState extends ConsumerState<CollectionFormScreen> {
  late final TextEditingController _name;
  late final TextEditingController _desc;
  final _picker = ImagePicker();
  XFile? _coverFile;
  Uint8List? _coverBytes;
  String? _coverUrl;
  bool _isPrivate = true;
  bool _isSaving = false;
  bool _isPickingCover = false;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.collectionName ?? '');
    _desc = TextEditingController();
  }

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final collection = widget.isEdit && widget.collectionId != null
        ? ref.watch(
            collectionByIdProvider((ownerId: uid, id: widget.collectionId!)),
          )
        : null;
    final existing = collection?.valueOrNull;
    if (!_initialized && existing != null) {
      _initialized = true;
      _name.text = existing.name;
      _desc.text = existing.description ?? '';
      _coverUrl = existing.coverUrl;
      _isPrivate = existing.isPrivate;
    }
    if (widget.isEdit && collection?.isLoading == true) {
      return Scaffold(
        backgroundColor: context.palette.background,
        body: Center(
          child: CircularProgressIndicator(color: context.palette.brand),
        ),
      );
    }
    if (widget.isEdit && existing == null) {
      return Scaffold(
        backgroundColor: context.palette.background,
        appBar: AppBar(
          title: const AppBarTitleWithLogo(child: Text('Edit Collection')),
        ),
        body: _collectionMessage(
          context,
          'Collection unavailable',
          'It may have been deleted.',
        ),
      );
    }
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(Icons.close_rounded, color: context.palette.textPrimary),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            widget.isEdit ? 'Edit Collection' : 'New Collection',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _save,
            child: Text(
              _isSaving
                  ? 'Saving…'
                  : widget.isEdit
                  ? 'Save'
                  : 'Create',
              style: TextStyle(
                color: context.palette.brand,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InkWell(
            onTap: _isPickingCover ? null : _pickCover,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              height: 150,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  colors: [
                    context.palette.brandSoft,
                    context.palette.brandContainer,
                  ],
                ),
                image: _coverBytes != null
                    ? DecorationImage(
                        image: MemoryImage(_coverBytes!),
                        fit: BoxFit.cover,
                      )
                    : (_coverUrl?.isNotEmpty == true
                          ? DecorationImage(
                              image: NetworkImage(_coverUrl!),
                              fit: BoxFit.cover,
                            )
                          : null),
              ),
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: context.palette.surface.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_isPickingCover)
                          const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else
                          Icon(
                            Icons.add_photo_alternate_outlined,
                            color: context.palette.brand,
                            size: 20,
                          ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            _coverUrl == null && _coverBytes == null
                                ? 'Select Cover Image'
                                : 'Change Cover Image',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.palette.brand,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Collection Name',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _name,
            decoration: InputDecoration(
              hintText: 'e.g. Travel Inspiration',
              filled: true,
              fillColor: context.palette.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(13),
                borderSide: BorderSide(color: context.palette.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(13),
                borderSide: BorderSide(color: context.palette.border),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Description',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _desc,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'What is this collection about?',
              filled: true,
              fillColor: context.palette.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(13),
                borderSide: BorderSide(color: context.palette.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(13),
                borderSide: BorderSide(color: context.palette.border),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Privacy Settings',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 8),
          _privacyCard(),
          if (widget.isEdit) ...[
            const SizedBox(height: 18),
            Container(
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: context.palette.negative.withValues(alpha: 0.3),
                ),
              ),
              child: ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: context.palette.negative,
                ),
                title: Text(
                  'Delete Collection',
                  style: TextStyle(
                    color: context.palette.negative,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: _confirmDelete,
              ),
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isSaving ? null : _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: context.palette.brand,
                foregroundColor: context.palette.onBrand,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                _isSaving
                    ? 'Saving…'
                    : widget.isEdit
                    ? 'Save Changes'
                    : 'Create Collection',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _privacyCard() => Container(
    padding: const EdgeInsets.all(6),
    decoration: BoxDecoration(
      color: context.palette.surface,
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: context.palette.brand, width: 1.5),
    ),
    child: Row(
      children: [
        Expanded(
          child: _privacyOption(
            icon: Icons.lock_outline_rounded,
            title: 'Private',
            subtitle: 'Only you and invited people',
            selected: _isPrivate,
            onTap: () => setState(() => _isPrivate = true),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _privacyOption(
            icon: Icons.public_rounded,
            title: 'Public',
            subtitle: 'Anyone can discover it',
            selected: !_isPrivate,
            onTap: () => setState(() => _isPrivate = false),
          ),
        ),
      ],
    ),
  );

  Widget _privacyOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool selected,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(9),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: selected ? context.palette.brand : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 18,
            color: selected
                ? context.palette.onBrand
                : context.palette.textSecondary,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: selected
                        ? context.palette.onBrand
                        : context.palette.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected
                        ? context.palette.onBrand
                        : context.palette.textSecondary,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          if (selected)
            Icon(
              Icons.check_circle_rounded,
              size: 18,
              color: context.palette.onBrand,
            ),
        ],
      ),
    ),
  );

  Future<void> _pickCover() async {
    setState(() => _isPickingCover = true);
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1800,
        imageQuality: 88,
      );
      if (image == null) return;
      if (rejectOversizedMedia(
        context,
        image,
        maxBytes: MediaSizeLimits.postMaxImageBytes,
        mediaLabel: 'cover photo',
      )) {
        return;
      }
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      setState(() {
        _coverFile = image;
        _coverBytes = bytes;
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not select cover image: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isPickingCover = false);
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final description = _desc.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Enter a collection name.')));
      return;
    }
    setState(() => _isSaving = true);
    String? createdCollectionId;
    String? newCoverUrl;
    try {
      final repository = ref.read(collectionsRepositoryProvider);
      var uploadedCoverUrl = _coverUrl;
      if (_coverFile != null) {
        if (widget.isEdit) {
          uploadedCoverUrl = await repository.uploadCover(
            widget.collectionId!,
            _coverFile!,
          );
          newCoverUrl = uploadedCoverUrl;
        }
      }
      if (widget.isEdit) {
        await repository.updateCollection(
          widget.collectionId!,
          name: name,
          description: description,
          isPrivate: _isPrivate,
          coverUrl: uploadedCoverUrl,
        );
      } else {
        createdCollectionId = await repository.createCollection(
          name: name,
          description: description.isEmpty ? null : description,
          isPrivate: _isPrivate,
        );
        if (_coverFile != null) {
          uploadedCoverUrl = await repository.uploadCover(
            createdCollectionId,
            _coverFile!,
          );
          newCoverUrl = uploadedCoverUrl;
          await repository.updateCollection(
            createdCollectionId,
            coverUrl: uploadedCoverUrl,
          );
        }
      }
      if (_coverFile != null &&
          _coverUrl != null &&
          uploadedCoverUrl != _coverUrl) {
        try {
          await repository.deleteOwnedCover(_coverUrl);
        } catch (_) {
          // The metadata now points to the new cover; an old orphaned object
          // does not change whether the collection save succeeded.
        }
      }
      if (mounted) context.pop();
    } catch (error) {
      final repository = ref.read(collectionsRepositoryProvider);
      if (createdCollectionId != null) {
        try {
          await repository.deleteCollection(createdCollectionId);
        } catch (_) {}
      }
      if (newCoverUrl != null) {
        try {
          await repository.deleteOwnedCover(newCoverUrl);
        } catch (_) {}
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save collection: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete collection?'),
        content: const Text(
          'This removes the collection and its post grouping. Saved bookmarks themselves stay in your account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isSaving = true);
    try {
      final repository = ref.read(collectionsRepositoryProvider);
      await repository.deleteCollection(widget.collectionId!);
      try {
        await repository.deleteOwnedCover(_coverUrl);
      } catch (_) {
        // The collection is already deleted. Storage cleanup is best effort.
      }
      if (mounted) context.go('/collections');
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete collection: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
