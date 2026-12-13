import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Renders post text with tappable hashtags and mentions.
///
/// Hashtags open the hashtag detail screen, mentions open the profile of the
/// mentioned account.
class PostText extends StatelessWidget {
  const PostText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow = TextOverflow.ellipsis,
  });

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow overflow;

  static final RegExp _tokenPattern =
      RegExp(r'(#[\p{L}\p{M}\p{N}_]+|@[\p{L}\p{M}\p{N}_.]+)', unicode: true);

  @override
  Widget build(BuildContext context) {
    final baseStyle = style ?? DefaultTextStyle.of(context).style;
    final spans = <TextSpan>[];

    var index = 0;
    for (final match in _tokenPattern.allMatches(text)) {
      if (match.start > index) {
        spans.add(
          TextSpan(text: text.substring(index, match.start), style: baseStyle),
        );
      }
      final token = match.group(0)!;
      final isHashtag = token.startsWith('#');
      final value = token.substring(1);

      spans.add(
        TextSpan(
          text: token,
          style: baseStyle.copyWith(
            color: isHashtag ? const Color(0xFF3B82F6) : const Color(0xFF7C3AED),
            fontWeight: FontWeight.w600,
          ),
          recognizer: TapGestureRecognizer()
            ..onTap = () {
              if (isHashtag) {
                context.push('/hashtag/${value.toLowerCase()}');
              } else {
                context.push('/u/${value.toLowerCase()}');
              }
            },
        ),
      );
      index = match.end;
    }
    if (index < text.length) {
      spans.add(TextSpan(text: text.substring(index), style: baseStyle));
    }

    return Text.rich(
      TextSpan(children: spans),
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}
