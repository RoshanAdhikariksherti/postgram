const functions = require('firebase-functions');
const admin = require('firebase-admin');
const crypto = require('crypto');

const CODE_TTL_MS = 10 * 60 * 1000;
const RESEND_COOLDOWN_MS = 30 * 1000;
const MAX_ATTEMPTS = 5;
const OTP_COLLECTION = 'email_verification_otps';

function hashCode(uid, code) {
  return crypto.createHash('sha256').update(`${uid}:${code}`).digest('hex');
}

function requireUser(context) {
  const uid = context.auth && context.auth.uid;
  if (!uid) throw new functions.https.HttpsError('unauthenticated', 'Sign in first.');
  return uid;
}

// Generates a 6-digit code, stores its hash, and emails it through the
// Firebase "Trigger Email" extension (collection `mail`).
const sendEmailVerificationOtp = functions.https.onCall(async (_data, context) => {
  const uid = requireUser(context);
  const email = context.auth.token.email;
  if (!email) {
    throw new functions.https.HttpsError('failed-precondition', 'No email on this account.');
  }

  const user = await admin.auth().getUser(uid);
  if (user.emailVerified) return { alreadyVerified: true };

  const db = admin.firestore();
  const ref = db.collection(OTP_COLLECTION).doc(uid);
  const now = Date.now();
  const snap = await ref.get();
  if (snap.exists && now - snap.data().sentAt < RESEND_COOLDOWN_MS) {
    throw new functions.https.HttpsError(
      'resource-exhausted',
      'Please wait a moment before requesting another code.',
    );
  }

  const code = crypto.randomInt(0, 1000000).toString().padStart(6, '0');
  await ref.set({
    codeHash: hashCode(uid, code),
    expiresAt: now + CODE_TTL_MS,
    attempts: 0,
    sentAt: now,
  });

  await db.collection('mail').add({
    to: email,
    message: {
      subject: `${code} is your Postgram verification code`,
      text: `Your Postgram verification code is ${code}. It expires in 10 minutes. If you did not create a Postgram account, ignore this email.`,
      html: `<p>Your Postgram verification code is <strong style="font-size:20px;letter-spacing:4px">${code}</strong>.</p><p>It expires in 10 minutes. If you did not create a Postgram account, ignore this email.</p>`,
    },
  });

  return { sent: true, expiresInSeconds: CODE_TTL_MS / 1000 };
});

// Checks the submitted code against the stored hash. On success marks the
// Firebase Auth user as email-verified and removes the pending code.
const verifyEmailOtp = functions.https.onCall(async (data, context) => {
  const uid = requireUser(context);
  const code = String((data && data.code) || '');
  if (!/^\d{6}$/.test(code)) {
    throw new functions.https.HttpsError('invalid-argument', 'Enter the 6-digit code.');
  }

  const db = admin.firestore();
  const ref = db.collection(OTP_COLLECTION).doc(uid);
  const snap = await ref.get();
  if (!snap.exists) {
    throw new functions.https.HttpsError('failed-precondition', 'Request a new code.');
  }
  const pending = snap.data();
  if (pending.attempts >= MAX_ATTEMPTS) {
    throw new functions.https.HttpsError('resource-exhausted', 'Too many attempts. Request a new code.');
  }
  if (Date.now() > pending.expiresAt) {
    throw new functions.https.HttpsError('deadline-exceeded', 'This code has expired. Request a new one.');
  }

  const expected = Buffer.from(pending.codeHash, 'hex');
  const given = Buffer.from(hashCode(uid, code), 'hex');
  if (expected.length !== given.length || !crypto.timingSafeEqual(expected, given)) {
    await ref.update({ attempts: admin.firestore.FieldValue.increment(1) });
    throw new functions.https.HttpsError('invalid-argument', 'Incorrect code. Please try again.');
  }

  await admin.auth().updateUser(uid, { emailVerified: true });
  await ref.delete();
  return { verified: true };
});

module.exports = { sendEmailVerificationOtp, verifyEmailOtp };
