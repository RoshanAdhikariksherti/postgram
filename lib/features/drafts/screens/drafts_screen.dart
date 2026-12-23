import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/design_system/borders.dart';
import 'package:postgram/core/design_system/icons.dart';
import 'package:postgram/core/design_system/spacing.dart';

import 'package:postgram/core/design_system/typography.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/drafts/models/draft_model.dart';
import 'package:postgram/features/drafts/repositories/draft_repository.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// DRAFTS SCREEN
/// ============================================================================
///
/// Screen for viewing, managing, and organizing saved post drafts.
///
/// Features:
/// - App bar with back button, title, and action buttons (Sort, Select)
/// - Search bar for finding drafts
/// - List of draft cards with user info, content, media, status
/// - Empty state with illustration and call-to-action
/// - Draft actions: Edit, Delete
/// - Bottom navigation bar
///
/// ============================================================================

/// State for drafts screen
class DraftsState {
  final List<DraftModel> drafts;
  final bool isLoading;
  final bool isSelecting;
  final List<String> selectedDraftIds;
  final DraftSortOption sortOption;
  final String searchQuery;
  final String? error;

  const DraftsState({
    this.error,
    this.drafts = const [],
    this.isLoading = false,
    this.isSelecting = false,
    this.selectedDraftIds = const [],
    this.sortOption = DraftSortOption.recent,
    this.searchQuery = '',
  });

  /// Has drafts
  bool get hasDrafts => drafts.isNotEmpty;

  /// Selected count
  int get selectedCount => selectedDraftIds.length;

  /// All selected
  bool get allSelected => selectedDraftIds.length == drafts.length;

  /// Filtered drafts
  List<DraftModel> get filteredDrafts {
    if (searchQuery.isEmpty) return drafts;
    return drafts
        .where(
          (draft) =>
              draft.content.toLowerCase().contains(searchQuery.toLowerCase()) ||
              draft.displayName.toLowerCase().contains(
                searchQuery.toLowerCase(),
              ) ||
              (draft.location?.toLowerCase().contains(
                    searchQuery.toLowerCase(),
                  ) ??
                  false),
        )
        .toList();
  }

  /// Copy with new values
  DraftsState copyWith({
    List<DraftModel>? drafts,
    bool? isLoading,
    bool? isSelecting,
    List<String>? selectedDraftIds,
    DraftSortOption? sortOption,
    String? searchQuery,
    String? error,
  }) {
    return DraftsState(
      drafts: drafts ?? this.drafts,
      isLoading: isLoading ?? this.isLoading,
      isSelecting: isSelecting ?? this.isSelecting,
      selectedDraftIds: selectedDraftIds ?? this.selectedDraftIds,
      sortOption: sortOption ?? this.sortOption,
      searchQuery: searchQuery ?? this.searchQuery,
      error: error,
    );
  }
}

/// Notifier for drafts state
class DraftsNotifier extends StateNotifier<DraftsState> {
  final Ref ref;

  DraftsNotifier(this.ref) : super(const DraftsState());

  /// Load drafts for current user
  Future<void> loadDrafts() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final currentUser = ref.read(authRepositoryProvider).currentUser;
      if (currentUser == null) {
        state = state.copyWith(drafts: [], isLoading: false);
        return;
      }
      final drafts = await ref
          .read(draftRepositoryProvider)
          .getUserDrafts(currentUser.uid);
      state = state.copyWith(
        drafts: ref
            .read(draftRepositoryProvider)
            .sortDrafts(drafts, state.sortOption),
        isLoading: false,
      );
    } catch (error) {
      state = state.copyWith(drafts: [], isLoading: false, error: '$error');
    }
  }

  /// Toggle select mode
  void toggleSelectMode() {
    state = state.copyWith(
      isSelecting: !state.isSelecting,
      selectedDraftIds: [],
    );
  }

  /// Toggle draft selection
  void toggleDraftSelection(String draftId) {
    final selected = state.selectedDraftIds.contains(draftId)
        ? state.selectedDraftIds.where((id) => id != draftId).toList()
        : [...state.selectedDraftIds, draftId];
    state = state.copyWith(selectedDraftIds: selected);
  }

  /// Select all drafts
  void selectAllDrafts() {
    if (state.allSelected) {
      state = state.copyWith(selectedDraftIds: []);
    } else {
      state = state.copyWith(
        selectedDraftIds: state.filteredDrafts.map((d) => d.id).toList(),
      );
    }
  }

  /// Set sort option
  void setSortOption(DraftSortOption option) {
    final sorted = ref
        .read(draftRepositoryProvider)
        .sortDrafts([...state.drafts], option);
    state = state.copyWith(sortOption: option, drafts: sorted);
  }

  /// Set search query
  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  /// Delete selected drafts
  Future<void> deleteSelectedDrafts() async {
    try {
      final currentUser = ref.read(authRepositoryProvider).currentUser;
      if (currentUser != null) {
        await ref
            .read(draftRepositoryProvider)
            .deleteMultipleDrafts(currentUser.uid, state.selectedDraftIds);
        // Reload drafts
        await loadDrafts();
        // Exit select mode
        state = state.copyWith(isSelecting: false, selectedDraftIds: []);
      }
    } catch (e) {
      rethrow;
    }
  }

  /// Delete a single draft
  Future<void> deleteDraft(String draftId) async {
    try {
      final currentUser = ref.read(authRepositoryProvider).currentUser;
      if (currentUser != null) {
        await ref
            .read(draftRepositoryProvider)
            .deleteDraft(currentUser.uid, draftId);
        await loadDrafts();
      }
    } catch (e) {
      rethrow;
    }
  }
}

/// Provider for drafts state
final draftsProvider = StateNotifierProvider<DraftsNotifier, DraftsState>(
  (ref) => DraftsNotifier(ref),
);

/// Main drafts screen
class DraftsScreen extends ConsumerStatefulWidget {
  const DraftsScreen({super.key});

  @override
  ConsumerState<DraftsScreen> createState() => _DraftsScreenState();
}

class _DraftsScreenState extends ConsumerState<DraftsScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) ref.read(draftsProvider.notifier).loadDrafts();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(draftsProvider);

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: _buildAppBar(context, state, ref),
      body: SafeArea(
        child: state.isLoading
            ? _buildLoadingState(context)
            : state.error != null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Could not load drafts: ${state.error}'),
                    TextButton(
                      onPressed: () =>
                          ref.read(draftsProvider.notifier).loadDrafts(),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              )
            : state.hasDrafts
            ? _buildDraftsList(context, state, ref)
            : _buildEmptyState(context),
      ),
    );
  }

  /// Build the app bar
  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    DraftsState state,
    WidgetRef ref,
  ) {
    return AppBar(
      toolbarHeight: PostgramSpacing.appBarHeight,
      backgroundColor: context.palette.surface,
      elevation: 0,
      leading: IconButton(
        icon: Icon(
          Icons.arrow_back_rounded,
          color: context.palette.brand,
          size: PostgramIcons.md,
        ),
        onPressed: () => context.pop(),
      ),
      title: AppBarTitleWithLogo(
        child: Text(
          'Drafts',
          style: PostgramTypography.heading2Style(
            context,
            color: context.palette.textPrimary,
          ).copyWith(fontWeight: PostgramTypography.weightBold),
        ),
      ),
      actions: [
        // Sort button
        IconButton(
          icon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.sort_rounded,
                color: context.palette.brand,
                size: PostgramIcons.md,
              ),
              const SizedBox(width: PostgramSpacing.space1),
              Text(
                'Sort',
                style: PostgramTypography.labelSmallStyle(
                  context,
                  color: context.palette.brand,
                ),
              ),
            ],
          ),
          onPressed: () => _showSortMenu(context, ref),
        ),
        // Select button
        IconButton(
          icon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                state.isSelecting ? Icons.close_rounded : Icons.check_rounded,
                color: context.palette.brand,
                size: PostgramIcons.md,
              ),
              const SizedBox(width: PostgramSpacing.space1),
              Text(
                state.isSelecting ? 'Cancel' : 'Select',
                style: PostgramTypography.labelSmallStyle(
                  context,
                  color: context.palette.brand,
                ),
              ),
            ],
          ),
          onPressed: () => ref.read(draftsProvider.notifier).toggleSelectMode(),
        ),
      ],
    );
  }

  /// Show sort menu
  void _showSortMenu(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PostgramBorders.largeRadius.topLeft.x),
        ),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(PostgramSpacing.space4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sort by',
                style: PostgramTypography.heading3Style(
                  context,
                  color: context.palette.textPrimary,
                ).copyWith(fontWeight: PostgramTypography.weightSemiBold),
              ),
              const SizedBox(height: PostgramSpacing.space3),
              ...DraftSortOption.values.map((option) {
                final currentSort = ref.watch(draftsProvider).sortOption;
                final isSelected = currentSort == option;
                return ListTile(
                  leading: Icon(
                    option.icon,
                    color: context.palette.textSecondary,
                    size: PostgramIcons.md,
                  ),
                  title: Text(
                    option.displayName,
                    style: PostgramTypography.bodyStyle(
                      context,
                      color: context.palette.textPrimary,
                    ),
                  ),
                  trailing: isSelected
                      ? Icon(
                          Icons.check_circle_rounded,
                          color: context.palette.brand,
                          size: PostgramIcons.md,
                        )
                      : null,
                  onTap: () {
                    ref.read(draftsProvider.notifier).setSortOption(option);
                    Navigator.of(context).pop();
                  },
                );
              }).toList(),
            ],
          ),
        );
      },
    );
  }

  /// Build loading state
  Widget _buildLoadingState(BuildContext context) {
    return Center(
      child: CircularProgressIndicator(
        valueColor: AlwaysStoppedAnimation<Color>(context.palette.brand),
      ),
    );
  }

  /// Build drafts list
  Widget _buildDraftsList(
    BuildContext context,
    DraftsState state,
    WidgetRef ref,
  ) {
    return Column(
      children: [
        // Search bar
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: PostgramSpacing.screenPaddingHorizontal,
            vertical: PostgramSpacing.space3,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: context.palette.brandSoft,
              borderRadius: PostgramBorders.pillRadius,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: PostgramSpacing.space4,
            ),
            child: TextField(
              decoration: InputDecoration(
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: context.palette.brand,
                  size: PostgramIcons.md,
                ),
                hintText: 'Search drafts...',
                hintStyle: PostgramTypography.bodyStyle(
                  context,
                  color: context.palette.brand.withValues(alpha: 0.5),
                ),
                border: InputBorder.none,
              ),
              style: PostgramTypography.bodyStyle(context),
              onChanged: (query) =>
                  ref.read(draftsProvider.notifier).setSearchQuery(query),
            ),
          ),
        ),

        // Select mode header
        if (state.isSelecting && state.selectedCount > 0) ...[
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PostgramSpacing.screenPaddingHorizontal,
              vertical: PostgramSpacing.space2,
            ),
            child: Row(
              children: [
                Text(
                  '${state.selectedCount} selected',
                  style: PostgramTypography.bodyStyle(
                    context,
                    color: context.palette.textPrimary,
                  ),
                ),
                const Spacer(),
                // Delete selected
                TextButton.icon(
                  onPressed: () => _showDeleteConfirmation(
                    context,
                    ref,
                    state.selectedCount,
                  ),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: context.palette.negative,
                    size: PostgramIcons.md,
                  ),
                  label: Text(
                    'Delete',
                    style: PostgramTypography.bodyStyle(
                      context,
                      color: context.palette.negative,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        // Drafts list
        Expanded(
          child: RefreshIndicator(
            color: context.palette.brand,
            onRefresh: () => ref.read(draftsProvider.notifier).loadDrafts(),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
            padding: const EdgeInsets.symmetric(
              horizontal: PostgramSpacing.screenPaddingHorizontal,
              vertical: PostgramSpacing.space2,
            ),
            itemCount: state.filteredDrafts.length,
            separatorBuilder: (context, index) =>
                const SizedBox(height: PostgramSpacing.space3),
            itemBuilder: (context, index) {
              final draft = state.filteredDrafts[index];
              return _buildDraftCard(context, draft, state, ref);
            },
            ),
          ),
        ),
      ],
    );
  }

  void _showSingleDeleteConfirmation(
    BuildContext context,
    WidgetRef ref,
    String draftId,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          'Delete draft?',
          style: PostgramTypography.heading3Style(context),
        ),
        content: Text(
          'This action cannot be undone.',
          style: PostgramTypography.bodyStyle(context),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(
              'Cancel',
              style: PostgramTypography.bodyStyle(
                context,
                color: context.palette.textPrimary,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              ref.read(draftsProvider.notifier).deleteDraft(draftId);
              Navigator.of(dialogContext).pop();
            },
            child: Text(
              'Delete',
              style: PostgramTypography.bodyStyle(
                context,
                color: context.palette.negative,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Show delete confirmation dialog
  void _showDeleteConfirmation(BuildContext context, WidgetRef ref, int count) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Delete $count draft${count > 1 ? 's' : ''}?',
          style: PostgramTypography.heading3Style(context),
        ),
        content: Text(
          'This action cannot be undone.',
          style: PostgramTypography.bodyStyle(context),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Cancel',
              style: PostgramTypography.bodyStyle(
                context,
                color: context.palette.textPrimary,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              ref.read(draftsProvider.notifier).deleteSelectedDrafts();
              Navigator.of(context).pop();
            },
            child: Text(
              'Delete',
              style: PostgramTypography.bodyStyle(
                context,
                color: context.palette.negative,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Build a draft card
  Widget _buildDraftCard(
    BuildContext context,
    DraftModel draft,
    DraftsState state,
    WidgetRef ref,
  ) {
    final isSelected = state.selectedDraftIds.contains(draft.id);

    return Container(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: PostgramBorders.standardRadius,
        border: Border.all(
          color: isSelected ? context.palette.brand : context.palette.border,
          width: isSelected
              ? PostgramBorders.standard
              : PostgramBorders.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Draft header with user info
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PostgramSpacing.space3,
              vertical: PostgramSpacing.space3,
            ),
            child: Row(
              children: [
                // User avatar
                AvatarWidget(
                  photoUrl: draft.photoUrl,
                  name: draft.displayName,
                  radius: 20,
                ),
                const SizedBox(width: PostgramSpacing.space2),

                // User info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            draft.displayName,
                            style:
                                PostgramTypography.labelStyle(
                                  context,
                                  color: context.palette.textPrimary,
                                ).copyWith(
                                  fontWeight: PostgramTypography.weightSemiBold,
                                ),
                          ),
                          if (draft.isVerified) ...[
                            const SizedBox(width: PostgramSpacing.space1),
                            Icon(
                              Icons.verified_rounded,
                              color: context.palette.brand,
                              size: PostgramIcons.xs,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                // More options
                if (state.isSelecting) ...[
                  Checkbox(
                    value: isSelected,
                    onChanged: (value) => ref
                        .read(draftsProvider.notifier)
                        .toggleDraftSelection(draft.id),
                    activeColor: context.palette.brand,
                  ),
                ] else ...[
                  IconButton(
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: context.palette.textMuted,
                      size: PostgramIcons.md,
                    ),
                    onPressed: () => _showDraftMenu(context, draft, ref),
                  ),
                ],
              ],
            ),
          ),

          // Draft content
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PostgramSpacing.space3,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  draft.content,
                  style: PostgramTypography.bodyStyle(
                    context,
                    color: context.palette.textPrimary,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),

                // Location
                if (draft.hasLocation) ...[
                  const SizedBox(height: PostgramSpacing.space1),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        color: context.palette.textMuted,
                        size: PostgramIcons.xs,
                      ),
                      const SizedBox(width: PostgramSpacing.space1),
                      Text(
                        draft.location!,
                        style: PostgramTypography.captionStyle(
                          context,
                          color: context.palette.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: PostgramSpacing.space2),

                // Media preview
                if (draft.hasMedia) ...[
                  Container(
                    height: 120,
                    decoration: BoxDecoration(
                      borderRadius: PostgramBorders.standardRadius,
                      color: context.palette.border,
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Show first image
                        if (draft.mediaUrls.isNotEmpty) ...[
                          Image.network(
                            draft.mediaUrls.first,
                            width: double.infinity,
                            height: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                Container(color: context.palette.border),
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return Container(
                                color: context.palette.border,
                                child: Center(
                                  child: CircularProgressIndicator(
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      context.palette.brand,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],

                        // Media count badge
                        Positioned(
                          bottom: PostgramSpacing.space2,
                          left: PostgramSpacing.space2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: PostgramSpacing.space2,
                              vertical: PostgramSpacing.space1,
                            ),
                            decoration: BoxDecoration(
                              color: context.palette.brand,
                              borderRadius: PostgramBorders.standardRadius,
                            ),
                            child: Text(
                              '${draft.mediaCount} image${draft.mediaCount > 1 ? 's' : ''}',
                              style: PostgramTypography.captionSmallStyle(
                                context,
                                color: context.palette.onBrand,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: PostgramSpacing.space2),
                ],
              ],
            ),
          ),

          // Draft footer
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PostgramSpacing.space3,
              vertical: PostgramSpacing.space2,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Status
                Row(
                  children: [
                    Icon(
                      draft.status.icon,
                      color: draft.status.color,
                      size: PostgramIcons.xs,
                    ),
                    const SizedBox(width: PostgramSpacing.space1),
                    Text(
                      draft.status.displayName,
                      style: PostgramTypography.captionStyle(
                        context,
                        color: draft.status.color,
                      ),
                    ),
                  ],
                ),

                // Timestamp
                Text(
                  'Last edited ${draft.timeAgo}',
                  style: PostgramTypography.captionStyle(
                    context,
                    color: context.palette.textMuted,
                  ),
                ),
              ],
            ),
          ),

          // Actions
          if (!state.isSelecting) ...[
            Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: context.palette.border,
                    width: PostgramBorders.hairline,
                  ),
                ),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: PostgramSpacing.space3,
                vertical: PostgramSpacing.space2,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  // Edit Draft
                  TextButton.icon(
                    onPressed: () => _editDraft(context, draft),
                    icon: Icon(
                      Icons.edit_outlined,
                      color: context.palette.brand,
                      size: PostgramIcons.sm,
                    ),
                    label: Text(
                      'Edit Draft',
                      style: PostgramTypography.bodySmallStyle(
                        context,
                        color: context.palette.brand,
                      ),
                    ),
                  ),
                  const SizedBox(width: PostgramSpacing.space3),
                  // Delete Draft
                  TextButton.icon(
                    onPressed: () =>
                        _showSingleDeleteConfirmation(context, ref, draft.id),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: context.palette.negative,
                      size: PostgramIcons.sm,
                    ),
                    label: Text(
                      'Delete Draft',
                      style: PostgramTypography.bodySmallStyle(
                        context,
                        color: context.palette.negative,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Show draft menu
  void _showDraftMenu(BuildContext context, DraftModel draft, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PostgramBorders.largeRadius.topLeft.x),
        ),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(PostgramSpacing.space4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(
                  Icons.edit_outlined,
                  color: context.palette.textSecondary,
                  size: PostgramIcons.md,
                ),
                title: Text(
                  'Edit Draft',
                  style: PostgramTypography.bodyStyle(
                    context,
                    color: context.palette.textPrimary,
                  ),
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  _editDraft(context, draft);
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.copy_outlined,
                  color: context.palette.textSecondary,
                  size: PostgramIcons.md,
                ),
                title: Text(
                  'Duplicate',
                  style: PostgramTypography.bodyStyle(
                    context,
                    color: context.palette.textPrimary,
                  ),
                ),
                onTap: () async {
                  Navigator.of(context).pop();
                  final uid = ref.read(authRepositoryProvider).currentUser?.uid;
                  if (uid == null) return;
                  try {
                    final copy = draft.copyWith(id: '');
                    await ref.read(draftRepositoryProvider).saveDraft(copy);
                    await ref.read(draftsProvider.notifier).loadDrafts();
                  } catch (error) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Could not duplicate draft: $error'),
                        ),
                      );
                    }
                  }
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: context.palette.negative,
                  size: PostgramIcons.md,
                ),
                title: Text(
                  'Delete Draft',
                  style: PostgramTypography.bodyStyle(
                    context,
                    color: context.palette.negative,
                  ),
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  ref.read(draftsProvider.notifier).deleteDraft(draft.id);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  /// Edit draft
  void _editDraft(BuildContext context, DraftModel draft) {
    // Navigate to create post screen with draft data
    context.push('/create-post', extra: draft);
  }

  /// Build empty state
  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(PostgramSpacing.space8),
        child: SingleChildScrollView(
          child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Empty state illustration
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: context.palette.brandSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.shopping_bag_rounded,
                color: context.palette.brand,
                size: 60,
              ),
            ),
            const SizedBox(height: PostgramSpacing.space6),

            // Title
            Text(
              'No drafts yet',
              style: PostgramTypography.heading2Style(
                context,
                color: context.palette.textPrimary,
              ).copyWith(fontWeight: PostgramTypography.weightBold),
            ),
            const SizedBox(height: PostgramSpacing.space2),

            // Subtitle
            Text(
              'Start creating and save your drafts here.',
              style: PostgramTypography.bodyStyle(
                context,
                color: context.palette.textMuted,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: PostgramSpacing.space6),

            // Create Post button
            ElevatedButton.icon(
              onPressed: () => context.go('/create-post'),
              icon: Icon(
                Icons.add,
                color: context.palette.onBrand,
                size: PostgramIcons.md,
              ),
              label: Text(
                'Create Post',
                style: PostgramTypography.buttonStyle(
                  context,
                  color: context.palette.onBrand,
                ).copyWith(fontWeight: PostgramTypography.weightSemiBold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: context.palette.brand,
                foregroundColor: context.palette.onBrand,
                padding: const EdgeInsets.symmetric(
                  horizontal: PostgramSpacing.space6,
                  vertical: PostgramSpacing.space3,
                ),
                shape: const RoundedRectangleBorder(
                  borderRadius: PostgramBorders.pillRadius,
                ),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  /// Build bottom navigation bar

  /// Build a bottom navigation item
}
