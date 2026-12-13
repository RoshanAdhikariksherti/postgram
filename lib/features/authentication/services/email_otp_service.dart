import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Sends and checks the 6-digit email verification code via Cloud Functions.
class EmailOtpService {
  EmailOtpService({FirebaseFunctions? functions})
    : _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFunctions _functions;

  /// Emails a new code. Returns true if the account is already verified.
  Future<bool> sendCode() async {
    final result = await _functions
        .httpsCallable('sendEmailVerificationOtp')
        .call();
    final data = Map<String, dynamic>.from(result.data as Map);
    return data['alreadyVerified'] == true;
  }

  /// Checks the code. On success refreshes the ID token so the verified
  /// flag is visible to the rest of the app.
  Future<bool> verifyCode(String code) async {
    final result = await _functions
        .httpsCallable('verifyEmailOtp')
        .call<Map<String, dynamic>>({'code': code});
    final verified = result.data['verified'] == true;
    if (verified) {
      await FirebaseAuth.instance.currentUser?.getIdToken(true);
    }
    return verified;
  }
}
