import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Rich text editor for post content with hashtag and mention support
class PostTextEditor extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String? hintText;
  final int? maxLines;
  final int? minLines;
  final ValueChanged<String>? onChanged;
  final List<String>? hashtags;
  final List<String>? mentions;

  const PostTextEditor({
    super.key,
    required this.controller,
    this.focusNode,
    this.hintText = "What's on your mind?",
    this.maxLines = 5,
    this.minLines = 1,
    this.onChanged,
    this.hashtags,
    this.mentions,
  });

  @override
  State<PostTextEditor> createState() => _PostTextEditorState();
}

class _PostTextEditorState extends State<PostTextEditor> {
  final _textFieldKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleTextChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleTextChanged);
    super.dispose();
  }

  void _handleTextChanged() {
    if (widget.onChanged != null) {
      widget.onChanged!(widget.controller.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return TextField(
      key: _textFieldKey,
      controller: widget.controller,
      focusNode: widget.focusNode,
      maxLines: widget.maxLines,
      minLines: widget.minLines,
      decoration: InputDecoration(
        hintText: widget.hintText,
        hintStyle: theme.textTheme.bodyMedium?.copyWith(
          color: cs.onSurfaceVariant,
        ),
        border: InputBorder.none,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.space2,
          vertical: DesignTokens.space3,
        ),
      ),
      style: theme.textTheme.bodyMedium?.copyWith(
        fontSize: DesignTokens.fontBody,
        height: 1.4,
      ),
      cursorColor: cs.primary,
      keyboardType: TextInputType.multiline,
      textCapitalization: TextCapitalization.sentences,
      inputFormatters: [
        LengthLimitingTextInputFormatter(280),
      ],
    );
  }
}

/// Media preview widget for post creation
class MediaPreviewGrid extends StatelessWidget {
  final List<String> imageUrls;
  final List<PlatformFile>? fileList;
  final Function(int) onRemove;

  const MediaPreviewGrid({
    super.key,
    required this.imageUrls,
    this.fileList,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final totalMedia = imageUrls.length + (fileList?.length ?? 0);

    if (totalMedia == 0) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: DesignTokens.space3),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: totalMedia > 1 ? 2 : 1,
          crossAxisSpacing: DesignTokens.space2,
          mainAxisSpacing: DesignTokens.space2,
          childAspectRatio: 1,
        ),
        itemCount: totalMedia,
        itemBuilder: (context, index) {
          final isNetwork = index < imageUrls.length;
          final url = isNetwork ? imageUrls[index] : null;
          final file = isNetwork ? null : fileList![index - imageUrls.length];

          return Stack(
            fit: StackFit.expand,
            children: [
              if (url != null)
                CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    color: cs.surfaceContainerHighest,
                    child: const Center(child: CircularProgressIndicator()),
                  ),
                  errorWidget: (context, url, error) => Container(
                    color: cs.surfaceContainerHighest,
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: cs.onSurfaceVariant,
                      size: 32,
                    ),
                  ),
                ),
              if (file != null)
                _PlatformFilePreview(
                  file: file,
                  backgroundColor: cs.surfaceContainerHighest,
                  iconColor: cs.onSurfaceVariant,
                ),
              Positioned(
                top: DesignTokens.space1,
                right: DesignTokens.space1,
                child: GestureDetector(
                  onTap: () => onRemove(index),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: context.palette.textSecondary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PlatformFilePreview extends StatefulWidget {
  final PlatformFile file;
  final Color backgroundColor;
  final Color iconColor;

  const _PlatformFilePreview({
    required this.file,
    required this.backgroundColor,
    required this.iconColor,
  });

  @override
  State<_PlatformFilePreview> createState() => _PlatformFilePreviewState();
}

class _PlatformFilePreviewState extends State<_PlatformFilePreview> {
  late Future<Uint8List> _bytesFuture;

  @override
  void initState() {
    super.initState();
    _bytesFuture = widget.file.readAsBytes();
  }

  @override
  void didUpdateWidget(covariant _PlatformFilePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.file, widget.file)) {
      _bytesFuture = widget.file.readAsBytes();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _bytesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Container(
            color: widget.backgroundColor,
            child: const Center(child: CircularProgressIndicator()),
          );
        }

        final bytes = snapshot.data;
        if (bytes == null) {
          return Container(
            color: widget.backgroundColor,
            child: Icon(
              Icons.broken_image_outlined,
              color: widget.iconColor,
              size: 32,
            ),
          );
        }

        return ClipRRect(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          child: Image.memory(
            bytes,
            fit: BoxFit.cover,
          ),
        );
      },
    );
  }
}

/// Poll creation widget
class PollCreationWidget extends StatefulWidget {
  final List<TextEditingController> optionControllers;
  final Function(int) onAddOption;
  final Function(int) onRemoveOption;
  final Function(String) onOptionChanged;

  const PollCreationWidget({
    super.key,
    required this.optionControllers,
    required this.onAddOption,
    required this.onRemoveOption,
    required this.onOptionChanged,
  });

  @override
  State<PollCreationWidget> createState() => _PollCreationWidgetState();
}

class _PollCreationWidgetState extends State<PollCreationWidget> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Poll Options',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: DesignTokens.space2),
        ...List.generate(
          widget.optionControllers.length,
          (index) => Padding(
            padding: const EdgeInsets.only(bottom: DesignTokens.space2),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: widget.optionControllers[index],
                    decoration: InputDecoration(
                      hintText: 'Option ${index + 1}',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          DesignTokens.radiusMd,
                        ),
                      ),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: DesignTokens.space3,
                        vertical: DesignTokens.space2,
                      ),
                    ),
                    style: theme.textTheme.bodyMedium,
                    maxLength: 50,
                    onChanged: (text) => widget.onOptionChanged(text),
                  ),
                ),
                if (widget.optionControllers.length > 2)
                  IconButton(
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: cs.error,
                      size: 20,
                    ),
                    onPressed: () => widget.onRemoveOption(index),
                  ),
              ],
            ),
          ),
        ),
        if (widget.optionControllers.length < 6)
          TextButton.icon(
            onPressed: () =>
                widget.onAddOption(widget.optionControllers.length),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add Option'),
            style: TextButton.styleFrom(
              foregroundColor: cs.primary,
            ),
          ),
        Text(
          '${widget.optionControllers.length}/6 options',
          style: theme.textTheme.bodySmall?.copyWith(
            color: cs.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Hashtag input chip widget
class HashtagChip extends StatelessWidget {
  final String hashtag;
  final VoidCallback onDeleted;

  const HashtagChip({
    super.key,
    required this.hashtag,
    required this.onDeleted,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Chip(
      label: Text(
        '#$hashtag',
        style: theme.textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: cs.primary,
        ),
      ),
      deleteIcon: Icon(
        Icons.close_rounded,
        size: 16,
        color: cs.primary,
      ),
      onDeleted: onDeleted,
      backgroundColor: cs.primary.withValues(alpha: 0.1),
      deleteIconColor: cs.primary,
      padding: const EdgeInsets.symmetric(
        horizontal: DesignTokens.space1,
        vertical: 2,
      ),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

/// Mention chip widget
class MentionChip extends StatelessWidget {
  final String mention;
  final VoidCallback onDeleted;

  const MentionChip({
    super.key,
    required this.mention,
    required this.onDeleted,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Chip(
      label: Text(
        '@$mention',
        style: theme.textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: cs.secondary,
        ),
      ),
      deleteIcon: Icon(
        Icons.close_rounded,
        size: 16,
        color: cs.secondary,
      ),
      onDeleted: onDeleted,
      backgroundColor: cs.secondary.withValues(alpha: 0.1),
      deleteIconColor: cs.secondary,
      padding: const EdgeInsets.symmetric(
        horizontal: DesignTokens.space1,
        vertical: 2,
      ),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

/// Character counter for post text
class CharacterCounter extends StatelessWidget {
  final int currentLength;
  final int maxLength;

  const CharacterCounter({
    super.key,
    required this.currentLength,
    required this.maxLength,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isOverLimit = currentLength > maxLength;

    return Text(
      '$currentLength/$maxLength',
      style: theme.textTheme.bodySmall?.copyWith(
        color: isOverLimit ? cs.error : cs.onSurfaceVariant,
      ),
    );
  }
}

/// Privacy/audience selector
class AudienceSelector extends StatelessWidget {
  final String selectedAudience;
  final Function(String) onChanged;

  const AudienceSelector({
    super.key,
    required this.selectedAudience,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    const audiences = [
      'Public',
      'Followers',
      'Friends',
      'Private',
    ];
    const icons = [
      Icons.public_rounded,
      Icons.group_rounded,
      Icons.people_alt_rounded,
      Icons.lock_rounded,
    ];

    return SegmentedButton<String>(
      segments: List.generate(
        audiences.length,
        (index) => ButtonSegment<String>(
          value: audiences[index],
          icon: Icon(icons[index], size: 18),
          label: Text(audiences[index]),
        ),
      ),
      selected: <String>{selectedAudience},
      onSelectionChanged: (Set<String> newSelection) {
        onChanged(newSelection.first);
      },
    );
  }
}

/// Location tag widget
class LocationTag extends StatelessWidget {
  final String location;
  final VoidCallback onRemove;

  const LocationTag({
    super.key,
    required this.location,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DesignTokens.space2,
        vertical: DesignTokens.space1,
      ),
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
        border: Border.all(color: cs.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.location_on_rounded,
            size: 14,
            color: cs.primary,
          ),
          const SizedBox(width: 4),
          Text(
            location,
            style: theme.textTheme.bodySmall?.copyWith(
              color: cs.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.close_rounded,
              size: 14,
              color: cs.primary,
            ),
            onPressed: onRemove,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }
}
