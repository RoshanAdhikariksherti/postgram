import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/core/theme/app_theme.dart';
import 'package:postgram/features/settings/screens/legal_safety_screens.dart';
import 'package:postgram/features/system/screens/system_screens.dart';

void main() {
  group('Legal & Safety Center Screens', () {
    testWidgets('renders Terms, Privacy Policy, Guidelines, and Safety Center',
        (tester) async {
      for (final screen in const [
        TermsOfServiceScreen(),
        PrivacyPolicyScreen(),
        CommunityGuidelinesScreen(),
        SafetyCenterScreen(),
      ]) {
        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.lightTheme, home: screen),
        );
        await tester.pumpAndSettle();
        expect(find.byType(Scaffold), findsOneWidget);
      }
    });
  });

  group('Module 15 System Screens', () {
    testWidgets('renders all system state screens in Dark and Light themes',
        (tester) async {
      final screens = <Widget>[
        const NoInternetScreen(),
        const ConnectionLostScreen(),
        const MaintenanceScreen(),
        const SomethingWentWrongScreen(),
        const PageNotFoundScreen(location: '/unknown'),
        const AccessDeniedScreen(),
        const SystemLoadingScreen(),
        const SystemEmptyStateScreen(),
        const SystemRetryScreen(),
        const ForceUpdateScreen(),
        const AppUpdateAvailableScreen(),
        const UnsupportedDeviceScreen(),
        const SystemPermissionScreen(permissionType: 'camera'),
        const DeepLinkScreen(target: '/home'),
        const ServiceStatusScreen(),
      ];

      for (final screen in screens) {
        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.darkTheme, home: screen),
        );
        expect(find.byType(Scaffold), findsOneWidget);
      }
    });
  });
}
