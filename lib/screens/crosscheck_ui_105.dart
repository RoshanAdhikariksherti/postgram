import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';
/// UI Implementation matching crosscheck image a (105).png (Add Location Screen)
class CrosscheckUI105 extends StatefulWidget {
  const CrosscheckUI105({super.key});

  @override
  State<CrosscheckUI105> createState() => _CrosscheckUI105State();
}

class _CrosscheckUI105State extends State<CrosscheckUI105> {
  String? _selectedLocation = 'Empire State Building';
  final TextEditingController _searchController = TextEditingController();
  int _currentNavIndex = 0;

  final List<Map<String, String>> _nearbyLocations = [
    {
      'name': 'Empire State Building',
      'category': 'Landmark',
      'distance': '0.4 km',
    },
    {
      'name': 'The Halal Guys',
      'category': 'Restaurant',
      'distance': '0.6 km',
    },
    {
      'name': 'Madison Square Park',
      'category': 'Park',
      'distance': '0.8 km',
    },
    {
      'name': "Macy's Herald Square",
      'category': 'Shopping',
      'distance': '1.2 km',
    },
    {
      'name': 'Grand Central Terminal',
      'category': 'Transit',
      'distance': '1.4 km',
    },
  ];

  final List<Map<String, String>> _recentLocations = [
    {'name': 'Brooklyn Bridge Park', 'distance': '2.1 km'},
    {'name': 'Little Italy', 'distance': '1.8 km'},
    {'name': 'Times Square', 'distance': '1.3 km'},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F7FA),
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF1E1B4B)),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text(
          'Add Location',
          style: TextStyle(
            color: Color(0xFF1E1B4B),
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Search location bar
                  Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: context.palette.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search location',
                        hintStyle:
                            TextStyle(color: context.palette.textMuted, fontSize: 14),
                        prefixIcon: Icon(Icons.search_rounded,
                            color: context.palette.textMuted),
                        suffixIcon: const Icon(Icons.cancel_rounded,
                            color: Color(0xFFCBD5E1), size: 18),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Location access enabled card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: context.palette.brand.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: context.palette.brand.withValues(alpha: 0.2)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.location_on_rounded,
                            color: context.palette.brand, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Location access is enabled',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: Color(0xFF1E1B4B),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'You can search for places near you',
                                style: TextStyle(
                                    fontSize: 12, color: context.palette.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Nearby Locations Section
                  const Text(
                    'Nearby locations',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1E1B4B),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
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
                    child: Column(
                      children: [
                        RadioGroup<String>(
                        groupValue: _selectedLocation,
                        onChanged: (value) {
                          if (value != null) setState(() => _selectedLocation = value);
                        },
                        child: Column(
                          children: [
                            ..._nearbyLocations.map((item) {
                              final isSelected = _selectedLocation == item['name'];
                              return RadioListTile<String>(
                                value: item['name']!,
                                activeColor: context.palette.brand,
                                secondary: Icon(
                                  _getCategoryIcon(item['category']!),
                                  color: context.palette.brand,
                                ),
                                title: Text(
                                  item['name']!,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: Color(0xFF1E293B),
                                  ),
                                ),
                                subtitle: Text(
                                  '${item['category']} • ${item['distance']}',
                                  style: TextStyle(
                                      fontSize: 12, color: context.palette.textSecondary),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                        TextButton(
                          onPressed: () {},
                          child: Text(
                            'See all',
                            style: TextStyle(
                              color: context.palette.brand,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Recently selected Section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Recently selected',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1E1B4B),
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            setState(() => _recentLocations.clear()),
                        child: const Text(
                          'Clear',
                          style:
                              TextStyle(color: Color(0xFFEF4444), fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_recentLocations.isNotEmpty)
                    Column(
                      children: _recentLocations.map((loc) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: context.palette.surface,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.history_rounded,
                                  color: context.palette.textSecondary, size: 18),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '${loc['name']} • ${loc['distance']}',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    color: Color(0xFF334155),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),

          // Bottom CTA Confirm Location Button
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.palette.surface,
              border: const Border(top: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.check_circle_rounded,
                    color: Colors.white, size: 20),
                label: const Text(
                  'Confirm Location',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.palette.brand,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 2,
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'Landmark':
        return Icons.location_city_rounded;
      case 'Restaurant':
        return Icons.restaurant_rounded;
      case 'Park':
        return Icons.park_rounded;
      case 'Shopping':
        return Icons.shopping_bag_rounded;
      case 'Transit':
        return Icons.train_rounded;
      default:
        return Icons.place_rounded;
    }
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
