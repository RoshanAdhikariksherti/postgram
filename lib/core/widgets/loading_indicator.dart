import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Loading indicator using OFFICIAL brand colors.
///
/// Uses:
/// - Primary Violet: #6425ED for loading indicator
class PostgramLoadingIndicator extends StatelessWidget {
  final double size;
  final Color? color;
  final double strokeWidth;

  const PostgramLoadingIndicator({
    super.key,
    this.size = 24.0,
    this.color,
    this.strokeWidth = 2.0,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: size,
        height: size,
        child: CircularProgressIndicator(
          strokeWidth: strokeWidth,
          valueColor: AlwaysStoppedAnimation<Color>(
            color ?? context.palette.brand,
          ),
        ),
      ),
    );
  }
}

/// List Loading Indicator (for pagination)
class PostgramListLoadingIndicator extends StatelessWidget {
  const PostgramListLoadingIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(16),
      child: Center(child: PostgramLoadingIndicator()),
    );
  }
}
