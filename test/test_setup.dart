import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// Initializes a Firebase app for widget tests.
///
/// The app never talks to a real project: the plugins are unavailable in the
/// test environment, so any backend call fails locally and the screens fall
/// back to their empty or error state. Initializing the app is still needed
/// because the screens read `FirebaseAuth.instance` while they build.
Future<void> initializeTestFirebase() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: 'test-api-key',
          appId: '1:1234567890:web:0123456789abcdef',
          messagingSenderId: '1234567890',
          projectId: 'postgram-test',
        ),
      );
    }
  } catch (_) {
    // The tests only need the app to exist.
  }
}
