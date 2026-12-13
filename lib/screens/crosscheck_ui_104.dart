import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';
/// UI Implementation matching crosscheck image a (104).png (Location-Tagged Feed Screen with Top Comments)
class CrosscheckUI104 extends StatefulWidget {
  const CrosscheckUI104({super.key});

  @override
  State<CrosscheckUI104> createState() => _CrosscheckUI104State();
}

class _CrosscheckUI104State extends State<CrosscheckUI104> {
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
          preferredSize: const Size.fromHeight(40),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 16, bottom: 8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: context.palette.brand.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'For you',
                  style: TextStyle(
                    color: context.palette.brand,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          // Post 1: Alex Rivera
          _buildLocationPostCard(
            handle: 'alexrivera',
            name: 'Alex Rivera',
            timeAgo: '2h',
            isFollowing: true,
            content:
                'Morning light hits different on the weekend. #WeekendVibes',
            locationName: 'Amalfi Coast, Italy',
            likes: '1.2K',
            comments: '86',
            reposts: '184',
            shares: '412',
            commentUser: 'sarahchen',
            commentText: 'So beautiful! I need to visit here soon.',
          ),
          const SizedBox(height: 12),

          // Post 2: Maya Patel
          _buildLocationPostCard(
            handle: 'mayapatel',
            name: 'Maya Patel',
            timeAgo: '4h',
            isFollowing: false,
            content:
                'Exploring new places, one coffee at a time. #TravelDiaries #coffee',
            locationName: 'Café Lumière, Lisbon, Portugal',
            likes: '842',
            comments: '64',
            reposts: '96',
            shares: '208',
            commentUser: 'danielkim',
            commentText: 'That latte looks amazing!',
          ),
          const SizedBox(height: 12),

          // Post 3: Daniel Kim
          _buildLocationPostCard(
            handle: 'danielkim',
            name: 'Daniel Kim',
            timeAgo: '6h',
            isFollowing: false,
            content: 'City views and good vibes. #CityLife',
            locationName: 'Tokyo, Japan',
            likes: '2.3K',
            comments: '112',
            reposts: '320',
            shares: '534',
            commentUser: 'mayapatel',
            commentText: 'Love this city!',
          ),
          const SizedBox(height: 16),
        ],
      ),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }

  Widget _buildLocationPostCard({
    required String handle,
    required String name,
    required String timeAgo,
    required bool isFollowing,
    required String content,
    required String locationName,
    required String likes,
    required String comments,
    required String reposts,
    required String shares,
    required String commentUser,
    required String commentText,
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
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Author Header
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: context.palette.brand.withValues(alpha: 0.15),
                child: Text(
                  name[0].toUpperCase(),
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
                    Row(
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: Color(0xFF1E1B4B),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '• $timeAgo',
                          style: TextStyle(
                              fontSize: 12, color: context.palette.textMuted),
                        ),
                      ],
                    ),
                    Text(
                      '@$handle',
                      style: TextStyle(
                          fontSize: 12, color: context.palette.textSecondary),
                    ),
                  ],
                ),
              ),
              if (isFollowing)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Following',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF475569),
                    ),
                  ),
                )
              else
                IconButton(
                  icon: Icon(Icons.more_horiz_rounded,
                      color: context.palette.textMuted),
                  onPressed: () {},
                ),
            ],
          ),
          const SizedBox(height: 10),

          // Content
          Text(
            content,
            style: const TextStyle(
                fontSize: 14, color: Color(0xFF334155), height: 1.4),
          ),
          const SizedBox(height: 8),

          // Location Tag Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.location_on_rounded,
                    size: 14, color: Color(0xFF6D28D9)),
                const SizedBox(width: 4),
                Text(
                  locationName,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 8),

          // Actions Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.favorite_border_rounded,
                      size: 18, color: context.palette.textSecondary),
                  const SizedBox(width: 4),
                  Text(likes,
                      style: TextStyle(
                          fontSize: 12.5, color: context.palette.textSecondary)),
                ],
              ),
              Row(
                children: [
                  Icon(Icons.chat_bubble_outline_rounded,
                      size: 18, color: context.palette.textSecondary),
                  const SizedBox(width: 4),
                  Text(comments,
                      style: TextStyle(
                          fontSize: 12.5, color: context.palette.textSecondary)),
                ],
              ),
              Row(
                children: [
                  Icon(Icons.repeat_rounded,
                      size: 18, color: context.palette.textSecondary),
                  const SizedBox(width: 4),
                  Text(reposts,
                      style: TextStyle(
                          fontSize: 12.5, color: context.palette.textSecondary)),
                ],
              ),
              Row(
                children: [
                  Icon(Icons.share_outlined,
                      size: 18, color: context.palette.textSecondary),
                  const SizedBox(width: 4),
                  Text(shares,
                      style: TextStyle(
                          fontSize: 12.5, color: context.palette.textSecondary)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Featured Top Comment Box
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F7FA),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor:
                      context.palette.brand.withValues(alpha: 0.2),
                  child: Text(
                    commentUser[0].toUpperCase(),
                    style: TextStyle(
                      color: context.palette.brand,
                      fontWeight: FontWeight.bold,
                      fontSize: 10,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: const TextStyle(
                          fontSize: 12.5, color: Color(0xFF334155)),
                      children: [
                        TextSpan(
                          text: '$commentUser ',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: commentText),
                      ],
                    ),
                  ),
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
