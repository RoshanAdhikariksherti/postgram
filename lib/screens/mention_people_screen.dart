import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/utils/theme.dart';
import 'package:postgram/core/theme/design_tokens.dart';

class MentionPeopleScreen extends StatefulWidget {
  final String currentText;
  final Function(List<MentionUser>) onMentionsSelected;

  const MentionPeopleScreen({
    super.key,
    this.currentText = '',
    required this.onMentionsSelected,
  });

  @override
  State<MentionPeopleScreen> createState() => _MentionPeopleScreenState();
}

class _MentionPeopleScreenState extends State<MentionPeopleScreen> {
  List<MentionUser> _users = [];
  List<MentionUser> _filteredUsers = [];
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadFirestoreUsers();
  }

  Future<void> _loadFirestoreUsers() async {
    try {
      final currentUid = FirebaseAuth.instance.currentUser?.uid;
      final snap = await FirebaseFirestore.instance
          .collection('users')
          .limit(50)
          .get();
      if (!mounted) return;
      final loaded = snap.docs
          .where((d) => d.id != currentUid)
          .map((d) {
            final data = d.data();
            final name = (data['displayName'] ?? data['username'] ?? 'User')
                .toString();
            final username = (data['username'] ?? '').toString();
            return MentionUser(
              id: d.id,
              name: name,
              username: username.startsWith('@') ? username : '@$username',
              avatar: (data['photoUrl'] ?? '').toString(),
              isVerified: data['isVerified'] == true,
              relationship: 'Postgram',
            );
          })
          .toList();
      setState(() {
        _users = loaded;
        _applyFilter();
      });
    } catch (_) {
      // Offline or unauthenticated: the list stays empty and the empty state shows.
    }
  }

  void _applyFilter() {
    final searchLower = _searchQuery.toLowerCase();
    _filteredUsers = _users.where((user) {
      if (searchLower.isEmpty) return true;
      return user.name.toLowerCase().contains(searchLower) ||
          user.username.toLowerCase().contains(searchLower);
    }).toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filterUsers(String query) {
    setState(() {
      _searchQuery = query;
      _applyFilter();
    });
  }

  void _toggleUserSelection(String userId) {
    setState(() {
      final index = _users.indexWhere((user) => user.id == userId);
      if (index != -1) {
        _users[index].isSelected = !_users[index].isSelected;
        _applyFilter();
      }
    });
  }

  List<MentionUser> get _selectedUsers =>
      _users.where((user) => user.isSelected).toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: PostgramColors.text),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: AppBarTitleWithLogo(child: const Text(
          'Create Post',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: PostgramColors.text,
          ),
        )),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Text preview
          Container(
            margin: const EdgeInsets.all(kSpacingMD),
            padding: const EdgeInsets.all(kSpacingMD),
            decoration: BoxDecoration(
              color: PostgramColors.grayExtraLight,
              borderRadius: BorderRadius.circular(kBorderRadiusMD),
              border: Border.all(color: PostgramColors.border),
            ),
            child: Text(
              widget.currentText,
              style: const TextStyle(
                fontSize: 16,
                color: PostgramColors.text,
                height: 1.5,
              ),
            ),
          ),

          // Title
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: kSpacingMD),
            child: Text(
              'Mention People',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: PostgramColors.text,
              ),
            ),
          ),

          const SizedBox(height: kSpacingSM),

          // Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kSpacingMD),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: kSpacingMD),
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(kBorderRadiusFull),
                border: Border.all(color: context.palette.brand),
              ),
              child: Row(
                children: [
                  Text(
                    '@',
                    style: TextStyle(
                      fontSize: 16,
                      color: context.palette.brand,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: kSpacingXS),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: _filterUsers,
                      decoration: const InputDecoration(
                        hintText: 'Search for people',
                        hintStyle: TextStyle(color: PostgramColors.textMuted),
                        border: InputBorder.none,
                      ),
                      style: const TextStyle(color: PostgramColors.text),
                    ),
                  ),
                  const Icon(Icons.search, color: PostgramColors.gray),
                ],
              ),
            ),
          ),

          const SizedBox(height: kSpacingMD),

          // Users List
          Expanded(
            child: _filteredUsers.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(kSpacingLG),
                      child: Text(
                        _searchQuery.isEmpty
                            ? 'No people to mention yet.'
                            : 'No people match "$_searchQuery".',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.palette.textMuted),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding:
                        const EdgeInsets.symmetric(horizontal: kSpacingMD),
                    itemCount: _filteredUsers.length,
                    itemBuilder: (context, index) {
                      final user = _filteredUsers[index];
                      return _buildUserItem(user);
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(kSpacingMD),
        color: context.palette.surface,
        child: ElevatedButton(
          onPressed: () {
            widget.onMentionsSelected(_selectedUsers);
            Navigator.of(context).pop();
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: context.palette.brand,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: kSpacingMD),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(kBorderRadiusFull),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          child: const Text('Done'),
        ),
      ),
    );
  }

  Widget _buildUserItem(MentionUser user) {
    return GestureDetector(
      onTap: () => _toggleUserSelection(user.id),
      child: Container(
        margin: const EdgeInsets.only(bottom: kSpacingSM),
        padding: const EdgeInsets.all(kSpacingMD),
        decoration: BoxDecoration(
          color: user.isSelected ? context.palette.brandSoft : Colors.white,
          borderRadius: BorderRadius.circular(kBorderRadiusMD),
          border: Border.all(
            color: user.isSelected
                ? context.palette.brand
                : PostgramColors.border,
          ),
        ),
        child: Row(
          children: [
            // Avatar
            CircleAvatar(
              radius: 24,
              backgroundImage: AssetImage(user.avatar),
              backgroundColor: PostgramColors.grayExtraLight,
              child: Image.asset(
                user.avatar,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.person,
                  color: PostgramColors.gray,
                ),
              ),
            ),
            const SizedBox(width: kSpacingMD),

            // Name and username
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        user.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: PostgramColors.text,
                        ),
                      ),
                      if (user.isVerified)
                        Icon(
                          Icons.verified,
                          color: context.palette.brand,
                          size: 16,
                        ),
                    ],
                  ),
                  Text(
                    user.username,
                    style: const TextStyle(
                      fontSize: 14,
                      color: PostgramColors.textSecondary,
                    ),
                  ),
                  Text(
                    user.relationship,
                    style: const TextStyle(
                      fontSize: 12,
                      color: PostgramColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),

            // Checkmark
            if (user.isSelected)
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: context.palette.brand,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check,
                  color: Colors.white,
                  size: 20,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class MentionUser {
  final String id;
  final String name;
  final String username;
  final String avatar;
  final bool isVerified;
  final String relationship;
  bool isSelected;

  MentionUser({
    required this.id,
    required this.name,
    required this.username,
    required this.avatar,
    this.isVerified = false,
    required this.relationship,
    this.isSelected = false,
  });
}
