import 'package:flutter/material.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/features/sessions_management/models/session_model.dart';

/// Filter chips for sessions list
class SessionsFilterChips extends StatefulWidget {
  final SessionFilter selectedFilter;
  final SessionSortBy selectedSort;
  final bool sortDescending;
  final ValueChanged<SessionFilter> onFilterChanged;
  final Function(SessionSortBy, bool) onSortChanged;

  const SessionsFilterChips({
    super.key,
    required this.selectedFilter,
    required this.selectedSort,
    required this.sortDescending,
    required this.onFilterChanged,
    required this.onSortChanged,
  });

  @override
  State<SessionsFilterChips> createState() => _SessionsFilterChipsState();
}

class _SessionsFilterChipsState extends State<SessionsFilterChips> {
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Row(
        children: [
          // Filter chips
          _buildFilterChip(
            label: 'All',
            isSelected: !widget.selectedFilter.showActiveOnly &&
                !widget.selectedFilter.showTrustedOnly &&
                !widget.selectedFilter.showCurrentOnly &&
                !widget.selectedFilter.showExpired,
            onSelected: (selected) {
              if (selected) {
                widget.onFilterChanged(const SessionFilter());
              }
            },
          ),
          const SizedBox(width: AppSpacing.xs),

          _buildFilterChip(
            label: 'Active',
            isSelected: widget.selectedFilter.showActiveOnly &&
                !widget.selectedFilter.showExpired,
            onSelected: (selected) {
              widget.onFilterChanged(
                widget.selectedFilter.copyWith(
                  showActiveOnly: selected,
                  showExpired: !selected,
                ),
              );
            },
          ),
          const SizedBox(width: AppSpacing.xs),

          _buildFilterChip(
            label: 'Trusted',
            isSelected: widget.selectedFilter.showTrustedOnly,
            onSelected: (selected) {
              widget.onFilterChanged(
                widget.selectedFilter.copyWith(
                  showTrustedOnly: selected,
                  showActiveOnly: !selected,
                ),
              );
            },
          ),
          const SizedBox(width: AppSpacing.xs),

          _buildFilterChip(
            label: 'Current',
            isSelected: widget.selectedFilter.showCurrentOnly,
            onSelected: (selected) {
              widget.onFilterChanged(
                widget.selectedFilter.copyWith(
                  showCurrentOnly: selected,
                  showActiveOnly: !selected,
                ),
              );
            },
          ),
          const SizedBox(width: AppSpacing.xs),

          _buildFilterChip(
            label: 'Expired',
            isSelected: widget.selectedFilter.showExpired,
            onSelected: (selected) {
              widget.onFilterChanged(
                widget.selectedFilter.copyWith(
                  showExpired: selected,
                  showActiveOnly: !selected,
                ),
              );
            },
          ),
          const SizedBox(width: AppSpacing.md),

          // Sort chips
          _buildSortChip(
            label: 'Last Active',
            isSelected: widget.selectedSort == SessionSortBy.lastActiveAt,
            onSelected: () {
              widget.onSortChanged(
                SessionSortBy.lastActiveAt,
                widget.sortDescending,
              );
            },
          ),
          const SizedBox(width: AppSpacing.xs),

          _buildSortChip(
            label: 'Created',
            isSelected: widget.selectedSort == SessionSortBy.createdAt,
            onSelected: () {
              widget.onSortChanged(
                SessionSortBy.createdAt,
                widget.sortDescending,
              );
            },
          ),
          const SizedBox(width: AppSpacing.xs),

          _buildSortChip(
            label: 'Device',
            isSelected: widget.selectedSort == SessionSortBy.deviceName,
            onSelected: () {
              widget.onSortChanged(
                SessionSortBy.deviceName,
                widget.sortDescending,
              );
            },
          ),
          const SizedBox(width: AppSpacing.xs),

          _buildSortChip(
            label: 'Platform',
            isSelected: widget.selectedSort == SessionSortBy.platform,
            onSelected: () {
              widget.onSortChanged(
                SessionSortBy.platform,
                widget.sortDescending,
              );
            },
          ),
          const SizedBox(width: AppSpacing.md),

          // Sort direction toggle
          IconButton(
            icon: Icon(
              widget.sortDescending ? Icons.arrow_downward : Icons.arrow_upward,
            ),
            onPressed: () {
              widget.onSortChanged(
                widget.selectedSort,
                !widget.sortDescending,
              );
            },
            tooltip: 'Toggle sort direction',
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool isSelected,
    required ValueChanged<bool> onSelected,
  }) {
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: onSelected,
      checkmarkColor: Theme.of(context).colorScheme.onPrimary,
      backgroundColor: Theme.of(context).colorScheme.surface,
      selectedColor: Theme.of(context).colorScheme.primary,
      labelStyle: TextStyle(
        color: isSelected
            ? Theme.of(context).colorScheme.onPrimary
            : Theme.of(context).colorScheme.onSurface,
      ),
    );
  }

  Widget _buildSortChip({
    required String label,
    required bool isSelected,
    required VoidCallback onSelected,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) => onSelected(),
      checkmarkColor: Theme.of(context).colorScheme.onPrimary,
      backgroundColor: Theme.of(context).colorScheme.surface,
      selectedColor: Theme.of(context).colorScheme.primary,
      labelStyle: TextStyle(
        color: isSelected
            ? Theme.of(context).colorScheme.onPrimary
            : Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}

/// Session filter bar with search
class SessionsFilterBar extends StatelessWidget {
  final SessionFilter filter;
  final ValueChanged<SessionFilter> onFilterChanged;
  final ValueChanged<String> onSearchChanged;
  final TextEditingController? searchController;

  const SessionsFilterBar({
    super.key,
    required this.filter,
    required this.onFilterChanged,
    required this.onSearchChanged,
    this.searchController,
  });

  @override
  Widget build(BuildContext context) {
    final controller = searchController ?? TextEditingController();

    return Column(
      children: [
        // Search field
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: TextField(
            controller: controller,
            decoration: InputDecoration(
              hintText: 'Search sessions...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: controller.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        controller.clear();
                        onSearchChanged('');
                      },
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onChanged: onSearchChanged,
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Filter chips
        SessionsFilterChips(
          selectedFilter: filter,
          selectedSort: SessionSortBy.lastActiveAt,
          sortDescending: true,
          onFilterChanged: onFilterChanged,
          onSortChanged: (sort, descending) {},
        ),
      ],
    );
  }
}
