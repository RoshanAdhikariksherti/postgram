import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/core/theme/app_theme.dart';
import 'package:postgram/features/market/repositories/market_repository.dart';
import 'package:postgram/features/market/screens/market_screen.dart';
import 'package:postgram/features/system/repositories/system_status_repository.dart';

void main() {
  group('MarketItem & SystemStatus models', () {
    test('MarketItem serializes and SystemStatus parses Firestore data', () {
      final now = DateTime.now();
      final item = MarketItem(
        id: 'm1',
        sellerUid: 'u1',
        sellerName: 'Roshan',
        title: 'Violet LUT Pack',
        description: 'Color grading presets for Reels',
        priceUsd: 12.50,
        category: 'Presets',
        createdAt: now,
      );
      final map = item.toMap();
      expect(map['title'], 'Violet LUT Pack');
      expect(map['priceUsd'], 12.50);

      final status = SystemStatus.fromMap({
        'maintenanceMode': true,
        'maintenanceMessage': 'Upgrading CDN',
        'minRequiredVersion': '1.2.0',
        'services': {'Firebase Auth': 'Operational'},
      });
      expect(status.maintenanceMode, isTrue);
      expect(status.maintenanceMessage, 'Upgrading CDN');
      expect(status.minRequiredVersion, '1.2.0');
      expect(status.services['Firebase Auth'], 'Operational');
    });

    testWidgets('MarketScreen renders Firestore items via provider override',
        (tester) async {
      final sampleItem = MarketItem(
        id: 'm1',
        sellerUid: 'u1',
        sellerName: 'Roshan',
        title: 'Postgram UI Kit',
        description: 'Dark & Light theme presets',
        priceUsd: 19.0,
        category: 'Digital',
        createdAt: DateTime.now(),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            marketItemsProvider('All').overrideWith(
              (ref) => Stream.value([sampleItem]),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const MarketScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Postgram UI Kit'), findsOneWidget);
      expect(find.text('\$19.00'), findsOneWidget);
    });
  });
}
