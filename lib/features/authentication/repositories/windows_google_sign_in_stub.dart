import 'package:postgram/features/authentication/repositories/google_auth_exception.dart';

Future<({String idToken, String? accessToken})?>
    signInWithGoogleOnWindows() async {
  throw const GoogleAuthException(
    'unsupported-platform',
    'Google sign-in is not supported on this platform.',
  );
}
