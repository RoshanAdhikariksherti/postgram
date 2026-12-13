import 'package:flutter/widgets.dart';

/// Gives the active router first chance to handle system back, then consumes
/// the event so the operating system never closes the app from a single back.
class AppBackButtonDispatcher extends RootBackButtonDispatcher {
  @override
  Future<bool> didPopRoute() async {
    await super.didPopRoute();
    return true;
  }
}
