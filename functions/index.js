const functions = require('firebase-functions');
const admin = require('firebase-admin');
const crypto = require('crypto');
admin.initializeApp();

const db = admin.firestore();
const staleTokenErrors = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
]);

function requireCallableUser(context) {
  const uid = context.auth && context.auth.uid;
  if (!uid) throw new functions.https.HttpsError('unauthenticated', 'Sign in first.');
  return uid;
}

function isEnabledTwoFactorConfig(config) {
  return Boolean(config && (
    config.status === 'enabled' ||
    (config.status === 'locked' && config.enabledAt)
  ));
}

function base32Encode(bytes) {
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  let buffer = 0;
  let bits = 0;
  let output = '';
  for (const byte of bytes) {
    buffer = (buffer << 8) | byte;
    bits += 8;
    while (bits >= 5) {
      bits -= 5;
      output += alphabet[(buffer >> bits) & 31];
    }
  }
  if (bits > 0) output += alphabet[(buffer << (5 - bits)) & 31];
  return output;
}

function base32Decode(value) {
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  let buffer = 0;
  let bits = 0;
  const output = [];
  for (const char of String(value).toUpperCase().replace(/=|\s/g, '')) {
    const digit = alphabet.indexOf(char);
    if (digit < 0) throw new Error('Invalid authenticator secret.');
    buffer = (buffer << 5) | digit;
    bits += 5;
    if (bits >= 8) {
      bits -= 8;
      output.push((buffer >> bits) & 255);
    }
  }
  return Buffer.from(output);
}

function verifyTotp(secret, code, nowMs = Date.now()) {
  if (!/^\d{6}$/.test(String(code))) return false;
  const key = base32Decode(secret);
  const counter = Math.floor(nowMs / 30000);
  for (let drift = -1; drift <= 1; drift += 1) {
    if (counter + drift < 0) continue;
    const message = Buffer.alloc(8);
    message.writeBigUInt64BE(BigInt(counter + drift));
    const digest = crypto.createHmac('sha1', key).update(message).digest();
    const offset = digest[digest.length - 1] & 0x0f;
    const binary = ((digest[offset] & 0x7f) << 24) |
      ((digest[offset + 1] & 0xff) << 16) |
      ((digest[offset + 2] & 0xff) << 8) |
      (digest[offset + 3] & 0xff);
    const expected = String(binary % 1000000).padStart(6, '0');
    if (crypto.timingSafeEqual(Buffer.from(expected), Buffer.from(String(code)))) return true;
  }
  return false;
}

function hashBackupCode(code) {
  return crypto.createHash('sha256').update(String(code)).digest('hex');
}

function makeBackupCodes(count = 10) {
  return Array.from({ length: count }, () => crypto.randomBytes(8).toString('hex').toUpperCase());
}

async function createBackupCodes(uid, codes) {
  const batch = db.batch();
  for (const code of codes) {
    const ref = db.collection('two_factor_backup_codes').doc();
    batch.set(ref, {
      userId: uid,
      code: hashBackupCode(code),
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      isUsed: false,
    });
  }
  await batch.commit();
}

async function updateTwoFactorFailure(uid) {
  const doc = db.collection('two_factor_auth').doc(uid);
  await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(doc);
    if (!snapshot.exists) return;
    const attempts = (Number(snapshot.data().failedAttempts) || 0) + 1;
    const update = { failedAttempts: attempts };
    if (attempts >= 5) {
      update.status = 'locked';
      update.lockedUntil = admin.firestore.Timestamp.fromDate(new Date(Date.now() + 30 * 60 * 1000));
    }
    transaction.update(doc, update);
  });
}

exports.setupTwoFactor = functions.https.onCall(async (_data, context) => {
  const uid = requireCallableUser(context);
  const ref = db.collection('two_factor_auth').doc(uid);
  const existing = await ref.get();
  if (existing.exists && (
    existing.data().status === 'enabled' ||
    (existing.data().status === 'locked' && existing.data().enabledAt)
  )) {
    throw new functions.https.HttpsError('already-exists', 'Two-factor authentication is already enabled.');
  }
  const secretKey = base32Encode(crypto.randomBytes(20));
  const issuer = 'Postgram';
  const account = encodeURIComponent(`user:${uid}`);
  const qrCodeUrl = `otpauth://totp/${issuer}:${account}?secret=${secretKey}&issuer=${issuer}`;
  await ref.set({
    userId: uid,
    method: 'totp',
    status: 'settingUp',
    secretKey,
    setupKey: secretKey,
    qrCodeUrl,
    enabledAt: null,
    lastVerifiedAt: null,
    failedAttempts: 0,
    lockedUntil: null,
    deviceInfo: 'Authenticator app',
  });
  return { secretKey, setupKey: secretKey, qrCodeUrl };
});

exports.verifyTwoFactorSetup = functions.https.onCall(async (data, context) => {
  const uid = requireCallableUser(context);
  const ref = db.collection('two_factor_auth').doc(uid);
  const snapshot = await ref.get();
  const config = snapshot.data();
  if (!snapshot.exists || !config || config.status !== 'settingUp') {
    throw new functions.https.HttpsError('failed-precondition', 'Start authenticator setup first.');
  }
  if (config.lockedUntil && config.lockedUntil.toDate().getTime() > Date.now()) {
    throw new functions.https.HttpsError('resource-exhausted', 'Two-factor setup is locked. Try again later.');
  }
  if (!verifyTotp(config.secretKey, data && data.code)) {
    await updateTwoFactorFailure(uid);
    return { verified: false };
  }
  const backupCodes = makeBackupCodes();
  await createBackupCodes(uid, backupCodes);
  await ref.update({
    status: 'enabled',
    enabledAt: admin.firestore.FieldValue.serverTimestamp(),
    lastVerifiedAt: admin.firestore.FieldValue.serverTimestamp(),
    failedAttempts: 0,
    lockedUntil: null,
    backupCodes: backupCodes.length,
    remainingBackupCodes: backupCodes.length,
  });
  return { verified: true, backupCodes };
});

exports.verifyTwoFactor = functions.https.onCall(async (data, context) => {
  const uid = requireCallableUser(context);
  const ref = db.collection('two_factor_auth').doc(uid);
  const snapshot = await ref.get();
  const config = snapshot.data();
  if (!snapshot.exists || !isEnabledTwoFactorConfig(config)) {
    throw new functions.https.HttpsError('failed-precondition', 'Two-factor authentication is not enabled.');
  }
  if (config.lockedUntil && config.lockedUntil.toDate().getTime() > Date.now()) {
    throw new functions.https.HttpsError('resource-exhausted', 'Two-factor authentication is locked.');
  }
  const code = String((data && data.code) || '');
  let verified = verifyTotp(config.secretKey, code);
  let usedBackupCode = false;
  if (!verified && (/^[A-Fa-f0-9]{16}$/.test(code) || /^\d{8}$/.test(code))) {
    const matching = await db.collection('two_factor_backup_codes')
      .where('userId', '==', uid)
      .where('code', '==', hashBackupCode(code.toUpperCase()))
      .where('isUsed', '==', false)
      .limit(1)
      .get();
    if (!matching.empty) {
      const backupRef = matching.docs[0].ref;
      await db.runTransaction(async (transaction) => {
        const fresh = await transaction.get(backupRef);
        if (!fresh.exists || fresh.data().isUsed) return;
        transaction.update(backupRef, {
          isUsed: true,
          usedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        usedBackupCode = true;
        verified = true;
      });
    }
  }
  if (!verified) {
    await updateTwoFactorFailure(uid);
    return { verified: false };
  }
  const verificationUpdate = {
    lastVerifiedAt: admin.firestore.FieldValue.serverTimestamp(),
    failedAttempts: 0,
    lockedUntil: null,
    status: 'enabled',
  };
  if (usedBackupCode) {
    const remaining = await db.collection('two_factor_backup_codes')
      .where('userId', '==', uid)
      .where('isUsed', '==', false)
      .get();
    verificationUpdate.remainingBackupCodes = remaining.size;
  }
  await ref.update(verificationUpdate);
  return { verified: true };
});

exports.regenerateTwoFactorBackupCodes = functions.https.onCall(async (data, context) => {
  const uid = requireCallableUser(context);
  const ref = db.collection('two_factor_auth').doc(uid);
  const snapshot = await ref.get();
  const config = snapshot.data();
  if (!isEnabledTwoFactorConfig(config)) {
    throw new functions.https.HttpsError('failed-precondition', 'Two-factor authentication is not enabled.');
  }
  if (config.lockedUntil && config.lockedUntil.toDate().getTime() > Date.now()) {
    throw new functions.https.HttpsError('resource-exhausted', 'Two-factor authentication is locked.');
  }
  if (!verifyTotp(config.secretKey, data && data.code)) {
    await updateTwoFactorFailure(uid);
    return { verified: false };
  }
  const previous = await db.collection('two_factor_backup_codes').where('userId', '==', uid).get();
  const codes = makeBackupCodes();
  const batch = db.batch();
  previous.docs.forEach((doc) => batch.delete(doc.ref));
  for (const code of codes) {
    const codeRef = db.collection('two_factor_backup_codes').doc();
    batch.set(codeRef, {
      userId: uid,
      code: hashBackupCode(code),
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      isUsed: false,
    });
  }
  batch.update(ref, {
    backupCodes: codes.length,
    remainingBackupCodes: codes.length,
    status: 'enabled',
    failedAttempts: 0,
    lockedUntil: null,
    lastVerifiedAt: admin.firestore.FieldValue.serverTimestamp(),
  });
  await batch.commit();
  return { verified: true, backupCodes: codes };
});

// ============================================================================
// SMS VERIFICATION (Twilio integration - placeholder for actual provider)
// ============================================================================
exports.sendSmsVerificationCode = functions.https.onCall(async (data, context) => {
  const uid = requireCallableUser(context);
  const phoneNumber = String((data && data.phoneNumber) || '').trim();

  if (!/^\+?[1-9]\d{1,14}$/.test(phoneNumber)) {
    throw new functions.https.HttpsError('invalid-argument', 'Invalid phone number format.');
  }

  // TODO: Integrate with Twilio, Vonage, or other SMS provider
  // For now, generate and log the code (demo only)
  const code = crypto.randomInt(0, 1000000).toString().padStart(6, '0');

  // Store in Firestore with TTL
  const db = admin.firestore();
  const ref = db.collection('sms_verification_codes').doc(uid);
  await ref.set({
    codeHash: crypto.createHash('sha256').update(`${uid}:${code}`).digest('hex'),
    phoneNumber: phoneNumber,
    expiresAt: admin.firestore.Timestamp.fromDate(new Date(Date.now() + 10 * 60 * 1000)),
    attempts: 0,
  });

  functions.logger.info('SMS verification code generated', { uid, phoneNumber: phoneNumber.slice(-4) });
  return { sent: true, demoCode: code }; // demoCode only for testing - remove in production
});

// ============================================================================
// EMAIL VERIFICATION
// ============================================================================
exports.sendEmailVerificationCode = functions.https.onCall(async (data, context) => {
  const uid = requireCallableUser(context);
  const email = String((data && data.email) || '').trim();

  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    throw new functions.https.HttpsError('invalid-argument', 'Invalid email format.');
  }

  // Generate 6-digit code
  const code = crypto.randomInt(0, 1000000).toString().padStart(6, '0');

  // Store in Firestore with TTL
  const db = admin.firestore();
  const ref = db.collection('email_verification_codes').doc(uid);
  await ref.set({
    codeHash: crypto.createHash('sha256').update(`${uid}:${code}`).digest('hex'),
    email: email,
    expiresAt: admin.firestore.Timestamp.fromDate(new Date(Date.now() + 10 * 60 * 1000)),
    attempts: 0,
  });

  // Send via Firebase Trigger Email extension
  await db.collection('mail').add({
    to: email,
    message: {
      subject: `${code} is your Postgram verification code`,
      text: `Your Postgram verification code is ${code}. It expires in 10 minutes.`,
      html: `<p>Your Postgram verification code is <strong style="font-size:20px;letter-spacing:4px">${code}</strong>.</p><p>It expires in 10 minutes.</p>`,
    },
  });

  return { sent: true };
});

// ============================================================================
// PUSH VERIFICATION (FCM)
// ============================================================================
exports.sendPushVerification = functions.https.onCall(async (data, context) => {
  const uid = requireCallableUser(context);
  const deviceToken = String((data && data.deviceToken) || '').trim();

  if (!deviceToken) {
    throw new functions.https.HttpsError('invalid-argument', 'Device token required.');
  }

  const code = crypto.randomInt(0, 1000000).toString().padStart(6, '0');

  // Store in Firestore with TTL
  const db = admin.firestore();
  const ref = db.collection('push_verification_codes').doc(uid);
  await ref.set({
    codeHash: crypto.createHash('sha256').update(`${uid}:${code}`).digest('hex'),
    deviceToken: deviceToken,
    expiresAt: admin.firestore.Timestamp.fromDate(new Date(Date.now() + 10 * 60 * 1000)),
    attempts: 0,
  });

  // Send FCM push
  try {
    await admin.messaging().send({
      token: deviceToken,
      notification: {
        title: 'Postgram Verification Code',
        body: `Your verification code is ${code}. Expires in 10 minutes.`,
      },
      data: {
        type: '2fa_verification_code',
        code: code,
      },
    });
  } catch (error) {
    functions.logger.error('Failed to send push verification', { uid, error: error.message });
  }

  return { sent: true };
});

// ============================================================================
// DISABLE 2FA
// ============================================================================
exports.disableTwoFactor = functions.https.onCall(async (data, context) => {
  const uid = requireCallableUser(context);
  const ref = db.collection('two_factor_auth').doc(uid);
  const snapshot = await ref.get();
  const config = snapshot.data();
  if (!isEnabledTwoFactorConfig(config)) {
    throw new functions.https.HttpsError('failed-precondition', 'Two-factor authentication is not enabled.');
  }
  if (config.lockedUntil && config.lockedUntil.toDate().getTime() > Date.now()) {
    throw new functions.https.HttpsError('resource-exhausted', 'Two-factor authentication is locked.');
  }
  if (!verifyTotp(config.secretKey, data && data.code)) {
    await updateTwoFactorFailure(uid);
    return { disabled: false };
  }
  const backupCodes = await db.collection('two_factor_backup_codes').where('userId', '==', uid).get();
  const batch = db.batch();
  backupCodes.docs.forEach((doc) => batch.delete(doc.ref));
  batch.delete(ref);
  await batch.commit();
  return { disabled: true };
});

function stringValue(value) {
  return typeof value === 'string' ? value : '';
}

function messageBody(message) {
  const content = stringValue(message.content);
  if (content.trim()) return content;

  const attachmentLabels = {
    image: 'an image',
    video: 'a video',
    audio: 'a voice message',
    document: 'a document',
    location: 'a location',
  };
  return `Sent ${attachmentLabels[message.type] || 'an attachment'}`;
}

async function deleteStaleToken(uid, token) {
  const userRef = db.collection('users').doc(uid);
  await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(userRef);
    if (snapshot.exists && snapshot.data().fcmToken === token) {
      transaction.update(userRef, {
        fcmToken: admin.firestore.FieldValue.delete(),
      });
    }
  });
}

// Sends one FCM message, clearing the stored token when it has gone stale.
// Non-stale send failures are rethrown so the caller can retry/alert.
async function sendPushToToken(token, payload, recipientUid) {
  try {
    await admin.messaging().send({ token, ...payload });
  } catch (error) {
    const errorCode = error && typeof error.code === 'string' ? error.code : '';
    if (staleTokenErrors.has(errorCode)) {
      try {
        await deleteStaleToken(recipientUid, token);
      } catch (cleanupError) {
        functions.logger.error('Unable to remove stale FCM token', {
          recipientUid,
          errorCode: cleanupError && cleanupError.code,
        });
      }
      return;
    }
    throw error;
  }
}

// Reads the single-device FCM token registered for a user.
async function fcmTokenFor(uid) {
  const userDoc = await db.collection('users').doc(uid).get();
  return stringValue(userDoc.exists && userDoc.data().fcmToken);
}

function minuteOfDay(value) {
  if (typeof value !== 'string' || !/^([01]\d|2[0-3]):[0-5]\d$/.test(value)) {
    return null;
  }
  const [hour, minute] = value.split(':').map(Number);
  return hour * 60 + minute;
}

function isWithinQuietHours(preferences, now = new Date()) {
  const quiet = preferences && preferences.quietHours;
  if (!quiet || quiet.enabled !== true) return false;

  const from = minuteOfDay(quiet.from);
  const to = minuteOfDay(quiet.to);
  if (from === null || to === null || from === to) return false;

  const storedOffset = Number(preferences.timeZoneOffsetMinutes);
  const offset = Number.isFinite(storedOffset)
    ? Math.max(-840, Math.min(840, Math.trunc(storedOffset)))
    : 0;
  const localNow = new Date(now.getTime() + offset * 60 * 1000);
  const currentMinute = localNow.getUTCHours() * 60 + localNow.getUTCMinutes();

  return from < to
    ? currentMinute >= from && currentMinute < to
    : currentMinute >= from || currentMinute < to;
}

async function pushCategoryEnabled(uid, category) {
  const preference = await db.collection('users').doc(uid)
    .collection('preferences').doc('notification_preferences').get();
  if (!preference.exists) return true;
  const preferences = preference.data() || {};
  const push = preferences.push;
  if (push && push[category] === false) return false;
  return !isWithinQuietHours(preferences);
}

// Maps a stored social notification onto the Flutter client's routing
// contract (type/targetId/recipientUid). Returns null for event types that
// should not raise a push (self-actions, system, unknown).
function buildSocialPush(notification, notificationId) {
  const type = stringValue(notification.type);
  const targetUid = stringValue(notification.targetUid);
  const actorUid = stringValue(notification.actorUid);
  if (!targetUid || !actorUid || actorUid === targetUid) return null;

  const actorName = stringValue(notification.actorDisplayName).trim() ||
    stringValue(notification.actorUsername).trim() || 'Someone';
  const preview = stringValue(notification.previewText).trim();
  const postId = stringValue(notification.postId);
  const targetPath = stringValue(notification.targetPath);
  const base = {
    recipientUid: targetUid,
    senderUid: actorUid,
    senderDisplayName: actorName,
    senderPhotoUrl: stringValue(notification.actorPhotoUrl),
    notificationId,
    ...(targetPath ? { targetPath } : {}),
  };

  switch (type) {
    case 'follow':
      return {
        title: 'New follower',
        body: `${actorName} started following you.`,
        data: { ...base, type: 'follow', targetId: actorUid },
      };
    case 'like':
      if (!postId) return null;
      return {
        title: 'New like',
        body: `${actorName} liked your post.`,
        data: { ...base, type: 'like', targetId: postId },
      };
    case 'comment':
      if (!postId) return null;
      return {
        title: 'New comment',
        body: preview
          ? `${actorName} commented: ${preview}`
          : `${actorName} commented on your post.`,
        data: { ...base, type: 'comment', targetId: postId },
      };
    case 'repost':
      if (!postId) return null;
      return {
        title: 'New repost',
        body: `${actorName} reposted your post.`,
        data: { ...base, type: 'repost', targetId: postId },
      };
    case 'mention':
      return {
        title: 'New mention',
        body: preview
          ? `${actorName} mentioned you: ${preview}`
          : `${actorName} mentioned you.`,
        data: { ...base, type: 'mention', targetId: postId || actorUid },
      };
    case 'liveInvite':
      if (!postId) return null;
      return {
        title: 'Live invitation',
        body: `${actorName} invited you to join a live broadcast.`,
        data: { ...base, type: 'liveInvite', targetId: postId },
      };
    case 'live':
      if (!postId) return null;
      return {
        title: 'Live now',
        body: `${actorName} is live now — tap to join the stream.`,
        data: { ...base, type: 'live', targetId: postId },
      };
    case 'call':
      if (!postId) return null;
      return {
        title: 'Missed call',
        body: preview
          ? `${actorName} ${preview}.`
          : `${actorName} called you.`,
        data: { ...base, type: 'call', targetId: postId },
      };
    case 'system':
      // Client-side fan-out notifications (new post/reel for followers, shop
      // and market order events). Push only when a safe in-app route exists.
      if (!preview || !targetPath.startsWith('/')) return null;
      return {
        title: actorName,
        body: preview,
        data: { ...base, type: 'system', targetId: postId },
      };
    default:
      return null;
  }
}

// Trigger FCM Push Notifications on incoming chat messages.
// Push data matches the Flutter client's type/targetId routing contract.
exports.onNewChatMessage = functions.firestore
  .document('conversations/{conversationId}/messages/{messageId}')
  .onCreate(async (snapshot, context) => {
    const message = snapshot.data();
    const conversationId = context.params.conversationId;
    const senderUid = stringValue(message && message.senderUid);
    if (!senderUid) return;

    const convDoc = await db.collection('conversations').doc(conversationId).get();
    if (!convDoc.exists) return;

    const participants = Array.isArray(convDoc.data().participants)
      ? convDoc.data().participants
      : [];
    const recipientUids = [...new Set(participants.filter(
      (uid) => typeof uid === 'string' && uid && uid !== senderUid,
    ))];
    const senderName = stringValue(message.senderDisplayName).trim() || 'User';

    for (const recipientUid of recipientUids) {
      if (!(await pushCategoryEnabled(recipientUid, 'Direct Messages'))) continue;
      const fcmToken = await fcmTokenFor(recipientUid);
      if (!fcmToken) continue;

      await sendPushToToken(fcmToken, {
        notification: {
          title: `Message from ${senderName}`,
          body: messageBody(message),
        },
        android: {
          notification: { sound: 'default' },
        },
        apns: {
          payload: { aps: { sound: 'default' } },
        },
        webpush: {
          notification: { silent: false },
        },
        data: {
          type: 'message',
          targetId: conversationId,
          messageId: context.params.messageId,
          senderUid,
          senderDisplayName: senderName,
          senderPhotoUrl: stringValue(message.senderPhotoUrl),
          recipientUid,
        },
      }, recipientUid);
    }
  });

// Trigger FCM push when a call is started, so the callee's device rings even
// with the app closed. Data matches the client's `incoming_call` contract
// (/call/:callId with callerUid/callerName/isVideo/isIncoming extras).
exports.onIncomingCall = functions.firestore
  .document('calls/{callId}')
  .onCreate(async (snapshot, context) => {
    const call = snapshot.data() || {};
    const callerUid = stringValue(call.callerUid);
    if (!callerUid) return;

    const isGroup = call.isGroupCall === true;
    const calleeUid = stringValue(call.calleeUid);
    const recipients = new Set(
      isGroup
        ? (Array.isArray(call.participantUids) ? call.participantUids : [])
            .filter((uid) => typeof uid === 'string' && uid && uid !== callerUid)
        : [calleeUid].filter((uid) => uid && uid !== callerUid),
    );
    if (recipients.size === 0) return;

    const callerName = stringValue(call.callerName).trim() || 'Someone';
    const isVideo = call.type === 'video' || call.type === true;
    const callId = context.params.callId;

    for (const recipientUid of recipients) {
      if (!(await pushCategoryEnabled(recipientUid, 'Calls'))) continue;
      const fcmToken = await fcmTokenFor(recipientUid);
      if (!fcmToken) continue;

      await sendPushToToken(fcmToken, {
        notification: {
          title: `${callerName} is calling`,
          body: isVideo ? 'Incoming video call' : 'Incoming voice call',
        },
        android: {
          notification: { sound: 'default', priority: 'high' },
          priority: 'high',
        },
        apns: {
          payload: { aps: { sound: 'default' } },
        },
        data: {
          type: 'incoming_call',
          targetId: callId,
          callerUid,
          callerName,
          callerPhotoUrl: stringValue(call.callerPhoto),
          isVideo: String(isVideo),
          // Only a direct callee gets the auto-accept incoming screen; group
          // members join passively.
          isIncoming: String(recipientUid === calleeUid),
          recipientUid,
        },
      }, recipientUid);
    }
  });

// Trigger FCM push for social notifications (follow / like / comment /
// repost / mention) written by the Flutter client into `notifications`.
// The in-app list already streams this collection; this adds the push alert
// so the device is notified without opening the app.
exports.onNotificationCreated = functions.firestore
  .document('notifications/{notificationId}')
  .onCreate(async (snapshot) => {
    const notification = snapshot.data() || {};
    const push = buildSocialPush(notification, snapshot.id);
    if (!push) return;

    const mutedSender = await db
      .collection('users')
      .doc(push.data.recipientUid)
      .collection('muted_notification_senders')
      .doc(push.data.senderUid)
      .get();
    if (mutedSender.exists) return;

    const categoryByType = {
      follow: 'New Followers',
      like: 'Likes',
      comment: 'Comments',
      repost: 'Reposts',
      mention: 'Mentions',
      liveInvite: 'Live Streams',
      live: 'Live Streams',
      call: 'Calls',
    };
    let category = categoryByType[push.data.type];
    if (push.data.type === 'system') {
      const path = stringValue(push.data.targetPath);
      if (path.startsWith('/messaging')) category = 'Direct Messages';
      else if (path.startsWith('/calls')) category = 'Calls';
    }
    if (category && !(await pushCategoryEnabled(push.data.recipientUid, category))) return;

    const fcmToken = await fcmTokenFor(push.data.recipientUid);
    if (!fcmToken) return;

    await sendPushToToken(fcmToken, {
      notification: { title: push.title, body: push.body },
      data: push.data,
    }, push.data.recipientUid);
  });

// Cleanup Expired Stories (Runs periodically)
exports.cleanupExpiredStories = functions.pubsub
  .schedule('every 2 hours')
  .onRun(async (context) => {
    const nowISO = new Date().toISOString();
    const db = admin.firestore();
    let archivedCount = 0;
    while (true) {
      const expiredSnap = await db
        .collection('stories')
        .where('expiresAt', '<=', nowISO)
        .orderBy('expiresAt')
        .limit(400)
        .get();
      if (expiredSnap.empty) break;

      const batch = db.batch();
      expiredSnap.docs.forEach((doc) => {
        const data = doc.data();
        // Honour the author's "save to archive" preference: archive when true
        // (or unset, for backward compatibility), otherwise just delete.
        if (data.saveToArchive !== false) {
          batch.set(
            db.collection('story_archive').doc(doc.id),
            {
              ...data,
              saveToArchive: true,
              archivedAt: admin.firestore.FieldValue.serverTimestamp(),
            },
            { merge: true }
          );
        }
        batch.delete(doc.ref);
      });
      await batch.commit();
      archivedCount += expiredSnap.size;
    }
    console.log(`Archived ${archivedCount} expired stories.`);
  });

// Scheduled Posts Publisher (runs every minute).
// Mirrors the client-side publishDueScheduledPosts so scheduled posts are
// published even when the user's app is closed. The Admin SDK bypasses
// Firestore rules. Entries are claimed (status: 'publishing') atomically so
// the client timer can never double-publish the same entry; a claim older
// than 10 minutes is treated as stale and retried.
exports.publishDueScheduledPosts = functions.pubsub
  .schedule('every 1 minutes')
  .onRun(async (context) => {
    const db = admin.firestore();
    const now = new Date();
    const dueSnap = await db
      .collection('scheduled_posts')
      .where('scheduledFor', '<=', now.toISOString())
      .limit(200)
      .get();
    if (dueSnap.empty) return;

    const STALE_CLAIM_MS = 10 * 60 * 1000;
    let published = 0;
    for (const doc of dueSnap.docs) {
      const data = doc.data();

      // Claim the entry atomically so the client timer cannot double-publish.
      const claimed = await db.runTransaction(async (tx) => {
        const fresh = await tx.get(doc.ref);
        if (!fresh.exists) return false;
        const freshData = fresh.data();
        const status = freshData.status || 'pending';
        if (status === 'archived') return false;
        if (status === 'publishing') {
          const claimedFor = Date.parse(freshData.claimedAt || '') || 0;
          if (now.getTime() - claimedFor < STALE_CLAIM_MS) return false;
        }
        tx.update(doc.ref, {
          status: 'publishing',
          claimedAt: now.toISOString(),
        });
        return true;
      });
      if (!claimed) continue;

      const payload = data.payload || {};
      const mediaUrls = Array.isArray(payload.mediaUrls) ? payload.mediaUrls : [];
      const videoUrl = typeof payload.videoUrl === 'string' ? payload.videoUrl : null;
      const content = typeof payload.content === 'string' ? payload.content.trim() : '';
      if (!content && mediaUrls.length === 0 && !videoUrl) {
        await doc.ref.delete();
        continue;
      }

      const hashtags = Array.isArray(payload.hashtags) ? payload.hashtags : [];
      const mentions = Array.isArray(payload.mentions) ? payload.mentions : [];

      // Poll document is created first so the post can point at it.
      let pollId = null;
      let pollOptions = null;
      let pollQuestion = null;
      const pollDraft =
        payload.poll && typeof payload.poll.question === 'string'
          ? payload.poll
          : null;
      if (pollDraft) {
        const cleaned = (Array.isArray(pollDraft.options) ? pollDraft.options : [])
          .map((option) => String(option).trim())
          .filter((option) => option.length > 0);
        if (pollDraft.question.trim() && cleaned.length >= 2) {
          const pollRef = db.collection('polls').doc();
          pollId = pollRef.id;
          pollQuestion = pollDraft.question.trim();
          pollOptions = cleaned.map((text, i) => ({ id: 'option_' + i, text }));
          const durationHours = Number(pollDraft.durationHours) || 24;
          await pollRef.set({
            userId: data.ownerUid,
            username: data.ownerDisplayName || '',
            userAvatar: data.ownerPhotoUrl || null,
            question: pollQuestion,
            options: cleaned.map((text, i) => ({
              id: 'option_' + i,
              text,
              emoji: null,
              voteCount: 0,
            })),
            durationHours,
            durationMinutes: durationHours * 60,
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
            endsAt: new Date(Date.now() + durationHours * 3600 * 1000),
            totalVotes: 0,
            visibility: (pollDraft.visibility || 'public') === 'private' ? 'private' : 'public',
            voters: {},
          });
        }
      }

      const postRef = db.collection('posts').doc();
      const isoNow = now.toISOString();
      const batch = db.batch();
      batch.set(postRef, {
        id: postRef.id,
        authorUid: data.ownerUid,
        authorUsername: data.ownerUsername || '',
        authorDisplayName: data.ownerDisplayName || '',
        authorPhotoUrl: data.ownerPhotoUrl || null,
        authorIsVerified: false,
        content,
        spoilerText: payload.spoilerText || null,
        isSensitive: Boolean(payload.isSensitive),
        mediaUrls,
        videoUrl,
        pollOptions,
        pollId,
        pollQuestion,
        hashtags,
        mentions,
        taggedUserIds: Array.isArray(payload.taggedUserIds) ? payload.taggedUserIds : null,
        taggedUsernames: null,
        location: payload.location || null,
        isDraft: false,
        scheduledFor: data.scheduledFor || null,
        audience: payload.audience || 'public',
        originalPostId: null,
        groupId: null,
        likesCount: 0,
        commentsCount: 0,
        repostsCount: 0,
        viewsCount: 0,
        saveCount: 0,
        isPinned: false,
        likedByUids: [],
        repostedByUids: [],
        createdAt: isoNow,
        updatedAt: isoNow,
        publishedByScheduler: true,
      });
      batch.set(
        db.collection('users').doc(data.ownerUid),
        {
          postsCount: admin.firestore.FieldValue.increment(1),
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );
      if (pollId) {
        batch.set(
          db.collection('polls').doc(pollId),
          { postId: postRef.id },
          { merge: true }
        );
      }
      batch.delete(doc.ref);
      await batch.commit();
      published++;

      // Hashtag counters (mirrors the client's _syncHashtagCounters).
      for (const hashtag of hashtags) {
        const normalized = String(hashtag).trim().toLowerCase();
        if (!normalized) continue;
        await db.collection('hashtags').doc(normalized).set(
          {
            name: normalized,
            postCount: admin.firestore.FieldValue.increment(1),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          },
          { merge: true }
        );
      }
    }
    if (published > 0) {
      console.log(`Scheduler published ${published} scheduled posts.`);
    }
  });

// Email verification OTP (see emailVerification.js)
Object.assign(exports, require('./emailVerification'));

// Live streaming trusted gift & viewer presence functions (see liveStreaming.js)
Object.assign(exports, require('./liveStreaming'));
