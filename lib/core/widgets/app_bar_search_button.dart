import 'package:flutter/material.dart';

class AppBarSearchButton extends StatelessWidget {
  final VoidCallback onPressed;

  const AppBarSearchButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.search_rounded),
      onPressed: onPressed,
      tooltip: 'Search',
    );
  }
}
