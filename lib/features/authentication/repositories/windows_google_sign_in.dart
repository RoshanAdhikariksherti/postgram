import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:postgram/features/authentication/repositories/google_auth_exception.dart';
import 'package:url_launcher/url_launcher.dart';

typedef GoogleDesktopTokens = ({String idToken, String? accessToken});

const _desktopClientId = String.fromEnvironment('GOOGLE_DESKTOP_CLIENT_ID');

Future<GoogleDesktopTokens?> signInWithGoogleOnWindows() async {
  if (_desktopClientId.isEmpty) {
    throw const GoogleAuthException(
      'google-desktop-not-configured',
      'Windows Google sign-in needs a Desktop OAuth client. Build with '
          'GOOGLE_DESKTOP_CLIENT_ID set to that client ID.',
    );
  }

  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final redirectUri = 'http://127.0.0.1:${server.port}';
  final random = Random.secure();
  final state = _randomToken(random);
  final verifier = _randomToken(random);
  final digest = sha256.convert(utf8.encode(verifier));
  final challenge = base64Url.encode(digest.bytes).replaceAll('=', '');
  final callback = Completer<Uri>();

  server.listen(
    (request) => _handleCallback(request, callback, state),
    onError: (Object error, StackTrace stackTrace) {
      if (!callback.isCompleted) {
        callback.completeError(
          const GoogleAuthException(
            'google-callback-failed',
            'The Google sign-in callback could not be received. Please try again.',
          ),
          stackTrace,
        );
      }
    },
  );

  try {
    final authorizationUri =
        Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
      'client_id': _desktopClientId,
      'redirect_uri': redirectUri,
      'response_type': 'code',
      'scope': 'openid email profile',
      'code_challenge': challenge,
      'code_challenge_method': 'S256',
      'state': state,
      'prompt': 'select_account',
    });

    final launched = await launchUrl(
      authorizationUri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched) {
      throw const GoogleAuthException(
        'google-browser-unavailable',
        'The system browser could not be opened. Please try again.',
      );
    }

    final responseUri = await callback.future.timeout(
      const Duration(minutes: 3),
      onTimeout: () => throw const GoogleAuthException(
        'google-sign-in-timeout',
        'Google sign-in timed out. Please try again.',
      ),
    );

    final authorizationError = responseUri.queryParameters['error'];
    if (authorizationError == 'access_denied') return null;
    if (authorizationError != null) {
      throw GoogleAuthException(
        'google-authorization-failed',
        _authorizationErrorMessage(authorizationError),
      );
    }

    final code = responseUri.queryParameters['code'];
    if (code == null || code.isEmpty) {
      throw const GoogleAuthException(
        'google-authorization-failed',
        'Google did not return an authorization code. Please try again.',
      );
    }

    return _exchangeCode(
      code: code,
      redirectUri: redirectUri,
      verifier: verifier,
    );
  } finally {
    await server.close(force: true);
  }
}

String _randomToken(Random random) {
  final bytes = List<int>.generate(64, (_) => random.nextInt(256));
  return base64Url.encode(bytes).replaceAll('=', '');
}

Future<void> _handleCallback(
  HttpRequest request,
  Completer<Uri> callback,
  String expectedState,
) async {
  if (request.method != 'GET' || request.uri.path != '/') {
    await _writeResponse(request, HttpStatus.notFound, 'Not found');
    return;
  }

  final returnedState = request.uri.queryParameters['state'];
  if (returnedState != expectedState) {
    if (!callback.isCompleted) {
      callback.completeError(
        const GoogleAuthException(
          'google-state-mismatch',
          'Google sign-in could not be verified. Please try again.',
        ),
      );
    }
    await _writeResponse(
      request,
      HttpStatus.badRequest,
      'Invalid sign-in state.',
    );
    return;
  }

  if (!callback.isCompleted) callback.complete(request.uri);
  final cancelled = request.uri.queryParameters['error'] == 'access_denied';
  await _writeResponse(
    request,
    HttpStatus.ok,
    cancelled
        ? 'Sign-in cancelled. You can close this window.'
        : 'Sign-in complete. You can close this window and return to Postgram.',
  );
}

Future<void> _writeResponse(
  HttpRequest request,
  int statusCode,
  String message,
) async {
  request.response.statusCode = statusCode;
  request.response.headers.contentType = ContentType.html;
  request.response.headers.set('Cache-Control', 'no-store');
  request.response.headers.set('X-Content-Type-Options', 'nosniff');
  request.response.write(
    '<!doctype html><html><head><meta charset="utf-8"><title>Postgram</title></head>'
    '<body style="font-family:sans-serif;padding:32px;color:#17141f">'
    '<h1>Postgram</h1><p>$message</p></body></html>',
  );
  await request.response.close();
}

Future<GoogleDesktopTokens> _exchangeCode({
  required String code,
  required String redirectUri,
  required String verifier,
}) async {
  try {
    final response = await http.post(
      Uri.https('oauth2.googleapis.com', '/token'),
      body: {
        'client_id': _desktopClientId,
        'code': code,
        'code_verifier': verifier,
        'grant_type': 'authorization_code',
        'redirect_uri': redirectUri,
      },
    ).timeout(const Duration(seconds: 30));

    final data = jsonDecode(response.body);
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid token response');
    }

    if (response.statusCode != HttpStatus.ok) {
      final errorCode = data['error'];
      throw GoogleAuthException(
        'google-token-exchange-failed',
        _tokenErrorMessage(errorCode is String ? errorCode : ''),
      );
    }

    final idToken = data['id_token'];
    final accessToken = data['access_token'];
    if (idToken is! String || idToken.isEmpty) {
      throw const GoogleAuthException(
        'google-token-exchange-failed',
        'Google did not return an ID token. Please try again.',
      );
    }

    return (
      idToken: idToken,
      accessToken:
          accessToken is String && accessToken.isNotEmpty ? accessToken : null,
    );
  } on GoogleAuthException {
    rethrow;
  } on TimeoutException {
    throw const GoogleAuthException(
      'google-network-error',
      'Google sign-in timed out while contacting Google. Please try again.',
    );
  } on http.ClientException {
    throw const GoogleAuthException(
      'google-network-error',
      'Unable to contact Google. Check your internet connection and try again.',
    );
  } on SocketException {
    throw const GoogleAuthException(
      'google-network-error',
      'Unable to contact Google. Check your internet connection and try again.',
    );
  } on FormatException {
    throw const GoogleAuthException(
      'google-token-exchange-failed',
      'Google returned an invalid sign-in response. Please try again.',
    );
  }
}

String _authorizationErrorMessage(String errorCode) {
  return switch (errorCode) {
    'redirect_uri_mismatch' =>
      'The Desktop OAuth client is not configured for the loopback redirect.',
    'invalid_client' ||
    'deleted_client' ||
    'unauthorized_client' =>
      'The Desktop OAuth client is invalid. Check GOOGLE_DESKTOP_CLIENT_ID.',
    'access_denied' => 'Google sign-in was cancelled.',
    _ => 'Google sign-in was not completed. Please try again.',
  };
}

String _tokenErrorMessage(String errorCode) {
  return switch (errorCode) {
    'invalid_client' ||
    'unauthorized_client' ||
    'deleted_client' =>
      'The Desktop OAuth client is invalid. Create a Desktop app OAuth client in '
          'the Postgram Google Cloud project and rebuild with its client ID.',
    'redirect_uri_mismatch' =>
      'The Desktop OAuth client rejected the loopback redirect. Check its '
          'redirect configuration and try again.',
    'invalid_grant' =>
      'The Google authorization code expired. Please start sign-in again.',
    'invalid_request' =>
      'Google rejected the sign-in request. Check the Desktop OAuth client setup.',
    _ => 'Google sign-in could not be completed. Please try again.',
  };
}
