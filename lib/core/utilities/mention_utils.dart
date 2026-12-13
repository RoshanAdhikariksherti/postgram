import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Utility class for extracting and managing hashtags and mentions
class MentionUtils {
  /// Extract all hashtags from text
  static List<String> extractHashtags(String text) {
    final hashtagRegex = RegExp(r'#(\w+)');
    final matches = hashtagRegex.allMatches(text);
    return matches
        .map((match) => match.group(1)!)
        .where((tag) => tag.isNotEmpty)
        .toList();
  }

  /// Extract all mentions from text
  static List<String> extractMentions(String text) {
    final mentionRegex = RegExp(r'@(\w+)');
    final matches = mentionRegex.allMatches(text);
    return matches
        .map((match) => match.group(1)!)
        .where((mention) => mention.isNotEmpty)
        .toList();
  }

  /// Extract both hashtags and mentions
  static Map<String, List<String>> extractHashtagsAndMentions(String text) {
    return {
      'hashtags': extractHashtags(text),
      'mentions': extractMentions(text),
    };
  }

  /// Check if text contains any hashtags
  static bool hasHashtags(String text) {
    return extractHashtags(text).isNotEmpty;
  }

  /// Check if text contains any mentions
  static bool hasMentions(String text) {
    return extractMentions(text).isNotEmpty;
  }

  /// Replace hashtags in text with styled spans
  static List<InlineSpan> buildHashtagSpans(
    String text,
    TextStyle baseStyle, {
    TextStyle? hashtagStyle,
    VoidCallback? onHashtagTap,
  }) {
    final hashtagRegex = RegExp(r'(#\w+)');
    final List<InlineSpan> spans = [];
    int currentIndex = 0;

    for (final Match match in hashtagRegex.allMatches(text)) {
      if (match.start > currentIndex) {
        spans.add(
          TextSpan(
            text: text.substring(currentIndex, match.start),
            style: baseStyle,
          ),
        );
      }

      final hashtag = match.group(0)!;
      spans.add(
        TextSpan(
          text: hashtag,
          style: hashtagStyle ??
              baseStyle.copyWith(
                color: Colors.blue,
                fontWeight: FontWeight.bold,
              ),
          recognizer: TapGestureRecognizer()
            ..onTap = onHashtagTap != null ? () => onHashtagTap() : null,
        ),
      );

      currentIndex = match.end;
    }

    if (currentIndex < text.length) {
      spans.add(
        TextSpan(
          text: text.substring(currentIndex),
          style: baseStyle,
        ),
      );
    }

    return spans;
  }

  /// Replace mentions in text with styled spans
  static List<InlineSpan> buildMentionSpans(
    String text,
    TextStyle baseStyle, {
    TextStyle? mentionStyle,
    VoidCallback? onMentionTap,
  }) {
    final mentionRegex = RegExp(r'( @\w+)');
    final List<InlineSpan> spans = [];
    int currentIndex = 0;

    for (final Match match in mentionRegex.allMatches(text)) {
      if (match.start > currentIndex) {
        spans.add(
          TextSpan(
            text: text.substring(currentIndex, match.start),
            style: baseStyle,
          ),
        );
      }

      final mention = match.group(0)!;
      spans.add(
        TextSpan(
          text: mention,
          style: mentionStyle ??
              baseStyle.copyWith(
                color: Colors.purple,
                fontWeight: FontWeight.bold,
              ),
          recognizer: TapGestureRecognizer()
            ..onTap = onMentionTap != null ? () => onMentionTap() : null,
        ),
      );

      currentIndex = match.end;
    }

    if (currentIndex < text.length) {
      spans.add(
        TextSpan(
          text: text.substring(currentIndex),
          style: baseStyle,
        ),
      );
    }

    return spans;
  }

  /// Build rich text with both hashtags and mentions styled
  static List<InlineSpan> buildRichTextSpans(
    String text,
    TextStyle baseStyle, {
    TextStyle? hashtagStyle,
    TextStyle? mentionStyle,
    Function(String)? onHashtagTap,
    Function(String)? onMentionTap,
  }) {
    // Build spans
    final List<InlineSpan> spans = [];
    int currentIndex = 0;

    // Regex to match both hashtags and mentions
    final combinedRegex = RegExp(r'(#\w+|@\w+)');

    for (final Match match in combinedRegex.allMatches(text)) {
      if (match.start > currentIndex) {
        spans.add(
          TextSpan(
            text: text.substring(currentIndex, match.start),
            style: baseStyle,
          ),
        );
      }

      final matchText = match.group(0)!;
      final isHashtag = matchText.startsWith('#');
      final value = matchText.substring(1); // Remove # or @

      spans.add(
        TextSpan(
          text: matchText,
          style: isHashtag
              ? (hashtagStyle ??
                  baseStyle.copyWith(
                    color: Colors.blue,
                    fontWeight: FontWeight.bold,
                  ))
              : (mentionStyle ??
                  baseStyle.copyWith(
                    color: Colors.purple,
                    fontWeight: FontWeight.bold,
                  )),
          recognizer: TapGestureRecognizer()
            ..onTap = () {
              if (isHashtag && onHashtagTap != null) {
                onHashtagTap(value);
              } else if (!isHashtag && onMentionTap != null) {
                onMentionTap(value);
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
          style: baseStyle,
        ),
      );
    }

    return spans;
  }

  /// Validate a hashtag
  static bool isValidHashtag(String hashtag) {
    final hashtagRegex = RegExp(r'^[a-zA-Z0-9_]+$');
    return hashtagRegex.hasMatch(hashtag) && hashtag.isNotEmpty;
  }

  /// Validate a mention (username)
  static bool isValidMention(String mention) {
    final mentionRegex = RegExp(r'^[a-zA-Z0-9_]+$');
    return mentionRegex.hasMatch(mention) && mention.isNotEmpty;
  }

  /// Sanitize hashtag text
  static String sanitizeHashtag(String hashtag) {
    return hashtag.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '').toLowerCase();
  }

  /// Get hashtag suggestions based on query
  static List<String> getHashtagSuggestions(
    String query,
    List<String> allHashtags,
  ) {
    if (query.isEmpty) return [];
    return allHashtags
        .where((tag) => tag.toLowerCase().contains(query.toLowerCase()))
        .take(5)
        .toList();
  }

  /// Get mention suggestions based on query
  static List<String> getMentionSuggestions(
    String query,
    List<String> allUsernames,
  ) {
    if (query.isEmpty) return [];
    return allUsernames
        .where(
            (username) => username.toLowerCase().contains(query.toLowerCase()))
        .take(5)
        .toList();
  }
}
