import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/features/calls/repositories/call_settings_repository.dart';

void main() {
  group('call privacy defaults', () {
    test('missing and unrecognized caller policies allow everyone', () {
      expect(CallSettingsRepository.normalizeWhoCanCallMe(null), 'everyone');
      expect(
        CallSettingsRepository.normalizeWhoCanCallMe('legacy-value'),
        'everyone',
      );
      expect(CallSettingsRepository.normalizeWhoCanCallMe(42), 'everyone');
    });

    test('recognized restrictions are preserved', () {
      expect(
        CallSettingsRepository.normalizeWhoCanCallMe('followers'),
        'followers',
      );
      expect(CallSettingsRepository.normalizeWhoCanCallMe('nobody'), 'nobody');
    });
  });
}
