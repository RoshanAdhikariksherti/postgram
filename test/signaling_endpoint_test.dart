import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/features/voice_calling/services/signaling_client.dart';

void main() {
  test('loopback signaling URLs are rewritten for the Android emulator', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      expect(
        SignalingClient.resolveServerUrl('http://localhost:3000'),
        'http://10.0.2.2:3000',
      );
      expect(
        SignalingClient.resolveServerUrl('http://127.0.0.1:3000'),
        'http://10.0.2.2:3000',
      );
      expect(
        SignalingClient.resolveServerUrl('http://192.168.1.20:3000'),
        'http://192.168.1.20:3000',
      );
      expect(SignalingClient.resolveServerUrl('  '), '');
      expect(
        SignalingClient.resolveServerUrl('https://calls.example.com'),
        'https://calls.example.com',
      );
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('non-Android platforms keep the configured URL', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      expect(
        SignalingClient.resolveServerUrl('http://localhost:3000'),
        'http://localhost:3000',
      );
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
