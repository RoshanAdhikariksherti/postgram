# audit_auth.md — Authentication module (READ-ONLY)

Barrel `screens/screens.dart` exports only **10 of 15** screens (omits verification_code, sms_verify, set_new_password, setup_profile, verify_account) → import-directly in router.

## Status table
| Screen | File | Route | Reachable | Status |
|---|---|---|---|---|
| LoginScreen | login_screen.dart | /login | Y | **COMPLETE** |
| RegisterScreen | register_screen.dart | /register | Y | **COMPLETE** |
| ForgotPasswordScreen | forgot_password_screen.dart | /forgot-password | Y | **COMPLETE** |
| ResetPasswordScreen | reset_password_screen.dart | /reset-password | Y | **COMPLETE** |
| SetNewPasswordScreen | set_new_password_screen.dart | /set-new-password | Y | **COMPLETE** |
| PhoneAuthScreen | phone_auth_screen.dart | /phone-auth | Y | **COMPLETE** |
| SmsVerifyScreen | sms_verify_screen.dart | /sms-verify | Y | **COMPLETE** |
| VerifyEmailScreen | verify_email_screen.dart | /verify-email | Y | **COMPLETE** |
| AccountSetupScreen | account_setup_screen.dart | /account-setup | Y | **COMPLETE** |
| SetupCompleteScreen | setup_complete_screen.dart | /setup-complete | Y | **COMPLETE (terminal)** |
| SessionExpiredScreen | session_expired_screen.dart | /session-expired | Y | **COMPLETE (static)** |
| VerificationCodeScreen | verification_code_screen.dart | /verification-code | deep-link only | **PARTIAL** |
| VerifyAccountScreen | verify_account_screen.dart | /verify-account | deep-link only | **PARTIAL** |
| SetupProfileScreen | setup_profile_screen.dart | /setup-profile | deep-link only | **PARTIAL** |
| ChooseUsernameScreen | choose_username_screen.dart | /choose-username | Y | **PARTIAL** |

## Key verified findings (file:line)
- **No mocks/stubs/Future.delayed/dummy** in any auth screen. All actions hit real Firebase Auth / Firestore / Storage / Cloud Functions.
- Real backend: `login_screen.dart:98` signInWithEmail, `:253` Google; `register_screen.dart:96` signUpWithEmail, `:89` upgradeGuest; `forgot_password_screen.dart:32` sendPasswordResetEmail; `reset_password_screen.dart:71/73`; `set_new_password_screen.dart:58/73/75`; `phone_auth_screen.dart:172` verifyPhoneNumber + `sms_verify_screen.dart:82/131/143` real PhoneAuthCredential; `verify_email_screen.dart:136/166` → Cloud Function `functions/emailVerification.js:22/65/93` (SHA-256 OTP hash, TTL, `updateUser({emailVerified:true})`).
- **2FA is gated here, implemented elsewhere**: `login_screen.dart:61/116/255` calls `TwoFactorAuthRepository().isTwoFactorEnabled()` → `/two-factor-challenge`. Real.
- **BUG (verified): ChooseUsernameScreen does not persist.** `choose_username_screen.dart:546-558` — both `_continueToNextStep` and `_chooseLater` only `context.push('/find-people')`; no `updateUsername`/`saveOnboardingProfile` call. Username is saved at register, so this screen is validation-only; if reached without a prior save the chosen handle is lost.
- **Deep-link-only entries (no in-app nav):** VerificationCodeScreen, VerifyAccountScreen, SetupProfileScreen — routes registered but no `context.push/go` anywhere → classify PARTIAL/ORPHAN-entry.
- **Rules gaps:** `verification_requests` collection (verify_account badge submit) has **no match** in firestore.rules → client write denied-all. `users` covered `firestore.rules:534`; `usernames` read/create `:954`; 2FA locked to Admin SDK `:1346-1386`.
- **Design:** uniform `context.palette`/`DesignTokens`; minor `Colors.white` spinners (`reset_password_screen.dart:135`, `set_new_password_screen.dart:236`).
- **Effects:** only LoginScreen uses `AuroraBackground`+`StaggeredReveal` (`:339/350`). No SkeletonShimmer/PressScale/HeroMedia in flow.
- **Quality:** controllers disposed, timers cancelled, `mounted` guards throughout, null-safe, no hardcoded user IDs.

## Verdict
Auth is the strongest module: genuinely backend-wired, no mock. Residual: 1 write bug (choose_username), 3 deep-link-only screens, 1 rules gap (verification_requests), barrel export incompleteness.
