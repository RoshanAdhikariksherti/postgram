import 'package:flutter/material.dart';
import '../../core/theme/design_tokens.dart';

/// Postgram Bottom Navigation Bar
///
/// A reusable bottom navigation bar with consistent styling across the app.
/// Tab indices: 0=Home, 1=Explore, 2=Create, 3=Messages, 4=Profile
class PostgramBottomNavigationBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int>? onTap;

  const PostgramBottomNavigationBar({
    super.key,
    required this.currentIndex,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color:
                context.palette.border,
            width: 1,
          ),
        ),
        color: context.palette.background,
      ),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildNavItem(
              context,
              isDark,
              Icons.home_outlined,
              Icons.home_rounded,
              'Home',
              0,
            ),
            _buildNavItem(
              context,
              isDark,
              Icons.search_rounded,
              Icons.search_rounded,
              'Explore',
              1,
            ),
            _buildNavItem(
              context,
              isDark,
              Icons.add_circle_outline_rounded,
              Icons.add_circle_rounded,
              'Create',
              2,
              isCreate: true,
            ),
            _buildNavItem(
              context,
              isDark,
              Icons.chat_bubble_outline_rounded,
              Icons.chat_bubble_rounded,
              'Messages',
              3,
            ),
            _buildNavItem(
              context,
              isDark,
              Icons.person_outline_rounded,
              Icons.person_rounded,
              'Profile',
              4,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(
    BuildContext context,
    bool isDark,
    IconData inactiveIcon,
    IconData activeIcon,
    String label,
    int index, {
    bool isCreate = false,
  }) {
    final isSelected = currentIndex == index;
    final icon = isSelected ? activeIcon : inactiveIcon;

    // For Create tab, use purple background
    if (isCreate) {
      return GestureDetector(
        onTap: onTap != null ? () => onTap!(index) : null,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.space3,
            vertical: DesignTokens.space2,
          ),
          margin: const EdgeInsets.only(top: DesignTokens.space1),
          decoration: BoxDecoration(
            color: context.palette.brand,
            borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
          ),
          child: Icon(
            isSelected ? Icons.add_rounded : Icons.add_circle_outline_rounded,
            color: Colors.white,
            size: 24,
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: onTap != null ? () => onTap!(index) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.space2,
          vertical: DesignTokens.space2,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isSelected
                  ? context.palette.brand
                  : (context.palette.textMuted),
              size: 22,
            ),
            const SizedBox(height: DesignTokens.space1),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: isSelected
                        ? context.palette.brand
                        : (context.palette.textMuted),
                    fontWeight:
                        isSelected ? FontWeight.w700 : FontWeight.normal,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
