import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/app_theme.dart';

class TextParser {
  static Widget parseRichText(
    BuildContext context,
    String text, {
    TextStyle? baseStyle,
  }) {
    final List<InlineSpan> spans = [];
    final RegExp regExp = RegExp(r'(#\w+|@\w+)');

    int currentIndex = 0;

    for (final Match match in regExp.allMatches(text)) {
      if (match.start > currentIndex) {
        spans.add(
          TextSpan(
            text: text.substring(currentIndex, match.start),
            style:
                baseStyle ?? const TextStyle(color: Colors.white, fontSize: 15),
          ),
        );
      }

      final String matchText = match.group(0)!;
      final bool isHashtag = matchText.startsWith('#');

      spans.add(
        TextSpan(
          text: matchText,
          style: (baseStyle ?? const TextStyle(fontSize: 15)).copyWith(
            color: AppTheme.primaryBlue,
            fontWeight: FontWeight.bold,
          ),
          recognizer: TapGestureRecognizer()
            ..onTap = () {
              if (isHashtag) {
                context.go('/hashtag/${matchText.substring(1)}');
              } else {
                context.go('/profile/${matchText.substring(1)}');
              }
            },
        ),
      );

      currentIndex = match.end;
    }

    if (currentIndex < text.length) {
      spans.add(
        TextSpan(
          text: text.substring(currentIndex),
          style:
              baseStyle ?? const TextStyle(color: Colors.white, fontSize: 15),
        ),
      );
    }

    return RichText(text: TextSpan(children: spans));
  }
}
