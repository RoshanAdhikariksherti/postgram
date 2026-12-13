import 'package:flutter/material.dart';
import 'package:postgram/core/design/app_spacing.dart';
import 'package:postgram/core/design/app_typography.dart';
import 'package:postgram/features/story_highlights/models/story_highlight_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Story Highlight Card - Displays a story highlight in a card format
class StoryHighlightCard extends StatelessWidget {
  final StoryHighlightModel highlight;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool showEdit;
  final bool showReorder;
  final bool showPinIndicator;

  const StoryHighlightCard({
    super.key,
    required this.highlight,
    this.onTap,
    this.onLongPress,
    this.showEdit = false,
    this.showReorder = false,
    this.showPinIndicator = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: p.shadow,
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Main content
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Image
                  _buildImageSection(context),

                  // Info
                  _buildInfoSection(context),
                ],
              ),
            ),

            // Pin indicator
            if (showPinIndicator && highlight.isPinned) ...[
              Positioned(
                top: AppSpacing.sm,
                right: AppSpacing.sm,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: p.card.withValues(alpha: 0.9),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.push_pin,
                    size: 16,
                    color: context.palette.brand,
                  ),
                ),
              ),
            ],

            // Edit button
            if (showEdit) ...[
              Positioned(
                top: AppSpacing.sm,
                right: AppSpacing.sm,
                child: GestureDetector(
                  onTap: onLongPress,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: p.card.withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.more_vert,
                      size: 16,
                      color: p.textPrimary,
                    ),
                  ),
                ),
              ),
            ],

            // Reorder handle
            if (showReorder) ...[
              Positioned(
                top: AppSpacing.sm,
                right: AppSpacing.sm,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: p.card.withValues(alpha: 0.9),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.drag_handle,
                    size: 16,
                    color: p.textSecondary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildImageSection(BuildContext context) {
    final p = context.palette;
    return Container(
      height: 140,
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        border: Border.all(
          color: Color(highlight.categoryColor),
          width: 3,
        ),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(13)),
        child: Image.network(
          highlight.displayImageUrl,
          fit: BoxFit.cover,
          width: double.infinity,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return Container(
              color: p.card,
              child: Center(
                child: CircularProgressIndicator(
                  value: loadingProgress.expectedTotalBytes != null
                      ? loadingProgress.cumulativeBytesLoaded /
                          loadingProgress.expectedTotalBytes!
                      : null,
                  strokeWidth: 2,
                ),
              ),
            );
          },
          errorBuilder: (context, error, stackTrace) => Container(
            color: p.card,
            child: Icon(
              highlight.categoryIcon,
              size: 48,
              color: p.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoSection(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title and view count
          Row(
            children: [
              Expanded(
                child: Text(
                  highlight.displayTitle,
                  style: AppTypography.body1.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Row(
                children: [
                  Icon(
                    Icons.remove_red_eye,
                    size: 14,
                    color: p.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    highlight.viewCount.toString(),
                    style: AppTypography.caption.copyWith(
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.xs),

          // Category
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.xs * 0.5,
                ),
                decoration: BoxDecoration(
                  color: Color(highlight.categoryColor).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      highlight.categoryIcon,
                      size: 12,
                      color: Color(highlight.categoryColor),
                    ),
                    const SizedBox(width: AppSpacing.xs * 0.5),
                    Text(
                      highlight.category,
                      style: AppTypography.caption.copyWith(
                        color: Color(highlight.categoryColor),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.xs),

          // Description (if available)
          if (highlight.description != null &&
              highlight.description!.isNotEmpty) ...[
            Text(
              highlight.description!,
              style: AppTypography.caption.copyWith(
                color: p.textSecondary,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

/// Story Highlight Grid Item - Compact version for grid view
class StoryHighlightGridItem extends StatelessWidget {
  final StoryHighlightModel highlight;
  final VoidCallback? onTap;
  final bool showTitle;

  const StoryHighlightGridItem({
    super.key,
    required this.highlight,
    this.onTap,
    this.showTitle = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Color(highlight.categoryColor),
                width: 2,
              ),
            ),
            child: ClipOval(
              child: Image.network(
                highlight.displayImageUrl,
                width: 80,
                height: 80,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    color: p.card,
                    child: Icon(Icons.image, size: 32, color: p.textMuted),
                  );
                },
                errorBuilder: (context, error, stackTrace) => Container(
                  color: p.card,
                  child: Icon(
                    highlight.categoryIcon,
                    size: 32,
                    color: p.textSecondary,
                  ),
                ),
              ),
            ),
          ),
          if (showTitle) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              highlight.displayTitle,
              style: AppTypography.caption.copyWith(
                color: p.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}

/// Story Highlight Category Picker - For selecting category when creating highlight
class StoryHighlightCategoryPicker extends StatelessWidget {
  final List<StoryHighlightCategoryModel> categories;
  final String? selectedCategory;
  final ValueChanged<String> onSelected;

  const StoryHighlightCategoryPicker({
    super.key,
    required this.categories,
    this.selectedCategory,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: 120,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final category = categories[index];
          final isSelected = selectedCategory == category.name;

          return GestureDetector(
            onTap: () => onSelected(category.name),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              decoration: BoxDecoration(
                color: isSelected ? Color(category.color) : p.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? Color(category.color) : p.border,
                  width: 2,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    category.type.categoryIcon,
                    size: 32,
                    color: isSelected ? p.onMedia : Color(category.color),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    category.name,
                    style: AppTypography.caption.copyWith(
                      color: isSelected ? p.onMedia : p.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
