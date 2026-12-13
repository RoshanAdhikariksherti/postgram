import 'package:flutter/material.dart';
import 'package:postgram/features/profile/screens/add_link_screen.dart'
    as profile_link;

/// Compatibility wrapper for the old `features/links` import. The former
/// implementation rendered a hard-coded preview and did not persist links.
/// All entry points now share the authenticated profile website flow.
class AddLinkScreen extends StatelessWidget {
  const AddLinkScreen({
    super.key,
    this.initialUrl,
    this.initialTitle,
    this.initialDescription,
    this.initialImageUrl,
  });

  final String? initialUrl;

  @Deprecated('The preview is fetched from the entered URL.')
  final String? initialTitle;
  @Deprecated('The preview is fetched from the entered URL.')
  final String? initialDescription;
  @Deprecated('The preview is fetched from the entered URL.')
  final String? initialImageUrl;

  @override
  Widget build(BuildContext context) =>
      profile_link.AddLinkScreen(initialUrl: initialUrl);
}

/// Legacy export retained for older route builders.
abstract final class AddLinkExports {
  static Widget screen({String? initialUrl}) =>
      AddLinkScreen(initialUrl: initialUrl);
}
