import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/shared/models/user_profile.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Close Friends selection screen matching a (62).png
class CloseFriendsScreen extends ConsumerStatefulWidget {
  const CloseFriendsScreen({super.key});

  @override
  ConsumerState<CloseFriendsScreen> createState() => _CloseFriendsScreenState();
}

class _CloseFriendsScreenState extends ConsumerState<CloseFriendsScreen> {
  List<UserProfile> _friends = [];
  List<UserProfile> _filteredFriends = [];
  final Set<String> _selected = {};
  final TextEditingController _searchController = TextEditingController();
  bool _loading = true;
  bool _saving = false;

  // No fake/demo friends — real following list from Firestore only.

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final following = await ref
          .read(followRepositoryProvider)
          .getFollowing(uid, limit: 100);
      final savedSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('closeFriends')
          .get();
      if (!mounted) return;

      setState(() {
        _friends = following;
        _filteredFriends = following;
        _selected
          ..clear()
          ..addAll(savedSnapshot.docs.map((doc) => doc.id));
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Close friends updated')));
      if (context.canPop()) context.pop();
      return;
    }
    setState(() => _saving = true);
    final firestore = FirebaseFirestore.instance;
    final collection = firestore
        .collection('users')
        .doc(uid)
        .collection('closeFriends');
    try {
      final existing = await collection.get();
      final existingIds = existing.docs.map((doc) => doc.id).toSet();
      final batch = firestore.batch();
      for (final id in _selected.difference(existingIds)) {
        batch.set(collection.doc(id), {
          'addedAt': FieldValue.serverTimestamp(),
        });
      }
      for (final id in existingIds.difference(_selected)) {
        batch.delete(collection.doc(id));
      }
      await batch.commit();
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Close friends updated')));
      if (context.canPop()) context.pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save close friends')),
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filterFriends(String query) {
    setState(() {
      final searchLower = query.toLowerCase();
      _filteredFriends = _friends
          .where(
            (user) =>
                user.displayName.toLowerCase().contains(searchLower) ||
                user.username.toLowerCase().contains(searchLower),
          )
          .toList();
    });
  }

  void _toggleUserSelection(String uid) {
    setState(() {
      if (!_selected.remove(uid)) _selected.add(uid);
    });
  }

  @override
  Widget build(BuildContext context) {
    const primaryViolet = Color(0xFF6425ED);

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: primaryViolet,
            size: 20,
          ),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/profile'),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Close Friends',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.search_rounded,
              color: primaryViolet,
              size: 22,
            ),
            onPressed: () => context.push('/search'),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Banner Card
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.palette.surface,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: Color(0xFFECE6F8),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.people_alt_rounded,
                    color: primaryViolet,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Share exclusively with close friends.',
                        style: TextStyle(
                          color: context.palette.textPrimary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Selected people will receive your Close Friends stories and posts.',
                        style: TextStyle(
                          color: context.palette.textSecondary,
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Search Field
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFFEBE6F5)),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: _filterFriends,
                style: TextStyle(
                  fontSize: 14,
                  color: context.palette.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'Search people',
                  hintStyle: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 14,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: context.palette.textSecondary,
                    size: 20,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Section Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'FRIENDS',
              style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Friends List
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: primaryViolet),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _filteredFriends.length,
                    itemBuilder: (context, index) {
                      final user = _filteredFriends[index];
                      final isSelected = _selected.contains(user.uid);
                      return GestureDetector(
                        onTap: () => _toggleUserSelection(user.uid),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: context.palette.surface,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: const Color(0xFFEDE8FA),
                                child: Text(
                                  user.displayName.isNotEmpty
                                      ? user.displayName
                                            .substring(0, 1)
                                            .toUpperCase()
                                      : '?',
                                  style: const TextStyle(
                                    color: primaryViolet,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      user.displayName,
                                      style: TextStyle(
                                        color: context.palette.textPrimary,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              // Radio/Checkbox Pill
                              Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isSelected
                                      ? primaryViolet
                                      : Colors.white,
                                  border: Border.all(
                                    color: isSelected
                                        ? primaryViolet
                                        : const Color(0xFFC9C4D8),
                                    width: 2,
                                  ),
                                ),
                                child: isSelected
                                    ? const Icon(
                                        Icons.check,
                                        color: Colors.white,
                                        size: 16,
                                      )
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: context.palette.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.people_outline_rounded,
                    color: primaryViolet,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${_selected.length} people selected',
                    style: const TextStyle(
                      color: primaryViolet,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryViolet,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Done',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
