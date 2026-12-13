import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/design_system/postgram_typography.dart';

class CrosscheckUI101 extends StatefulWidget {
  const CrosscheckUI101({super.key});

  @override
  State<CrosscheckUI101> createState() => _CrosscheckUI101State();
}

class _CrosscheckUI101State extends State<CrosscheckUI101> {
  String _selectedContentPref = 'Recommended Content';
  final List<String> _selectedTopics = [
    'Travel',
    'Fitness',
    'Technology',
    'Food',
    'Art'
  ];
  final List<String> _availableTopics = [
    'Travel',
    'Fitness',
    'Technology',
    'Food',
    'Art',
    'Sports',
    'Music',
    'Gaming'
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
        title: Text(
          'Feed Preferences',
          style: PostgramTypography.heading3Style(context).copyWith(
            color: const Color(0xFF1E1B4B),
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {},
            child: Text(
              'Skip',
              style: TextStyle(
                color: context.palette.brand,
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Description Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                color: context.palette.brand.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: context.palette.brand.withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.tune_rounded,
                          color: context.palette.brand, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Personalize your feed',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: context.palette.brand,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Choose what you see more and less of on your feed. Your preferences help us show you relevant content.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: Color(0xFF475569),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Content Preferences Section
            _buildSectionHeader('Content Preferences'),
            const SizedBox(height: 8),
            RadioGroup<String>(
              groupValue: _selectedContentPref,
              onChanged: (value) {
                if (value != null) setState(() => _selectedContentPref = value);
              },
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _buildRadioTile(
                      title: 'Following Feed',
                      subtitle:
                          'See posts from people you follow in chronological order.',
                      value: 'Following Feed',
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    _buildRadioTile(
                      title: 'Recent Posts',
                      subtitle:
                          "Show recent posts first, even if you don't follow them.",
                      value: 'Recent Posts',
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    _buildRadioTile(
                      title: 'Recommended Content',
                      subtitle:
                          'See posts recommended by Postgram based on your activity.',
                      value: 'Recommended Content',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Content Language Section
            _buildSectionHeader('Content Language'),
            const SizedBox(height: 8),
            _buildLanguageCard(),
            const SizedBox(height: 20),

            // Topic Preferences Section
            _buildSectionHeader('Topic Preferences'),
            const SizedBox(height: 4),
            Text(
              "Choose topics you'd like to see more or less of.",
              style: TextStyle(fontSize: 13, color: context.palette.textSecondary),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _availableTopics.map((topic) {
                final isSelected = _selectedTopics.contains(topic);
                return FilterChip(
                  label: Text(topic),
                  selected: isSelected,
                  onSelected: (val) {
                    setState(() {
                      if (val) {
                        _selectedTopics.add(topic);
                      } else {
                        _selectedTopics.remove(topic);
                      }
                    });
                  },
                  selectedColor: context.palette.brand,
                  checkmarkColor: Colors.white,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : const Color(0xFF334155),
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  ),
                  backgroundColor: context.palette.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: isSelected
                          ? context.palette.brand
                          : const Color(0xFFCBD5E1),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),

            // Muted Keywords Section
            _buildSectionHeader('Muted Keywords'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(Icons.volume_off_rounded,
                      color: context.palette.textSecondary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Manage keywords you don't want to see in your feed.",
                          style: TextStyle(
                              fontSize: 13.5, color: Color(0xFF334155)),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '2 keywords muted',
                          style:
                              TextStyle(fontSize: 12, color: context.palette.textMuted),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded,
                      color: context.palette.textMuted),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Reset Preferences Section
            _buildSectionHeader('Reset Preferences'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reset all feed preferences to default settings.',
                          style: TextStyle(
                              fontSize: 13.5, color: Color(0xFF334155)),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () {},
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFEF4444),
                      side: const BorderSide(color: Color(0xFFFCA5A5)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Reset to default'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // Save Preferences Button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: () {},
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.palette.brand,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 2,
                ),
                child: const Text(
                  'Save Preferences',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: Color(0xFF1E1B4B),
      ),
    );
  }

  Widget _buildRadioTile({
    required String title,
    required String subtitle,
    required String value,
  }) {
    final isSelected = _selectedContentPref == value;
    return RadioListTile<String>(
      value: value,
      activeColor: context.palette.brand,
      title: Text(
        title,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
          fontSize: 14.5,
          color: const Color(0xFF1E293B),
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12.5,
          color: context.palette.textSecondary,
        ),
      ),
    );
  }

  Widget _buildLanguageCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Preferred Languages',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Select languages you want to see content in.',
                  style: TextStyle(fontSize: 12.5, color: context.palette.textSecondary),
                ),
              ],
            ),
          ),
          Row(
            children: [
              const Text(
                'English',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF6D28D9),
                  fontSize: 14,
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: context.palette.textMuted),
            ],
          ),
        ],
      ),
    );
  }
}
