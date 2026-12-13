import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/authentication/screens/login_screen.dart';

void main() {
  group('Test account constants', () {
    test('test@postgram.com / 12345678 are configured', () {
      expect(AppConstants.testAccountEmail, 'test@postgram.com');
      expect(AppConstants.testAccountPassword, '12345678');
      expect(AppConstants.testAccountUsername, 'testgram');
      expect(AppConstants.testAccountPassword.length, greaterThanOrEqualTo(6));
    });

    test('emulator usage is opt-in via --dart-define', () {
      // Default (no dart-define) must be false so release/debug default
      // behaviour keeps talking to the live Firebase project.
      expect(AppConstants.useFirebaseEmulator, isFalse);
    });
  });

  group('Login screen', () {
    testWidgets('renders the email and password form', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1000, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: LoginScreen())),
      );
      // AuroraBackground loops ambiently, so pumpAndSettle would never settle.
      await tester.pump(const Duration(milliseconds: 800));

      expect(find.text('Email or username'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Sign in'), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(2));
    });
  });
}
