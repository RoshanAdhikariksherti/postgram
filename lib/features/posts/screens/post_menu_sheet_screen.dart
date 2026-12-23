import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/shared/models/post_model.dart';

/// Post Context Menu Sheet Screen precisely matching crosscheck a (99).png
class PostMenuSheetScreen extends StatefulWidget {
  const PostMenuSheetScreen({super.key, this.post});

  final PostModel? post;

  @override
  State<PostMenuSheetScreen> createState() => _PostMenuSheetScreenState();
}

class _PostMenuSheetScreenState extends State<PostMenuSheetScreen> {
  int _bottomNavIndex = 0; // Home active
  bool _saved = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadSavedState();
  }

  Future<void> _loadSavedState() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || _postId.isEmpty) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('bookmarks')
          .doc(_postId)
          .get();
      if (mounted) setState(() => _saved = doc.exists);
    } catch (_) {}
  }

  String _fmtCount(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  String get _authorHandle => widget.post?.authorUsername.isNotEmpty == true
      ? widget.post!.authorUsername
      : 'user';

  String get _authorUid => widget.post?.authorUid ?? '';
  String get _postId => widget.post?.id ?? '';

  Future<void> _performAction(String label, Future<void> Function(String uid) action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null && uid.isNotEmpty) {
        await action(uid);
      }
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(label)));
      if (Navigator.of(context).canPop()) {
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text('Action failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleSave() => _performAction(
        _saved ? 'Removed from bookmarks' : 'Post saved to bookmarks',
        (uid) async {
          if (_postId.isEmpty) {
            setState(() => _saved = !_saved);
            return;
          }
          final ref = FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .collection('bookmarks')
              .doc(_postId);
          if (_saved) {
            await ref.delete();
          } else {
            await ref.set({
              'postId': _postId,
              'savedAt': FieldValue.serverTimestamp(),
            });
          }
          if (mounted) setState(() => _saved = !_saved);
        },
      );

  Future<void> _unfollowAuthor() => _performAction(
        'Unfollowed @$_authorHandle',
        (uid) async {
          if (_authorUid.isEmpty) return;
          final batch = FirebaseFirestore.instance.batch();
          batch.delete(FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .collection('following')
              .doc(_authorUid));
          batch.delete(FirebaseFirestore.instance
              .collection('users')
              .doc(_authorUid)
              .collection('followers')
              .doc(uid));
          await batch.commit();
        },
      );

  Future<void> _snoozeAuthor() => _performAction(
        'Snoozed @$_authorHandle for 30 days',
        (uid) async {
          if (_authorUid.isEmpty) return;
          await FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .collection('snoozed_users')
              .doc(_authorUid)
              .set({
            'authorUid': _authorUid,
            'until': Timestamp.fromDate(
              DateTime.now().add(const Duration(days: 30)),
            ),
          });
        },
      );

  Future<void> _reportPost() => _performAction(
        'Report submitted. Thank you.',
        (uid) async {
          await FirebaseFirestore.instance.collection('reports').add({
            'reporterUid': uid,
            'postId': _postId,
            'authorUid': _authorUid,
            'reason': 'User reported from post menu',
            'createdAt': FieldValue.serverTimestamp(),
          });
        },
      );

  Future<void> _muteAuthor() => _performAction(
        'Muted @$_authorHandle',
        (uid) async {
          if (_authorUid.isEmpty) return;
          await FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .collection('muted_users')
              .doc(_authorUid)
              .set({
            'authorUid': _authorUid,
            'mutedAt': FieldValue.serverTimestamp(),
          });
        },
      );

  @override
  Widget build(BuildContext context) {
    const bgDark = Color(0xFF0F0E17);
    const cardDark = Color(0xFF1B172E);
    const sheetBg = Color(0xFF241F3D);
    const purpleAccent = Color(0xFF7C3AED);

    return Scaffold(
      backgroundColor: bgDark,
      body: SafeArea(
        child: Stack(
          children: [
            // Background Post Content
            Column(
              children: [
                // Top App Bar
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new,
                            color: Colors.white, size: 20),
                        onPressed: () {
                          if (Navigator.of(context).canPop()) {
                            context.pop();
                          }
                        },
                      ),
                      const SizedBox(width: 4),
                      const SizedBox(width: 4),
                      const Flexible(
                        child: Text(
                          'Postgram',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const Spacer(),
                      const Icon(Icons.more_horiz, color: Colors.white),
                    ],
                  ),
                ),

                // Post Card
                Container(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardDark,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundColor: cardDark,
                            backgroundImage: (widget.post?.authorPhotoUrl ?? '')
                                    .isNotEmpty
                                ? NetworkImage(widget.post!.authorPhotoUrl!)
                                : null,
                            child: (widget.post?.authorPhotoUrl ?? '').isEmpty
                                ? const Icon(Icons.person,
                                    color: Colors.white54, size: 16)
                                : null,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _authorHandle.isEmpty ? 'Post' : _authorHandle,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 4),
                          if (widget.post?.authorIsVerified == true)
                            Icon(Icons.verified,
                                color: purpleAccent, size: 14),
                          const Spacer(),
                          const Icon(Icons.more_horiz,
                              color: Colors.white54, size: 18),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.post?.content ?? '',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 13, height: 1.35),
                      ),
                      if ((widget.post?.mediaUrls ?? const []).isNotEmpty) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            widget.post!.mediaUrls.first,
                            height: 150,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(Icons.favorite,
                              color: Color(0xFFA855F7), size: 18),
                          const SizedBox(width: 4),
                          Text(_fmtCount(widget.post?.likesCount ?? 0),
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 11)),
                          const SizedBox(width: 14),
                          const Icon(Icons.chat_bubble_outline,
                              color: Colors.white70, size: 16),
                          const SizedBox(width: 4),
                          Text(_fmtCount(widget.post?.commentsCount ?? 0),
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 11)),
                          const SizedBox(width: 14),
                          const Icon(Icons.repeat, color: Colors.white70, size: 16),
                          const SizedBox(width: 4),
                          Text(_fmtCount(widget.post?.repostsCount ?? 0),
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 11)),
                          const Spacer(),
                          Icon(
                              _saved ? Icons.bookmark : Icons.bookmark_border,
                              color: const Color(0xFFA855F7),
                              size: 18),
                          const SizedBox(width: 4),
                          Text(_saved ? 'Saved' : 'Save',
                              style: const TextStyle(
                                  color: Color(0xFFA855F7), fontSize: 11)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Dimmed overlay
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: 0.5),
              ),
            ),

            // Bottom Menu Sheet Card
            Positioned(
              left: 0,
              right: 0,
              bottom: 60,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                decoration: const BoxDecoration(
                  color: sheetBg,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(28),
                    topRight: Radius.circular(28),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Handle Bar
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Sheet Title
                    const Text(
                      'Post menu',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Menu Options
                    _buildMenuItem(
                      _saved ? Icons.bookmark : Icons.bookmark_border,
                      _saved ? 'Saved' : 'Save post',
                      Colors.white,
                      onTap: _toggleSave,
                    ),
                    const SizedBox(height: 14),
                    _buildMenuItem(
                      Icons.person_outline,
                      'Unfollow $_authorHandle',
                      Colors.white,
                      onTap: _unfollowAuthor,
                    ),
                    const SizedBox(height: 14),
                    _buildMenuItem(
                      Icons.nightlight_round,
                      'Snooze for 30 days',
                      Colors.white,
                      onTap: _snoozeAuthor,
                    ),
                    const SizedBox(height: 14),
                    _buildMenuItem(
                      Icons.warning_amber_rounded,
                      'Report post',
                      const Color(0xFFF87171),
                      onTap: _reportPost,
                    ),
                    const SizedBox(height: 14),
                    _buildMenuItem(
                      Icons.volume_off_outlined,
                      'Mute $_authorHandle',
                      const Color(0xFFF87171),
                      onTap: _muteAuthor,
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),

            // Bottom Navigation Bar
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFF131024),
                  border: Border(
                      top: BorderSide(color: Color(0xFF1F1A3A), width: 1)),
                ),
                padding:
                    const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                        child: _navItem(0, Icons.home_filled, 'Home',
                            purpleAccent, () => context.go('/home'))),
                    Expanded(
                      child: _navItem(1, Icons.explore_outlined, 'Explore',
                          purpleAccent, () => context.go('/explore')),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => context.push('/create-post'),
                        child: Container(
                          width: 44,
                          height: 36,
                        decoration: BoxDecoration(
                          color: purpleAccent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                         child: const Icon(Icons.add,
                             color: Colors.white, size: 24),
                       ),
                     ),
                    ),
                    Expanded(
                      child: _navItem(3, Icons.send_outlined, 'Messages',
                          purpleAccent, () => context.go('/messages')),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => context.go('/profile'),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _bottomNavIndex == 4
                                  ? purpleAccent
                                  : Colors.transparent,
                              width: 2,
                            ),
                            color: cardDark,
                            image: (widget.post?.authorPhotoUrl ?? '')
                                    .isNotEmpty
                                ? DecorationImage(
                                    image: NetworkImage(
                                        widget.post!.authorPhotoUrl!),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem(
    IconData icon,
    String text,
    Color color, {
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap ??
          () {
            if (Navigator.of(context).canPop()) {
              context.pop();
            }
          },
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _navItem(int index, IconData icon, String label, Color purplePrimary, VoidCallback onTap) {
    final isSelected = _bottomNavIndex == index;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: isSelected ? purplePrimary : context.palette.textSecondary,
            size: 24,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected ? purplePrimary : context.palette.textSecondary,
              fontSize: 10,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
