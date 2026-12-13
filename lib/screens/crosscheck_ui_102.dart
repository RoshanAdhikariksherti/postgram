import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';

class CrosscheckUI102 extends StatefulWidget {
  const CrosscheckUI102({super.key});

  @override
  State<CrosscheckUI102> createState() => _CrosscheckUI102State();
}

class _CrosscheckUI102State extends State<CrosscheckUI102> {
  int _selectedTab = 0;
  int _currentNavIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F7FA),
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0.5,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: context.palette.brand,
                shape: BoxShape.circle,
              ),
              child:
                  const Icon(Icons.send_rounded, color: Colors.white, size: 16),
            ),
            const SizedBox(width: 8),
            const Text(
              'Postgram',
              style: TextStyle(
                color: Color(0xFF1E1B4B),
                fontWeight: FontWeight.w800,
                fontSize: 20,
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(96),
          child: Column(
            children: [
              // Tab bar: For You / Following
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _selectedTab = 0),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Text(
                              'For You',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: _selectedTab == 0
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: _selectedTab == 0
                                    ? context.palette.brand
                                    : context.palette.textSecondary,
                              ),
                            ),
                          ),
                          Container(
                            height: 3,
                            color: _selectedTab == 0
                                ? context.palette.brand
                                : Colors.transparent,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _selectedTab = 1),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Text(
                              'Following',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: _selectedTab == 1
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: _selectedTab == 1
                                    ? context.palette.brand
                                    : context.palette.textSecondary,
                              ),
                            ),
                          ),
                          Container(
                            height: 3,
                            color: _selectedTab == 1
                                ? context.palette.brand
                                : Colors.transparent,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              // Search Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Container(
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'Search Postgram',
                      hintStyle:
                          TextStyle(color: context.palette.textMuted, fontSize: 14),
                      prefixIcon: Icon(Icons.search_rounded,
                          color: context.palette.textMuted, size: 20),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          // Post 1: wanderlust.oli
          _buildPostCard(
            authorName: 'wanderlust.oli',
            timeAgo: '2h ago • Travel Creator',
            content:
                'Mountains are calling, and I must go. Somewhere in the Swiss Alps.',
            recommendationText:
                'Recommended for you • Followed by sarah.j and 23 others',
            likes: '1.2K',
            comments: '86',
            shares: '1.1K',
            hasImage: true,
            imageUrl:
                'https://images.unsplash.com/photo-1531366936337-7c912a4589a7?w=600',
          ),
          const SizedBox(height: 12),

          // Post 2: the.tech-guru
          _buildPostCard(
            authorName: 'the.tech-guru',
            timeAgo: "5h ago • Tech Creator",
            content:
                "AI is not the future, it's the present. Just built my first AI app in a weekend. The possibilities are insane! #AI #BuildinPublic #FutureIsNow",
            attachmentTitle: "Check out this new AI tool I built",
            attachmentSubtitle:
                "It's called Nova and it can generate... ...more",
            likes: '2.4K',
            comments: '120',
            shares: '320',
          ),
          const SizedBox(height: 12),

          // Post 3: foodie-mina
          _buildPostCard(
            authorName: 'foodie-mina',
            timeAgo: '7h ago • Food Creator',
            content:
                'Made some homemade pasta today! Simple ingredients, big flavors.',
            recommendationText:
                'Recommended for you • Followed by marco and 12 others',
            likes: '3.7K',
            comments: '208',
            shares: '650',
          ),
          const SizedBox(height: 12),

          // Post 4: mr.adventure
          _buildPostCard(
            authorName: 'mr.adventure',
            timeAgo: '1d ago • Adventure Seeker',
            content:
                'New adventures, new perspective. Life is better outside your comfort zone.',
            likes: '2.1K',
            comments: '145',
            shares: '287',
          ),
          const SizedBox(height: 16),
        ],
      ),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }

  Widget _buildPostCard({
    required String authorName,
    required String timeAgo,
    required String content,
    String? recommendationText,
    String? attachmentTitle,
    String? attachmentSubtitle,
    required String likes,
    required String comments,
    required String shares,
    bool hasImage = false,
    String? imageUrl,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Author Header
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor:
                      context.palette.brand.withValues(alpha: 0.2),
                  child: Text(
                    authorName[0].toUpperCase(),
                    style: TextStyle(
                      color: context.palette.brand,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        authorName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          color: Color(0xFF1E1B4B),
                        ),
                      ),
                      Text(
                        timeAgo,
                        style: TextStyle(
                          fontSize: 12,
                          color: context.palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.more_horiz_rounded,
                      color: context.palette.textMuted),
                  onPressed: () {},
                ),
              ],
            ),
          ),

          // Content Text
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              content,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF334155),
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Optional Image or Attachment Card
          if (hasImage) ...[
            Container(
              height: 180,
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: const Color(0xFFCBD5E1),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  imageUrl ?? '',
                  fit: BoxFit.cover,
                  width: double.infinity,
                  errorBuilder: (ctx, err, stack) => Container(
                    color: const Color(0xFFE2E8F0),
                    child: Center(
                      child: Icon(Icons.landscape_rounded,
                          size: 48, color: context.palette.textMuted),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
          ],

          if (attachmentTitle != null) ...[
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F7FA),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: context.palette.brand.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.auto_awesome_rounded,
                        color: context.palette.brand, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          attachmentTitle,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: Color(0xFF1E1B4B),
                          ),
                        ),
                        if (attachmentSubtitle != null)
                          Text(
                            attachmentSubtitle,
                            style: TextStyle(
                              fontSize: 12,
                              color: context.palette.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Recommendation tag
          if (recommendationText != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome_outlined,
                      size: 14, color: context.palette.brand),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      recommendationText,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.palette.brand,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const Divider(height: 16, indent: 12, endIndent: 12),

          // Actions bar
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.favorite_border_rounded,
                        size: 20, color: context.palette.textSecondary),
                    const SizedBox(width: 4),
                    Text(likes,
                        style: TextStyle(
                            fontSize: 13, color: context.palette.textSecondary)),
                    const SizedBox(width: 16),
                    Icon(Icons.chat_bubble_outline_rounded,
                        size: 20, color: context.palette.textSecondary),
                    const SizedBox(width: 4),
                    Text(comments,
                        style: TextStyle(
                            fontSize: 13, color: context.palette.textSecondary)),
                    const SizedBox(width: 16),
                    Icon(Icons.repeat_rounded,
                        size: 20, color: context.palette.textSecondary),
                    const SizedBox(width: 4),
                    Text(shares,
                        style: TextStyle(
                            fontSize: 13, color: context.palette.textSecondary)),
                  ],
                ),
                TextButton.icon(
                  onPressed: () {},
                  icon: Icon(Icons.bookmark_border_rounded,
                      size: 18, color: context.palette.textSecondary),
                  label: Text('Save',
                      style: TextStyle(fontSize: 13, color: context.palette.textSecondary)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavigationBar() {
    return BottomNavigationBar(
      currentIndex: _currentNavIndex,
      onTap: (idx) => setState(() => _currentNavIndex = idx),
      type: BottomNavigationBarType.fixed,
      selectedItemColor: context.palette.brand,
      unselectedItemColor: context.palette.textMuted,
      items: const [
        BottomNavigationBarItem(icon: Icon(Icons.home_rounded), label: 'Home'),
        BottomNavigationBarItem(
            icon: Icon(Icons.explore_rounded), label: 'Explore'),
        BottomNavigationBarItem(
          icon: CircleAvatar(
            radius: 18,
            backgroundColor: Color(0xFF6D28D9),
            child: Icon(Icons.add_rounded, color: Colors.white, size: 22),
          ),
          label: 'Create',
        ),
        BottomNavigationBarItem(
            icon: Icon(Icons.chat_bubble_outline_rounded), label: 'Messages'),
        BottomNavigationBarItem(
            icon: Icon(Icons.person_outline_rounded), label: 'Profile'),
      ],
    );
  }
}
