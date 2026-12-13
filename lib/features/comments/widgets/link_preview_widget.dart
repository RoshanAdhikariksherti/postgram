import 'package:flutter/material.dart';


import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/design_system/postgram_typography.dart';

/// Widget to display a rich link preview in comments
class LinkPreviewWidget extends StatelessWidget {
  final String url;
  final String? title;
  final String? description;
  final String? imageUrl;
  final String? domain;

  const LinkPreviewWidget({
    super.key,
    required this.url,
    this.title,
    this.description,
    this.imageUrl,
    this.domain,
  });

  // Extract domain from URL if not provided
  String _getDomain() {
    if (domain != null && domain!.isNotEmpty) {
      return domain!;
    }

    try {
      final uri = Uri.parse(url);
      return uri.host.replaceAll('www.', '');
    } catch (e) {
      return url;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final textColor = context.palette.textPrimary;
    final subtitleColor = context.palette.textSecondary;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: PostgramSpacing.space2),
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: isDarkMode
            ? context.palette.surface
            : context.palette.surface,
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        border: Border.all(
          color: isDarkMode
              ? context.palette.border
              : context.palette.border,
          width: 1.0,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Link icon
          Container(
            padding: const EdgeInsets.all(PostgramSpacing.space2),
            decoration: BoxDecoration(
              color: context.palette.brand,
              borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
            ),
            child: Icon(
              Icons.link_rounded,
              color: context.palette.onBrand,
              size: 16,
            ),
          ),
          const SizedBox(width: PostgramSpacing.space2),

          // Link content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Domain/URL
                Text(
                  _getDomain(),
                  style: TextStyle(
                    fontFamily: PostgramTypography.fontFamily,
                    fontSize: PostgramTypography.captionSmall,
                    fontWeight: PostgramTypography.weightMedium,
                    color: context.palette.brand,
                  ),
                ),
                const SizedBox(height: PostgramSpacing.space1),

                // Title
                if (title != null && title!.isNotEmpty) ...[
                  Text(
                    title!,
                    style: TextStyle(
                      fontFamily: PostgramTypography.fontFamily,
                      fontSize: PostgramTypography.body,
                      fontWeight: PostgramTypography.weightSemiBold,
                      color: textColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: PostgramSpacing.space1),
                ],

                // Description
                if (description != null && description!.isNotEmpty) ...[
                  Text(
                    description!,
                    style: TextStyle(
                      fontFamily: PostgramTypography.fontFamily,
                      fontSize: PostgramTypography.caption,
                      color: subtitleColor,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),

          // Preview image (if available)
          if (imageUrl != null && imageUrl!.isNotEmpty) ...[
            const SizedBox(width: PostgramSpacing.space2),
            ClipRRect(
              borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
              child: Image.network(
                imageUrl!,
                width: 80,
                height: 60,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  width: 80,
                  height: 60,
                  color: isDarkMode
                      ? context.palette.surface
                      : context.palette.surface,
                  child: Center(
                    child: Icon(
                      Icons.image_not_supported_outlined,
                      size: 24,
                      color: subtitleColor,
                    ),
                  ),
                ),
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    width: 80,
                    height: 60,
                    color: isDarkMode
                        ? context.palette.surface
                        : context.palette.surface,
                    child: Center(
                      child: CircularProgressIndicator(
                        value: loadingProgress.expectedTotalBytes != null
                            ? loadingProgress.cumulativeBytesLoaded /
                                loadingProgress.expectedTotalBytes!
                            : null,
                        color: context.palette.brand,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Simplified link preview for small URLs
class SimpleLinkPreview extends StatelessWidget {
  final String url;

  const SimpleLinkPreview({super.key, required this.url});

  String _getDomain() {
    try {
      final uri = Uri.parse(url);
      return uri.host.replaceAll('www.', '');
    } catch (e) {
      return url;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.space2,
        vertical: PostgramSpacing.space1,
      ),
      decoration: BoxDecoration(
        color: isDarkMode
            ? context.palette.surface
            : context.palette.surface,
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        border: Border.all(
          color: isDarkMode
              ? context.palette.border
              : context.palette.border,
          width: 0.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.link_rounded,
            color: context.palette.brand,
            size: 14,
          ),
          const SizedBox(width: PostgramSpacing.space1),
          Text(
            _getDomain(),
            style: TextStyle(
              fontFamily: PostgramTypography.fontFamily,
              fontSize: PostgramTypography.caption,
              color: context.palette.brand,
            ),
          ),
        ],
      ),
    );
  }
}
