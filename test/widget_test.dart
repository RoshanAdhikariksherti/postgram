import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/screens/forgot_password_screen.dart';
import 'package:postgram/features/authentication/screens/login_screen.dart';

void main() {
  testWidgets('Postgram baseline widget test', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: Text('POSTGRAM'))),
      ),
    );
    expect(find.text('POSTGRAM'), findsOneWidget);
  });

  testWidgets('Forgot Password opens the reset email screen', (tester) async {
    final router = GoRouter(
      initialLocation: '/login',
      routes: [
        GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
        GoRoute(
          path: '/forgot-password',
          builder: (_, __) => const ForgotPasswordScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await tester.pump(const Duration(milliseconds: 500));

    final forgotPassword = find.text('Forgot password?');
    await tester.ensureVisible(forgotPassword);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(forgotPassword);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    expect(find.text('Send Reset Link'), findsOneWidget);
  });

  testWidgets('Forgot Password rejects an invalid email locally',
      (tester) async {
    final router = GoRouter(
      initialLocation: '/forgot-password',
      routes: [
        GoRoute(
          path: '/forgot-password',
          builder: (_, __) => const ForgotPasswordScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'not-an-email');
    await tester.tap(find.text('Send Reset Link'));
    await tester.pump();

    expect(find.text('Please enter a valid email address'), findsOneWidget);
    expect(router.routerDelegate.currentConfiguration.uri.path,
        '/forgot-password');
  });
}
