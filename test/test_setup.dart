import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';

/// Initializes a Firebase app for widget tests.
///
/// The app never talks to a real project. In the plugin-less `flutter test` VM
/// `Firebase.initializeApp` normally throws `MissingPluginException`, which
/// leaves `Firebase.apps` empty and makes every screen that reads
/// `FirebaseAuth.instance` during build fail with `[core/no-app]`. We install
/// firebase_core's own test mock (which satisfies the Pigeon host API) so the
/// default app actually registers; backend calls then fail locally and the
/// screens fall back to their empty or error states, which is what the layout
/// tests need.
Future<void> initializeTestFirebase() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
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
