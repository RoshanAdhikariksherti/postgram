import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:postgram/features/authentication/repositories/google_auth_exception.dart';
import 'package:postgram/features/authentication/repositories/windows_google_sign_in.dart'
    if (dart.library.js_interop) 'package:postgram/features/authentication/repositories/windows_google_sign_in_stub.dart';
import 'package:postgram/features/notifications/services/notification_service.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/features/sessions_management/models/session_model.dart';
import 'package:postgram/features/sessions_management/repositories/sessions_repository.dart';
import 'package:postgram/shared/models/user_profile.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    null,
    beforeSessionEnd: () =>
        ref.read(notificationServiceProvider).deleteTokenForCurrentUser(),
  );
});

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});

class SavedGoogleAccount {
  const SavedGoogleAccount({
    required this.uid,
    required this.email,
    required this.displayName,
    this.photoUrl,
  });

  final String uid;
  final String email;
  final String displayName;
  final String? photoUrl;

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'email': email,
        'displayName': displayName,
        'photoUrl': photoUrl,
      };

  factory SavedGoogleAccount.fromJson(Map<String, dynamic> json) =>
      SavedGoogleAccount(
        uid: (json['uid'] ?? '').toString(),
        email: (json['email'] ?? '').toString(),
        displayName: (json['displayName'] ?? '').toString(),
        photoUrl: json['photoUrl'] as String?,
      );
}

class AuthRepository {
  static const _kSavedGoogleAccounts = 'postgram_saved_google_accounts';

  /// Firebase Web OAuth client ID (same Google Cloud project). Required on
  /// Android/Windows so Google mints an ID token whose audience Firebase
  /// accepts; without it the account picker succeeds but Firebase rejects the
  /// (null) idToken and the user stays on the login screen.
  static const _googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );

  /// iOS/macOS OAuth client ID (needed by google_sign_in on Apple platforms).
  static const _googleIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
  );

  final FirebaseAuth? _authInstance;
  final Future<void> Function()? _beforeSessionEnd;
  Future<void>? _googleSignInInitialization;

  AuthRepository(FirebaseAuth? auth,
      {Future<void> Function()? beforeSessionEnd})
      : _authInstance = auth,
        _beforeSessionEnd = beforeSessionEnd;

  /// Resolved on first use so the repository can be created before Firebase is
  /// ready.
  FirebaseAuth get _auth => _authInstance ?? FirebaseAuth.instance;

  GoogleSignIn get _googleSignIn => GoogleSignIn.instance;

  Future<void> _initializeGoogleSignIn() {
    return _googleSignInInitialization ??= () async {
      if (_googleServerClientId.isEmpty) {
        // Without a server (web) client ID google_sign_in v7 does not mint an
        // idToken on Android: Firebase then rejects the credential and sign-in
        // always falls back to the login screen after choosing an account.
        debugPrint(
          'Google Sign-In: GOOGLE_SERVER_CLIENT_ID is not set — '
          'build with --dart-define=GOOGLE_SERVER_CLIENT_ID=<Firebase web '
          'client id> or Google sign-in cannot produce a Firebase idToken.',
        );
      }
      await _googleSignIn.initialize(
        serverClientId: _googleServerClientId.isEmpty
            ? null
            : _googleServerClientId,
        clientId: _googleIosClientId.isEmpty ? null : _googleIosClientId,
      );
    }();
  }

  Stream<User?> get authStateChanges => _auth.authStateChanges().map((user) {
    // Register an app-install session after a cold start where Firebase
    // restores a persisted login without going through a sign-in method.
    // This runs in the background: the session record is optional and must
    // not delay emitting the user, otherwise every screen that watches the
    // auth state (the home shell, splash) stalls until it is written.
    if (user != null) unawaited(_recordSignIn(user));
    return user;
  });

  User? get currentUser => _auth.currentUser;

  // 1. Email & Password Registration
  Future<UserCredential> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      if (credential.user != null) await _recordSignIn(credential.user!);
      return credential;
    } catch (e) {
      rethrow;
    }
  }

  // 2. Email & Password Sign In
  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      if (credential.user != null) await _recordSignIn(credential.user!);
      return credential;
    } catch (e) {
      rethrow;
    }
  }

  Future<List<SavedGoogleAccount>> getSavedGoogleAccounts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kSavedGoogleAccounts);
      if (raw == null || raw.isEmpty) return const [];
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(SavedGoogleAccount.fromJson)
          .where((a) => a.email.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> removeSavedGoogleAccount(String email) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = await getSavedGoogleAccounts();
      final next = existing.where((a) => a.email != email).toList();
      await prefs.setString(
        _kSavedGoogleAccounts,
        jsonEncode(next.map((a) => a.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> _saveGoogleAccount(User user) async {
    final email = user.email?.trim() ?? '';
    if (email.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = await getSavedGoogleAccounts();
      final updated = [
        SavedGoogleAccount(
          uid: user.uid,
          email: email,
          displayName: (user.displayName?.trim().isNotEmpty ?? false)
              ? user.displayName!.trim()
              : email.split('@').first,
          photoUrl: user.photoURL,
        ),
        ...existing.where((a) => a.email != email),
      ];
      await prefs.setString(
        _kSavedGoogleAccounts,
        jsonEncode(updated.map((a) => a.toJson()).toList()),
      );
    } catch (_) {}
  }

  // 3. Google Sign In
  Future<UserCredential?> signInWithGoogle({String? loginHint}) async {
    try {
      final UserCredential userCredential;
      if (kIsWeb) {
        try {
          await _auth.setPersistence(Persistence.LOCAL);
        } catch (_) {}
        final provider = GoogleAuthProvider()
          ..addScope('email')
          ..addScope('profile')
          ..setCustomParameters({
            'prompt': 'select_account',
            if (loginHint != null && loginHint.trim().isNotEmpty)
              'login_hint': loginHint.trim(),
          });
        try {
          userCredential = await _auth.signInWithPopup(provider);
        } on FirebaseAuthException catch (e) {
          if (e.code != 'missing-initial-state') rethrow;
          await _auth.signInWithRedirect(provider);
          return null;
        }
      } else {
        switch (defaultTargetPlatform) {
          case TargetPlatform.android:
          case TargetPlatform.iOS:
          case TargetPlatform.macOS:
            await _initializeGoogleSignIn();
            try {
              await _googleSignIn.signOut();
            } catch (_) {}
            final googleUser = await _googleSignIn.authenticate();
            final googleAuth = googleUser.authentication;
            final idToken = googleAuth.idToken;
            if (idToken == null || idToken.isEmpty) {
              // v7 never returns an idToken without a serverClientId: fail
              // with an actionable message instead of sending Firebase an
              // empty credential that lands as a vague rejection.
              throw const GoogleAuthException(
                'google-missing-id-token',
                'Google sign-in completed but no ID token was returned. '
                    'Build with GOOGLE_SERVER_CLIENT_ID set to the Firebase '
                    'Web OAuth client ID (same Google Cloud project).',
              );
            }
            userCredential = await _auth.signInWithCredential(
              GoogleAuthProvider.credential(idToken: idToken),
            );
          case TargetPlatform.windows:
            final tokens = await signInWithGoogleOnWindows();
            if (tokens == null) return null;
            userCredential = await _auth.signInWithCredential(
              GoogleAuthProvider.credential(
                idToken: tokens.idToken,
                accessToken: tokens.accessToken,
              ),
            );
          case TargetPlatform.linux:
          case TargetPlatform.fuchsia:
            throw const GoogleAuthException(
              'unsupported-platform',
              'Google sign-in is not supported on this platform.',
            );
        }
      }

      final user = userCredential.user;
      if (user != null) {
        // The user is already authenticated at this point. Only the profile
        // must exist before navigating home; the saved-account list and the
        // sign-in session record are optional and are written in the
        // background so sign-in does not stall on extra round-trips.
        unawaited(_saveGoogleAccount(user));
        await _ensureUserProfile(user);
        unawaited(_recordSignIn(user));
      }
      return userCredential;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'popup-closed-by-user' ||
          e.code == 'web-popup-closed-by-user' ||
          e.code == 'web-canceled' ||
          e.code == 'canceled') {
        return null;
      }
      debugPrint('Google Sign-In Error: $e');
      rethrow;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      debugPrint('Google Sign-In Error: $e');
      rethrow;
    } catch (e) {
      debugPrint('Google Sign-In Error: $e');
      rethrow;
    }
  }

  Future<UserCredential?> completeWebRedirectSignIn() async {
    if (!kIsWeb) return null;

    final credential = await _auth.getRedirectResult();
    final user = credential.user;
    if (user != null) {
      await _ensureUserProfile(user);
      unawaited(_recordSignIn(user));
    }
    return credential;
  }

  /// Identity values that older / other flows (guest upgrade, early builds)
  /// may have left on a profile. A Google sign-in heals exactly these
  /// placeholders with the real Google account data; anything the user has
  /// personalised themselves is never overwritten.
  static const Set<String> _placeholderDisplayNames = {
    '',
    'Guest',
    'Postgram User',
  };

  Future<void> _ensureUserProfile(User user) async {
    try {
      final profileRepo = ProfileRepository(FirebaseFirestore.instance);
      final existingProfile = await profileRepo.getUserProfile(user.uid);
      if (existingProfile != null) {
        await _healPlaceholderProfile(user, existingProfile, profileRepo);
        return;
      }

      final emailPrefix = (user.email != null && user.email!.contains('@'))
          ? user.email!
              .split('@')
              .first
              .replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '')
              .toLowerCase()
          : 'user';
      final suffix = user.uid.length >= 4
          ? user.uid.substring(user.uid.length - 4).toLowerCase()
          : user.uid.toLowerCase();
      String baseUsername = '${emailPrefix}_$suffix';
      if (baseUsername.length > 20) {
        baseUsername = baseUsername.substring(0, 20);
      }

      final displayName =
          (user.displayName != null && user.displayName!.trim().isNotEmpty)
              ? user.displayName!.trim()
              : (user.email != null && user.email!.isNotEmpty
                  ? user.email!.split('@').first
                  : 'Postgram User');

      await profileRepo.createUserProfile(
        UserProfile(
          uid: user.uid,
          email: user.email ?? '',
          username: baseUsername,
          displayName: displayName,
          photoUrl: user.photoURL,
          createdAt: DateTime.now(),
        ),
      );
    } catch (e) {
      debugPrint('Error provisioning profile for Google user: $e');
    }
  }

  /// Backfills the real Google identity (name / email / photo) onto an
  /// existing profile that still carries placeholder values, so a user who
  /// signed up through an older or different flow does not keep seeing dummy
  /// data on their profile after signing in with Google.
  Future<void> _healPlaceholderProfile(
    User user,
    UserProfile existingProfile,
    ProfileRepository profileRepo,
  ) async {
    try {
      final googleName = user.displayName?.trim() ?? '';
      final googlePhoto = user.photoURL?.trim() ?? '';
      final googleEmail = user.email?.trim() ?? '';

      final patch = <String, Object?>{};
      if (_placeholderDisplayNames.contains(
            existingProfile.displayName.trim(),
          ) &&
          googleName.isNotEmpty) {
        patch['displayName'] = googleName;
      }
      if ((existingProfile.photoUrl ?? '').trim().isEmpty &&
          googlePhoto.isNotEmpty) {
        patch['photoUrl'] = googlePhoto;
      }
      if (existingProfile.email.trim().isEmpty && googleEmail.isNotEmpty) {
        patch['email'] = googleEmail;
      }
      if (patch.isEmpty) return;
      await profileRepo.updateProfileFields(user.uid, patch);
    } catch (e) {
      debugPrint('Error healing placeholder profile for Google user: $e');
    }
  }

  // 4. Apple Sign In
  Future<UserCredential?> signInWithApple() async {
    try {
      final appleProvider = AppleAuthProvider();
      final credential = await _auth.signInWithProvider(appleProvider);
      if (credential.user != null) await _recordSignIn(credential.user!);
      return credential;
    } catch (e) {
      debugPrint('Apple Sign-In Error: $e');
      rethrow;
    }
  }

  // 5. Phone Number OTP Verification
  Future<void> verifyPhoneNumber({
    required String phoneNumber,
    required Function(String verificationId) onCodeSent,
    required Function(FirebaseAuthException e) onVerificationFailed,
    required Function(PhoneAuthCredential credential) onVerificationCompleted,
  }) async {
    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      verificationCompleted: onVerificationCompleted,
      verificationFailed: onVerificationFailed,
      codeSent: (String verificationId, int? resendToken) {
        onCodeSent(verificationId);
      },
      codeAutoRetrievalTimeout: (String verificationId) {},
    );
  }

  Future<UserCredential> signInWithOTP({
    required String verificationId,
    required String smsCode,
  }) async {
    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode,
    );
    final userCredential = await _auth.signInWithCredential(credential);
    if (userCredential.user != null) {
      await _recordSignIn(userCredential.user!);
    }
    return userCredential;
  }

  /// Sign in with an already-built credential (for example a phone
  /// [PhoneAuthCredential]). Kept on the repository so screens never touch
  /// [FirebaseAuth] directly.
  Future<UserCredential> signInWithCredential(AuthCredential credential) {
    return _auth.signInWithCredential(credential);
  }

  /// Phone verification that preserves the resend token and auto-retrieval
  /// timeout, for the dedicated SMS verification screens.
  Future<void> verifyPhoneNumberWithResend({
    required String phoneNumber,
    int? forceResendingToken,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(FirebaseAuthException e) onVerificationFailed,
    required void Function(PhoneAuthCredential credential)
    onVerificationCompleted,
    required void Function(String verificationId) onAutoRetrievalTimeout,
  }) async {
    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      forceResendingToken: forceResendingToken,
      verificationCompleted: onVerificationCompleted,
      verificationFailed: onVerificationFailed,
      codeSent: onCodeSent,
      codeAutoRetrievalTimeout: onAutoRetrievalTimeout,
    );
  }

  /// Finalize a password reset using the `oobCode` from the reset link.
  Future<void> confirmPasswordReset({
    required String code,
    required String newPassword,
  }) {
    return _auth.confirmPasswordReset(code: code, newPassword: newPassword);
  }

  /// Set the web auth persistence strategy (LOCAL vs SESSION).
  Future<void> setPersistence(Persistence persistence) {
    return _auth.setPersistence(persistence);
  }

  // 6. Account Recovery / Password Reset
  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  // 6b. Guest (anonymous) sign-in.
  //
  // Creates (or resumes) an anonymous Firebase Auth session and provisions a
  // guest profile so Firestore-backed features work immediately. Guests can
  // later be upgraded to a permanent account via [upgradeGuestAccount].
  Future<User> signInAsGuest() async {
    final existing = _auth.currentUser;
    final User user;
    if (existing != null && existing.isAnonymous) {
      user = existing; // resume the current guest session
    } else {
      final cred = await _auth.signInAnonymously();
      user = cred.user!;
    }

    final profileRepo = ProfileRepository(FirebaseFirestore.instance);
    final profile = await profileRepo.getUserProfile(user.uid);
    if (profile == null) {
      final suffix = user.uid.length >= 6
          ? user.uid.substring(user.uid.length - 6).toLowerCase()
          : user.uid.toLowerCase();
      await profileRepo.createUserProfile(
        UserProfile(
          uid: user.uid,
          email: '',
          username: 'guest_$suffix',
          displayName: 'Guest',
          createdAt: DateTime.now(),
        ),
      );
    }
    await _recordSignIn(user);
    return user;
  }

  Future<void> _recordSignIn(User user) async {
    try {
      final platform = _sessionPlatform;
      final deviceType = platform == 'web'
          ? 'web'
          : (platform == 'windows' ||
                  platform == 'macos' ||
                  platform == 'linux')
              ? 'desktop'
              : 'mobile';
      final session = SessionModel.fromFirebaseUser(
        user,
        deviceId: 'pending',
        deviceName: platform == 'web' ? 'Postgram Web' : 'Postgram $platform',
        deviceType: deviceType,
        platform: platform,
        userAgent: 'Postgram Flutter ($platform)',
      );
      final repository = SessionsRepository(
          firestore: FirebaseFirestore.instance, auth: _auth);
      await repository.startCurrentDeviceSession(session);
      await repository.removeLegacyCredentialFields();
    } catch (error) {
      // Authentication should still succeed if the optional activity record
      // cannot be written (for example, while offline).
      debugPrint('Could not record Postgram sign-in activity: $error');
    }
  }

  String get _sessionPlatform {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.iOS:
        return 'ios';
      case TargetPlatform.windows:
        return 'windows';
      case TargetPlatform.macOS:
        return 'macos';
      case TargetPlatform.linux:
        return 'linux';
      case TargetPlatform.fuchsia:
        return 'unknown';
    }
  }

  // 6c. Upgrade the current anonymous guest to a permanent email account,
  // keeping their uid, profile, posts and social graph intact.
  Future<UserCredential> upgradeGuestAccount({
    required String email,
    required String password,
  }) async {
    final user = _auth.currentUser;
    if (user == null || !user.isAnonymous) {
      throw Exception('No guest session to upgrade.');
    }
    final credential = EmailAuthProvider.credential(
      email: email,
      password: password,
    );
    return await user.linkWithCredential(credential);
  }

  // 7. Change Email
  Future<void> updateEmail(String newEmail) async {
    await _auth.currentUser?.verifyBeforeUpdateEmail(newEmail);
  }

  // 8. Change Password
  Future<void> updatePassword(String newPassword) async {
    await _auth.currentUser?.updatePassword(newPassword);
  }

  // 9. Delete Account
  Future<void> deleteAccount() async {
    await _prepareForSessionEnd();
    await _auth.currentUser?.delete();
  }

  Future<void> _prepareForSessionEnd() async {
    try {
      final sessionRepository = SessionsRepository(
        firestore: FirebaseFirestore.instance,
        auth: _auth,
      );
      final currentSession = await sessionRepository.getCurrentSession();
      if (currentSession != null) {
        await sessionRepository.revokeSession(currentSession.id);
      }
    } catch (_) {
      // Sign-out should work even when the activity record cannot be updated.
      debugPrint('Could not mark this app session record ended');
    }
    try {
      await _beforeSessionEnd?.call();
    } catch (_) {
      // Sign-out must still work if notification cleanup is unavailable.
      debugPrint('Notification token cleanup failed before sign-out');
    }
  }

  // 10. Logout
  Future<void> signOut() async {
    await _prepareForSessionEnd();
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      try {
        await _googleSignIn.signOut();
      } catch (_) {}
    }
    await _auth.signOut();
  }
}
