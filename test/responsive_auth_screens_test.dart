import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/features/authentication/screens/account_setup_screen.dart';
import 'package:postgram/features/authentication/screens/forgot_password_screen.dart';
import 'package:postgram/features/authentication/screens/login_screen.dart';
import 'package:postgram/features/authentication/screens/phone_auth_screen.dart';
import 'package:postgram/features/authentication/screens/reset_password_screen.dart';
import 'package:postgram/features/authentication/screens/session_expired_screen.dart';
import 'package:postgram/features/authentication/screens/setup_complete_screen.dart';
import 'package:postgram/features/authentication/screens/register_screen.dart';
import 'package:postgram/features/onboarding/screens/onboarding_screen_1.dart';
import 'package:postgram/features/onboarding/screens/onboarding_screen_2.dart';
import 'package:postgram/features/onboarding/screens/onboarding_screen_3.dart';
import 'package:postgram/features/onboarding/screens/welcome_screen.dart';

void main() {
  const viewports = <Size>[
    Size(320, 568),
    Size(390, 844),
    Size(768, 1024),
    Size(1440, 900),
  ];

  for (final viewport in viewports) {
    group('${viewport.width.toInt()}x${viewport.height.toInt()}', () {
      testWidgets('welcome screen lays out without overflow', (tester) async {
        _setViewport(tester, viewport);
        await tester.pumpWidget(const MaterialApp(home: WelcomeScreen()));
        await tester.pump(const Duration(milliseconds: 800));
        expect(tester.takeException(), isNull);
        expect(find.text('Welcome to Postgram'), findsOneWidget);
      });

      testWidgets('onboarding screen 1 lays out without overflow', (
        tester,
      ) async {
        _setViewport(tester, viewport);
        await tester.pumpWidget(const MaterialApp(home: OnboardingScreen1()));
        await tester.pump(const Duration(milliseconds: 800));
        expect(tester.takeException(), isNull);
        expect(find.text('Connect with People'), findsOneWidget);
      });

      testWidgets('onboarding screen 2 lays out without overflow', (
        tester,
      ) async {
        _setViewport(tester, viewport);
        await tester.pumpWidget(const MaterialApp(home: OnboardingScreen2()));
        await tester.pump(const Duration(milliseconds: 800));
        expect(tester.takeException(), isNull);
        expect(find.text('Share Your World'), findsOneWidget);
      });

      testWidgets('onboarding screen 3 lays out without overflow', (
        tester,
      ) async {
        _setViewport(tester, viewport);
        await tester.pumpWidget(const MaterialApp(home: OnboardingScreen3()));
        await tester.pump(const Duration(milliseconds: 800));
        expect(tester.takeException(), isNull);
        expect(find.text('Find Your Community'), findsOneWidget);
      });

      testWidgets('login screen lays out without overflow', (tester) async {
        _setViewport(tester, viewport);
        await tester.pumpWidget(
          const ProviderScope(child: MaterialApp(home: LoginScreen())),
        );
        await tester.pump(const Duration(milliseconds: 800));
        expect(tester.takeException(), isNull);
        expect(find.text('Welcome back'), findsOneWidget);
      });

      testWidgets('register screen lays out without overflow', (tester) async {
        _setViewport(tester, viewport);
        await tester.pumpWidget(
          const ProviderScope(child: MaterialApp(home: RegisterScreen())),
        );
        await tester.pump(const Duration(milliseconds: 800));
        expect(tester.takeException(), isNull);
        expect(find.text('Create Your Account'), findsOneWidget);
      });

      testWidgets('account setup screen lays out without overflow', (
        tester,
      ) async {
        _setViewport(tester, viewport);
        await tester.pumpWidget(
          const ProviderScope(child: MaterialApp(home: AccountSetupScreen())),
        );
        await tester.pump(const Duration(milliseconds: 800));
        expect(tester.takeException(), isNull);
        expect(find.text("Let's Set Up Your Account"), findsOneWidget);
      });

      testWidgets('phone auth screen lays out without overflow', (
        tester,
      ) async {
        _setViewport(tester, viewport);
        await tester.pumpWidget(
          const ProviderScope(child: MaterialApp(home: PhoneAuthScreen())),
        );
        await tester.pump(const Duration(milliseconds: 800));
        expect(tester.takeException(), isNull);
        expect(find.text('Phone Number Verification'), findsOneWidget);
      });

      testWidgets('reset-password screen lays out without overflow', (
        tester,
      ) async {
        _setViewport(tester, viewport);
        await tester.pumpWidget(const MaterialApp(home: ResetPasswordScreen()));
        await tester.pump(const Duration(milliseconds: 800));
        expect(tester.takeException(), isNull);
        expect(find.text('Reset Password'), findsOneWidget);
      });

      testWidgets('session-expired screen lays out without overflow', (
        tester,
      ) async {
        _setViewport(tester, viewport);
        await tester.pumpWidget(
          const MaterialApp(home: SessionExpiredScreen()),
        );
        await tester.pump(const Duration(milliseconds: 800));
        expect(tester.takeException(), isNull);
        expect(find.text('Your Session Has Expired'), findsOneWidget);
      });

      testWidgets('setup-complete screen lays out without overflow', (
        tester,
      ) async {
        _setViewport(tester, viewport);
        await tester.pumpWidget(const MaterialApp(home: SetupCompleteScreen()));
        await tester.pump(const Duration(milliseconds: 800));
        expect(tester.takeException(), isNull);
        expect(find.text("You're All Set!"), findsOneWidget);
      });

      testWidgets('forgot-password screen lays out without overflow', (
        tester,
      ) async {
        _setViewport(tester, viewport);
        await tester.pumpWidget(
          const ProviderScope(child: MaterialApp(home: ForgotPasswordScreen())),
        );
        await tester.pump(const Duration(milliseconds: 800));
        expect(tester.takeException(), isNull);
        expect(find.text('Forgot Password?'), findsOneWidget);
      });
    });
  }
}

void _setViewport(WidgetTester tester, Size viewport) {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
