import 'package:flutter/material.dart';

/// Postgram logo shown in top bars across Home, Reels, Live, Messages and Profile.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 30});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/app_icon.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    );
  }
}

/// Logo followed by the current screen's name, e.g. "[logo] Profile".
class AppLogoTitle extends StatelessWidget {
  const AppLogoTitle({super.key, required this.title, this.color});

  final String title;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppLogo(size: 28),
        const SizedBox(width: 10),
        Text(
          title,
          style: TextStyle(
            color: color ?? Theme.of(context).colorScheme.onSurface,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
      ],
    );
  }
}

/// AppBar title for sub-screens. The logo is shown only on the root tabs
/// (Home, Live, Messages, Profile); pushed screens get a back button instead.
class AppBarTitleWithLogo extends StatelessWidget {
  const AppBarTitleWithLogo({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
