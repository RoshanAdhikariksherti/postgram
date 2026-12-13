import 'package:flutter/material.dart';

class PostgramLoadingWidget extends StatelessWidget {
  final double size;
  final double strokeWidth;
  final String? message;

  const PostgramLoadingWidget({
    super.key,
    this.size = 32,
    this.strokeWidth = 3,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(strokeWidth: strokeWidth),
          ),
          if (message != null) ...[
            const SizedBox(height: 12),
            Text(message!, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ],
      ),
    );
  }
}
