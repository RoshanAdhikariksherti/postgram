import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';

/// Custom App Bar for Sessions screens
class SessionsAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool showBackButton;
  final List<Widget>? actions;
  final Widget? leading;

  const SessionsAppBar({
    super.key,
    required this.title,
    this.showBackButton = true,
    this.actions,
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
      foregroundColor: Theme.of(context).appBarTheme.foregroundColor,
      elevation: 0,
      leading: leading ?? (showBackButton ? _buildBackButton(context) : null),
      title: AppBarTitleWithLogo(child: Text(
        title,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
      )),
      centerTitle: false,
      actions: actions,
    );
  }

  Widget _buildBackButton(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      tooltip: 'Back',
      onPressed: () => Navigator.of(context).pop(),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

/// App Bar with search for sessions list
class SessionsSearchAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  final String title;
  final bool showBackButton;
  final ValueChanged<String> onSearchChanged;
  final TextEditingController? searchController;
  final List<Widget>? actions;

  const SessionsSearchAppBar({
    super.key,
    required this.title,
    this.showBackButton = true,
    required this.onSearchChanged,
    this.searchController,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
      foregroundColor: Theme.of(context).appBarTheme.foregroundColor,
      elevation: 0,
      leading: showBackButton ? _buildBackButton(context) : null,
      title: _buildSearchField(context),
      actions: actions,
    );
  }

  Widget _buildBackButton(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      tooltip: 'Back',
      onPressed: () => Navigator.of(context).pop(),
    );
  }

  Widget _buildSearchField(BuildContext context) {
    final controller = searchController ?? TextEditingController();

    return TextField(
      controller: controller,
      decoration: InputDecoration(
        hintText: 'Search sessions...',
        hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).disabledColor,
            ),
        prefixIcon: const Icon(Icons.search),
        border: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
      ),
      style: Theme.of(context).textTheme.bodyMedium,
      onChanged: onSearchChanged,
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
