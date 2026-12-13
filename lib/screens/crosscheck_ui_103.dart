import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';
/// UI Implementation matching crosscheck image a (103).png (Latest Feed Screen with Podcast Card & Toast)
class CrosscheckUI103 extends StatefulWidget {
  const CrosscheckUI103({super.key});

  @override
  State<CrosscheckUI103> createState() => _CrosscheckUI103State();
}

class _CrosscheckUI103State extends State<CrosscheckUI103> {
  String _activeFilter = 'Latest';
  int _currentNavIndex = 0;
  bool _isPlayingPodcast = false;

  final List<String> _filters = [
    'For you',
    'Latest',
    'Following',
    'all Groups'
  ];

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
          preferredSize: const Size.fromHeight(48),
          child: SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: _filters.length,
              separatorBuilder: (ctx, idx) => const SizedBox(width: 8),
              itemBuilder: (ctx, idx) {
                final filter = _filters[idx];
                final isSelected = filter == _activeFilter;
                return ChoiceChip(
                  label: Text(filter),
                  selected: isSelected,
                  onSelected: (val) {
                    if (val) setState(() => _activeFilter = filter);
                  },
                  selectedColor: context.palette.brand,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : const Color(0xFF475569),
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 13,
                  ),
                  backgroundColor: const Color(0xFFF1F5F9),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide.none,
                  ),
                );
              },
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(12),
            children: [
              // Post 1: emilychen
              _buildPostCard(
                authorName: 'emilychen',
                timeAgo: '3h ago',
                content:
                    'Just published a new blog post about building for the next generation of the web. Super excited to hear your thoughts! #webdevelopment',
                likes: '1.2K',
                comments: '86',
              ),
              const SizedBox(height: 12),

              // Post 2: alexdesign
              _buildPostCard(
                authorName: 'alexdesign',
                timeAgo: '5h ago',
                content:
                    'Shot a little city walk today. Golden hour never disappoints. #citylife #goldenhour',
                likes: '842',
                comments: '64',
                hasImage: true,
                imageUrl:
                    'https://images.unsplash.com/photo-1514565131-fce0801e5785?w=600',
              ),
              const SizedBox(height: 12),

              // Post 3: sophiask (Podcast audio card)
              _buildPostCard(
                authorName: 'sophiask',
                timeAgo: '7h ago',
                content:
                    'New episode out now! We had such an amazing conversation about creativity, AI, and what it means to stay human in a tech-driven world.',
                likes: '268',
                comments: '31',
                customMediaWidget: _buildPodcastCard(),
              ),
              const SizedBox(height: 12),

              // Post 4: mikeobrien
              _buildPostCard(
                authorName: 'mikeobrien',
                timeAgo: '10h ago',
                content:
                    'Grateful for this community. You all make the journey so much brighter.',
                likes: '2.4K',
                comments: '119',
                isVideo: true,
                videoDuration: '0:15',
              ),
              const SizedBox(height: 80),
            ],
          ),

          // Floating Pill Toast: Showing new posts
          Positioned(
            bottom: 16,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: context.palette.brand,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: context.palette.brand.withValues(alpha: 0.4),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.arrow_upward_rounded,
                        color: Colors.white, size: 16),
                    SizedBox(width: 8),
                    Text(
                      'Showing new posts',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }

  Widget _buildPodcastCard() {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1B4B),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: context.palette.brand,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'THE NEXT',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 8,
                      fontWeight: FontWeight.bold),
                ),
                Text(
                  'CHAPTER',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 8,
                      fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'The Next Chapter',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Creativity in the Age of AI',
                  style: TextStyle(
                    color: Color(0xFFCBD5E1),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Expanded(
                      child: LinearProgressIndicator(
                        value: 0.35,
                        backgroundColor: Color(0xFF334155),
                        color: Color(0xFFA855F7),
                        minHeight: 4,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '42 min left',
                      style: TextStyle(color: context.palette.textMuted, fontSize: 10),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () =>
                setState(() => _isPlayingPodcast = !_isPlayingPodcast),
            icon: Icon(
              _isPlayingPodcast
                  ? Icons.pause_circle_filled_rounded
                  : Icons.play_circle_fill_rounded,
              color: Colors.white,
              size: 36,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPostCard({
    required String authorName,
    required String timeAgo,
    required String content,
    required String likes,
    required String comments,
    bool hasImage = false,
    String? imageUrl,
    bool isVideo = false,
    String? videoDuration,
    Widget? customMediaWidget,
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
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Author
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor:
                      context.palette.brand.withValues(alpha: 0.15),
                  child: Text(
                    authorName[0].toUpperCase(),
                    style: TextStyle(
                      color: context.palette.brand,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  authorName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: Color(0xFF1E1B4B),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  timeAgo,
                  style:
                      TextStyle(fontSize: 12, color: context.palette.textMuted),
                ),
                const Spacer(),
                Icon(Icons.more_horiz_rounded, color: context.palette.textMuted),
              ],
            ),
            const SizedBox(height: 8),

            // Content
            Text(
              content,
              style: const TextStyle(
                  fontSize: 14, color: Color(0xFF334155), height: 1.4),
            ),

            if (customMediaWidget != null) customMediaWidget,

            if (hasImage) ...[
              const SizedBox(height: 8),
              Container(
                height: 160,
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
                        child: Icon(Icons.image_outlined,
                            size: 40, color: context.palette.textMuted),
                      ),
                    ),
                  ),
                ),
              ),
            ],

            if (isVideo) ...[
              const SizedBox(height: 8),
              Container(
                height: 140,
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(Icons.play_circle_fill_rounded,
                        color: Colors.white, size: 48),
                    if (videoDuration != null)
                      Positioned(
                        bottom: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            videoDuration,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 11),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 8),

            // Actions
            Row(
              children: [
                Icon(Icons.favorite_border_rounded,
                    size: 18, color: context.palette.textSecondary),
                const SizedBox(width: 4),
                Text(likes,
                    style: TextStyle(
                        fontSize: 13, color: context.palette.textSecondary)),
                const SizedBox(width: 20),
                Icon(Icons.chat_bubble_outline_rounded,
                    size: 18, color: context.palette.textSecondary),
                const SizedBox(width: 4),
                Text(comments,
                    style: TextStyle(
                        fontSize: 13, color: context.palette.textSecondary)),
                const Spacer(),
                Icon(Icons.share_outlined,
                    size: 18, color: context.palette.textSecondary),
                const SizedBox(width: 4),
                Text('Share',
                    style: TextStyle(fontSize: 13, color: context.palette.textSecondary)),
              ],
            ),
          ],
        ),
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
