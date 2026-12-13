/// Pure text helpers shared by the post composer, the post repository and the
/// feed renderer.
///
/// The composer writes hashtags and mentions into Firestore, and the feed,
/// hashtag detail screen and search read them back. Keeping the parsing in a
/// single, dependency-free place guarantees that the value written by the
/// composer is exactly the value the readers look for.
library;

/// Canonical form of a hashtag inside a post document: lowercase, without the
/// leading `#`. Readers additionally match the `#tag` variant so documents
/// written by older builds keep working.
class ComposerParser {
  ComposerParser._();

  static final RegExp _hashtagPattern =
      RegExp(r'#([\p{L}\p{M}\p{N}_]+)', unicode: true);
  static final RegExp _mentionPattern =
      RegExp(r'@([\p{L}\p{M}\p{N}_.]+)', unicode: true);

  /// Extracts the raw hashtags of [text] (without the `#` marker).
  ///
  /// The result keeps the authoring order and contains no duplicates.
  static List<String> extractHashtags(String text) {
    return _unique(
      _hashtagPattern
          .allMatches(text)
          .map((match) => match.group(1) ?? '')
          .where((tag) => tag.isNotEmpty),
    );
  }

  /// Extracts the usernames mentioned in [text] (without the `@` marker).
  static List<String> extractMentions(String text) {
    return _unique(
      _mentionPattern
          .allMatches(text)
          .map((match) => match.group(1) ?? '')
          .where((mention) => mention.isNotEmpty),
    );
  }

  /// Normalizes hashtags for storage: lowercase, no `#`, no duplicates, no
  /// empty entries and a stable order.
  static List<String> normalizeHashtags(Iterable<String> hashtags) {
    return _unique(
      hashtags
          .map((tag) => tag.trim().replaceFirst(RegExp(r'^#+'), '').toLowerCase())
          .where((tag) => tag.isNotEmpty),
    );
  }

  /// Normalizes usernames for storage: no `@`, no duplicates, lowercase.
  static List<String> normalizeMentions(Iterable<String> mentions) {
    return _unique(
      mentions
          .map((mention) =>
              mention.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase())
          .where((mention) => mention.isNotEmpty),
    );
  }

  /// The hashtag variant stored on the post document.
  static String storageForm(String hashtag) =>
      hashtag.trim().replaceFirst(RegExp(r'^#+'), '').toLowerCase();

  /// All virtual variants a hashtag can be stored as. Readers query every
  /// variant so both `sunset` and `#sunset` documents are found.
  static List<String> queryVariants(String hashtag) {
    final normalized = storageForm(hashtag);
    if (normalized.isEmpty) return [];
    return <String>[normalized, '#$normalized'];
  }

  /// Whether [text] contains at least one hashtag.
  static bool containsHashtag(String text) => _hashtagPattern.hasMatch(text);

  /// Whether [text] contains at least one mention.
  static bool containsMention(String text) => _mentionPattern.hasMatch(text);

  static List<String> _unique(Iterable<String> values) {
    final seen = <String>{};
    final result = <String>[];
    for (final value in values) {
      if (seen.add(value)) result.add(value);
    }
    return result;
  }
}
