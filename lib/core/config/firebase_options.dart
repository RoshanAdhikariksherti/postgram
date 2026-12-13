import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for Postgram application.
/// Allows production configuration or fallback for development.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyPOSTGRAM_WEB_API_KEY_PLACEHOLDER',
    appId: '1:100000000000:web:postgramwebid',
    messagingSenderId: '100000000000',
    projectId: 'postgram-app',
    authDomain: 'postgram-app.firebaseapp.com',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyPOSTGRAM_ANDROID_API_KEY_PLACEHOLDER',
    appId: '1:100000000000:android:postgramandroidid',
    messagingSenderId: '100000000000',
    projectId: 'postgram-app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyPOSTGRAM_IOS_API_KEY_PLACEHOLDER',
    appId: '1:100000000000:ios:postgramiosid',
    messagingSenderId: '100000000000',
    projectId: 'postgram-app',
    iosBundleId: 'com.postgram.app',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyPOSTGRAM_MACOS_API_KEY_PLACEHOLDER',
    appId: '1:100000000000:ios:postgrammacosid',
    messagingSenderId: '100000000000',
    projectId: 'postgram-app',
    iosBundleId: 'com.postgram.app',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyPOSTGRAM_WINDOWS_API_KEY_PLACEHOLDER',
    appId: '1:100000000000:web:postgramwindowsid',
    messagingSenderId: '100000000000',
    projectId: 'postgram-app',
  );
}
