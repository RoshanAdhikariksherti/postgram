import 'package:flutter/material.dart';

class AppBarTitle extends StatelessWidget {
  final String title;
  final TextStyle? style;

  const AppBarTitle({super.key, required this.title, this.style});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      title,
      style: style ?? theme.textTheme.titleLarge,
    );
  }
}
