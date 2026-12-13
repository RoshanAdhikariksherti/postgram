import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:postgram/features/links/repositories/link_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/core/design_system/components/app_bar.dart';
import 'package:postgram/core/design_system/components/buttons.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/design_system/postgram_spacing.dart';


/// ============================================================================
/// ADD LINK SCREEN
/// ============================================================================
///
/// Screen for adding a link to user profile.
/// Matches the design from the first image.
///
/// ============================================================================

class AddLinkScreen extends StatefulWidget {
  final String? initialUrl;
  final VoidCallback? onLinkAdded;

  const AddLinkScreen({
    super.key,
    this.initialUrl,
    this.onLinkAdded,
  });

  @override
  State<AddLinkScreen> createState() => _AddLinkScreenState();
}

class _AddLinkScreenState extends State<AddLinkScreen> {
  final TextEditingController _urlController = TextEditingController();
  final FocusNode _urlFocusNode = FocusNode();
  bool _isLoading = false;
  LinkPreviewData? _previewData;

  @override
  void initState() {
    super.initState();
    if (widget.initialUrl != null && widget.initialUrl!.isNotEmpty) {
      _urlController.text = widget.initialUrl!;
      _fetchPreview(widget.initialUrl!);
    }
    _urlController.addListener(_onUrlChanged);
    _urlFocusNode.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _urlController.removeListener(_onUrlChanged);
    _urlController.dispose();
    _urlFocusNode.removeListener(_onFocusChanged);
    _urlFocusNode.dispose();
    super.dispose();
  }

  void _onUrlChanged() {
    // Debounce preview fetching
  }

  void _onFocusChanged() {
    setState(() {}); // Refresh UI based on focus
  }

  Future<void> _fetchPreview(String url) async {
    final preview = await LinkRepository().fetchLinkPreview(url);
    if (!mounted) return;
    setState(() {
      _previewData = LinkPreviewData(
        url: url,
        title: preview.title ?? '',
        description: preview.description ?? '',
        imageUrl: preview.imageUrl,
        siteName: preview.domain ?? url,
        isVerified: false,
      );
    });
  }

  Future<void> _submit() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) return;

    setState(() => _isLoading = true);

    // Validate URL
    if (!(Uri.tryParse(url)?.hasAbsolutePath ?? false)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid URL')),
      );
      setState(() => _isLoading = false);
      return;
    }

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please sign in to save a link')),
        );
      }
      return;
    }

    try {
      await ProfileRepository().updateWebsite(uid, url);
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the link. Try again.')),
        );
      }
      return;
    }

    if (mounted) {
      if (widget.onLinkAdded != null) {
        widget.onLinkAdded!();
      }
      Navigator.of(context).pop(url);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasPreview = _previewData != null;

    return Scaffold(
      backgroundColor: isDark ? context.palette.background : Colors.white,
      appBar: PostgramAppBar(
        title: 'Add Link',
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: theme.colorScheme.onSurface,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Cancel',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: context.palette.brand,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: PostgramSpacing.medium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: PostgramSpacing.medium),

            // URL Input
            Text(
              'URL',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
             SizedBox(height: PostgramSpacing.small),

            _buildUrlInput(context),
            const SizedBox(height: PostgramSpacing.medium),

            // Link Preview
            if (hasPreview) ...[
              _buildPreviewCard(context),
              const SizedBox(height: PostgramSpacing.medium),
            ],

            // Add Link Button
            PostgramButton(
              onPressed: _urlController.text.trim().isEmpty ? null : _submit,
              isLoading: _isLoading,
              child: Text(
                'Add Link',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            const SizedBox(height: PostgramSpacing.medium),

            // Helper text
            Center(
              child: Text.rich(
                TextSpan(
                  text: 'Links help people discover more about what you share. ',
                  children: [
                    TextSpan(
                      text: '\u270F',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.palette.brand,
                      ),
                    ),
                  ],
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ),
            const SizedBox(height: PostgramSpacing.medium),
          ],
        ),
      ),
    );
  }

  Widget _buildUrlInput(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? context.palette.card : Colors.grey[100],
        borderRadius: BorderRadius.circular(PostgramSpacing.medium),
        border: Border.all(
          color: _urlFocusNode.hasFocus
              ? context.palette.brand
              : Colors.transparent,
        ),
      ),
      child: Row(
        children: [
          // Link icon
          Padding(
            padding: const EdgeInsets.only(left: PostgramSpacing.medium),
            child: Icon(
              Icons.link_rounded,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              size: 20,
            ),
          ),
          const SizedBox(width: PostgramSpacing.small),

          // Text field
          Expanded(
            child: TextField(
              controller: _urlController,
              focusNode: _urlFocusNode,
              decoration: InputDecoration(
                hintText: 'https://example.com',
                hintStyle: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  vertical: PostgramSpacing.medium,
                ),
              ),
              style: theme.textTheme.bodyMedium,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
            ),
          ),

          // Clear button
          if (_urlController.text.isNotEmpty)
            IconButton(
              icon: Icon(
                Icons.close_rounded,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                size: 20,
              ),
              onPressed: () {
                _urlController.clear();
                setState(() => _previewData = null);
              },
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),

          const SizedBox(width: PostgramSpacing.small),
        ],
      ),
    );
  }

  Widget _buildPreviewCard(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? context.palette.card : Colors.grey[100],
        borderRadius: BorderRadius.circular(PostgramSpacing.medium),
        border: Border.all(
          color: theme.dividerColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Preview image
          if (_previewData!.imageUrl != null)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(PostgramSpacing.medium),
              ),
              child: Image.network(
                _previewData!.imageUrl!,
                width: double.infinity,
                height: 150,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    height: 150,
                    color: context.palette.background,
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

          // Content
          Padding(
            padding: const EdgeInsets.all(PostgramSpacing.medium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with logo/title
                Row(
                  children: [
                    // Logo placeholder
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: context.palette.brand,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(
                        Icons.language_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                     SizedBox(width: PostgramSpacing.small),

                    // Site name and verified badge
                    Expanded(
                      child: Row(
                        children: [
                          Text(
                            _previewData!.siteName,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          if (_previewData!.isVerified)
                            Icon(
                              Icons.verified_rounded,
                              color: context.palette.brand,
                              size: 16,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: PostgramSpacing.small),

                // Title
                if (_previewData!.title.isNotEmpty)
                  Text(
                    _previewData!.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                const SizedBox(height: PostgramSpacing.small),

                // Description
                if (_previewData!.description.isNotEmpty)
                  Text(
                    _previewData!.description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
                      height: 1.4,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                const SizedBox(height: PostgramSpacing.small),

                // URL
                Text(
                  _previewData!.url,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: context.palette.brand,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// ============================================================================
/// LINK PREVIEW DATA
/// ============================================================================
///
/// Data class for link preview information.
///
/// ============================================================================

class LinkPreviewData {
  final String url;
  final String title;
  final String description;
  final String? imageUrl;
  final String siteName;
  final bool isVerified;

  LinkPreviewData({
    required this.url,
    required this.title,
    required this.description,
    this.imageUrl,
    required this.siteName,
    this.isVerified = false,
  });
}
