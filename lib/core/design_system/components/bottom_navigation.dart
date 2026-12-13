import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/borders.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/design_system/icons.dart';
import 'package:postgram/core/design_system/spacing.dart';


/// ============================================================================
/// POSTGRAM BOTTOM NAVIGATION
/// ============================================================================
///
/// Custom bottom navigation for Postgram social networking app.
///
/// ============================================================================

class PostgramBottomNavigation extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<PostgramBottomNavItem> items;

  const PostgramBottomNavigation({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: PostgramSpacing.bottomNavHeight,
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? PostgramColors.deepDark
            : PostgramColors.whiteSurface,
        border: Border(
          top: BorderSide(
            color: Theme.of(context).brightness == Brightness.dark
                ? PostgramColors.borderDark
                : PostgramColors.borderLight,
            width: PostgramBorders.hairline,
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: items.asMap().entries.map((entry) {
          final index = entry.key;
          final item = entry.value;
          final isSelected = index == currentIndex;

          return InkWell(
            onTap: () => onTap(index),
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: PostgramSpacing.space1),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isSelected ? item.activeIcon : item.inactiveIcon,
                    size: PostgramIcons.md,
                    color: isSelected
                        ? PostgramColors.primaryViolet
                        : (Theme.of(context).brightness == Brightness.dark
                            ? PostgramColors.textMutedDark
                            : PostgramColors.textMutedLight),
                  ),
                  if (item.label != null)
                    Padding(
                      padding: const EdgeInsets.only(top: PostgramSpacing.space1),
                      child: Text(
                        item.label!,
                        style: TextStyle(
                          fontSize: 10,
                          color: isSelected
                              ? PostgramColors.primaryViolet
                              : (Theme.of(context).brightness == Brightness.dark
                                  ? PostgramColors.textMutedDark
                                  : PostgramColors.textMutedLight),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class PostgramBottomNavItem {
  final IconData activeIcon;
  final IconData inactiveIcon;
  final String? label;

  const PostgramBottomNavItem({
    required this.activeIcon,
    required this.inactiveIcon,
    this.label,
  });
}
