import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:postgram/app.dart';
import 'package:postgram/firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux)) {
    JustAudioMediaKit.ensureInitialized();
  }
  if (kIsWeb) {
    try {
      await FirebaseAuth.instance.setPersistence(Persistence.LOCAL);
    } catch (_) {}
    try {
      // Wait for IndexedDB session restoration before GoRouter evaluates
      // FirebaseAuth.instance.currentUser in its initial redirect. onAuth-
      // StateChanged's first emission is the settled restored state, so this
      // returns quickly when signed out and only blocks up to the ceiling on a
      // slow/hung restore. A too-short ceiling lets a deep-link refresh bounce
      // a signed-in user to /login.
      await FirebaseAuth.instance
          .authStateChanges()
          .first
          .timeout(const Duration(seconds: 8));
    } catch (_) {}
  }
  runApp(const ProviderScope(child: PostgramApp()));
}
