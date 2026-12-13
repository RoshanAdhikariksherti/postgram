import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/core/network/app_back_button_dispatcher.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'lets router back handlers run and consumes unhandled system back',
    () async {
      final dispatcher = AppBackButtonDispatcher();
      var handlerCalled = false;

      Future<bool> routeBackHandler() async {
        handlerCalled = true;
        return false;
      }

      dispatcher.addCallback(routeBackHandler);
      expect(await dispatcher.didPopRoute(), isTrue);
      expect(handlerCalled, isTrue);
      dispatcher.removeCallback(routeBackHandler);
    },
  );
}
