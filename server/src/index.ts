import express from 'express';
import http from 'http';
import { Server } from 'socket.io';
import cors from 'cors';
import dotenv from 'dotenv';
import admin from 'firebase-admin';
import { CallSignalingManager } from './signaling/call_signaling.js';
import { MediasoupSFUServer } from './sfu/mediasoup_server.js';
import { GroupCallSignalingManager } from './sfu/group_call_signaling.js';
import { LiveStreamingSignalingManager } from './sfu/live_streaming_signaling.js';
import { LiveP2PSignalingManager } from './sfu/live_p2p_signaling.js';
import { TurnAuthManager } from './turn/turn_auth.js';
import { VideoManager } from './video/video_manager.js';

dotenv.config();
admin.initializeApp();

const isProduction = process.env.NODE_ENV === 'production';

/**
 * Local development fallback: without a service-account key firebase-admin
 * cannot verify ID tokens, so a Firebase web API key can verify them through
 * the Identity Toolkit REST API instead. Never set DEV_AUTH_API_KEY in
 * production; the admin SDK path is used whenever it is absent.
 */
const devAuthApiKey = process.env.DEV_AUTH_API_KEY?.trim();
if (isProduction && devAuthApiKey) {
  throw new Error('DEV_AUTH_API_KEY must not be set when NODE_ENV=production.');
}

async function verifyFirebaseToken(token: string): Promise<string> {
  if (devAuthApiKey) {
    const response = await fetch(
      `https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=${devAuthApiKey}`,
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ idToken: token }),
      },
    );
    const data = (await response.json().catch(() => null)) as
      | { users?: Array<{ localId?: unknown }> }
      | null;
    const uid = data?.users?.[0]?.localId;
    if (!response.ok || typeof uid !== 'string' || uid.length === 0) {
      throw new Error('Invalid authentication token');
    }
    return uid;
  }
  const decoded = await admin.auth().verifyIdToken(token, true);
  return decoded.uid;
}

if (devAuthApiKey) {
  console.warn('DEV_AUTH_API_KEY is set: verifying tokens via Identity Toolkit (development only)');
}

const rawCorsOrigins = process.env.CORS_ORIGIN?.trim() || '';
const allowedOrigins = rawCorsOrigins
  ? rawCorsOrigins.split(',').map((origin) => origin.trim()).filter(Boolean)
  : [];

if (isProduction && allowedOrigins.length === 0) {
  console.warn('CORS_ORIGIN is not set in production; cross-origin HTTP requests will be restricted.');
}

let turnAuthManager: TurnAuthManager | null = null;
try {
  if (process.env.TURN_SECRET?.trim() && process.env.TURN_HOST?.trim()) {
    turnAuthManager = new TurnAuthManager();
  } else {
    console.warn('TURN_SECRET/TURN_HOST not configured; /api/turn/credentials will return 503.');
  }
} catch (error) {
  console.error('TURN auth configuration invalid:', error instanceof Error ? error.message : 'Unknown error');
}

const httpRateBuckets = new Map<string, { count: number; resetAt: number }>();
function rateLimitHttp(maxRequests: number, windowMs: number): express.RequestHandler {
  return (req, res, next) => {
    const key = `${req.path}:${req.ip || req.socket.remoteAddress || 'unknown'}`;
    const now = Date.now();
    const bucket = httpRateBuckets.get(key);
    if (!bucket || now > bucket.resetAt) {
      httpRateBuckets.set(key, { count: 1, resetAt: now + windowMs });
      return next();
    }
    if (++bucket.count > maxRequests) {
      return res.status(429).json({ error: 'Too many requests' });
    }
    return next();
  };
}

const rateBucketCleanupTimer = setInterval(() => {
  const now = Date.now();
  for (const [key, bucket] of httpRateBuckets.entries()) {
    if (now > bucket.resetAt) httpRateBuckets.delete(key);
  }
}, 60_000);
rateBucketCleanupTimer.unref();

const app = express();
app.disable('x-powered-by');
app.use(
  cors({
    origin: allowedOrigins.length > 0 ? allowedOrigins : isProduction ? false : true,
  }),
);
app.use(express.json({ limit: '128kb' }));

app.get('/health', (_req, res) =>
  res.json({
    status: 'ok',
    service: 'Postgram signaling',
    uptimeSeconds: Math.floor(process.uptime()),
  }),
);

app.get('/ready', (_req, res) => {
  const sfuReady = sfu.isReady();
  const turnConfigured = turnAuthManager !== null;
  res.status(200).json({
    status: 'ready',
    sfuReady,
    turnConfigured,
    authMode: devAuthApiKey ? 'dev_identity_toolkit' : 'firebase_admin',
  });
});

app.get('/api/turn/credentials', rateLimitHttp(30, 60_000), async (req, res) => {
  try {
    const authHeader = req.headers.authorization;
    if (!authHeader?.startsWith('Bearer ')) {
      return res.status(401).json({ error: 'Unauthorized' });
    }
    if (!turnAuthManager) {
      return res.status(503).json({ error: 'TURN credentials service is not configured.' });
    }
    const uid = await verifyFirebaseToken(authHeader.slice(7));
    const ttlSeconds = Number(process.env.TURN_TTL_SECONDS || 3600);
    const creds = turnAuthManager.generateCredentials(uid, ttlSeconds);
    res.setHeader('Cache-Control', 'no-store');
    return res.json(creds);
  } catch {
    return res.status(401).json({ error: 'Unauthorized' });
  }
});

app.post('/api/reels/upload-url', async (req, res) => {
  try {
    const authHeader = req.headers.authorization;
    if (!authHeader?.startsWith('Bearer ')) {
      return res.status(401).json({ error: 'Unauthorized' });
    }
    const token = authHeader.split(' ')[1];
    await verifyFirebaseToken(token);

    const result = await VideoManager.getUploadUrl(req.body.duration || 60);
    res.json(result);
  } catch (error: any) {
    res.status(500).json({ error: error.message });
  }
});

// ============================================================================
// LIVE GO-LIVE PUSH (FCM fan-out to the host's followers)
// ============================================================================
// The Flutter client writes the in-app notification documents itself (works on
// the free plan); this endpoint adds the FCM push so followers are alerted even
// when the app is closed. Requires firebase-admin messaging + Firestore, which
// this signaling server already initializes.
const STALE_FCM_ERRORS = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
]);

app.post('/api/live/notify', async (req, res) => {
  try {
    const authHeader = req.headers.authorization;
    if (!authHeader?.startsWith('Bearer ')) {
      return res.status(401).json({ error: 'Unauthorized' });
    }
    const uid = await verifyFirebaseToken(authHeader.slice(7));

    const streamId = String(req.body?.streamId || '').trim();
    if (!streamId) return res.status(400).json({ error: 'streamId required' });

    const db = admin.firestore();
    const userCol = db.collection('users');

    const hostSnap = await userCol.doc(uid).get();
    const host = hostSnap.data() || {};
    const hostName = String(
      host.displayName || host.username || 'Someone',
    ).trim() || 'Someone';

    const followers = await userCol
      .doc(uid)
      .collection('followers')
      .limit(500)
      .get();
    if (followers.empty) return res.json({ sent: 0, failed: 0, skipped: 0 });

    // Resolve each follower's token + whether they should receive a live push
    // (not muted by them, "Live Streams" preference not disabled).
    const checks = await Promise.all(
      followers.docs.map(async (doc) => {
        const followerUid = doc.id;
        if (!followerUid || followerUid === uid) return null;
        const [userDoc, mutedDoc, prefDoc] = await Promise.all([
          userCol.doc(followerUid).get(),
          userCol
            .doc(followerUid)
            .collection('muted_notification_senders')
            .doc(uid)
            .get(),
          userCol
            .doc(followerUid)
            .collection('preferences')
            .doc('notification_preferences')
            .get(),
        ]);
        const token = String(userDoc.data()?.fcmToken || '');
        if (!token) return null;
        if (mutedDoc.exists) return null;
        const push = prefDoc.data()?.push;
        if (push && push['Live Streams'] === false) return null;
        return { followerUid, token };
      }),
    );
    const targets = checks.filter(Boolean) as { followerUid: string; token: string }[];
    if (targets.length === 0) {
      return res.json({
        sent: 0,
        failed: 0,
        skipped: followers.size,
      });
    }

    const response = await admin.messaging().sendEachForMulticast({
      tokens: targets.map((t) => t.token),
      notification: {
        title: 'Live now',
        body: `${hostName} is live now — tap to join the stream.`,
      },
      data: { type: 'live', targetId: streamId, senderUid: uid },
      android: { notification: { sound: 'default' } },
      apns: { payload: { aps: { sound: 'default' } } },
    });

    // Clear stale tokens so we stop pushing to uninstalled devices.
    const staleRemovals = response.responses
      .map((r, i) =>
        !r.success && r.error && STALE_FCM_ERRORS.has(String(r.error.code))
          ? targets[i].followerUid
          : null,
      )
      .filter(Boolean) as string[];
    await Promise.all(
      staleRemovals.map((followerUid) =>
        userCol.doc(followerUid).update({
          fcmToken: admin.firestore.FieldValue.delete(),
        }).catch(() => {}),
      ),
    );

    return res.json({
      sent: response.successCount,
      failed: response.failureCount,
      skipped: followers.size - targets.length,
    });
  } catch (error: any) {
    res.status(500).json({ error: error.message });
  }
});

const server = http.createServer(app);
const io = new Server(server, {
  cors: {
    origin: allowedOrigins.length > 0 ? allowedOrigins : isProduction ? false : '*',
  },
  maxHttpBufferSize: 128 * 1024,
  pingInterval: 25_000,
  pingTimeout: 20_000,
});

const sfu = new MediasoupSFUServer();
sfu.initialize().catch(err => console.error('SFU Init failed:', err));

const signaling = new CallSignalingManager(io, async ({ callId, callerUid, receiverUid }) => {
  const db = admin.firestore();
  const [callDoc, receiverBlockDoc, callerBlockDoc] = await Promise.all([
    db.collection('calls').doc(callId).get(),
    db.collection('users').doc(receiverUid).collection('blocked_callers').doc(callerUid).get(),
    db.collection('users').doc(callerUid).collection('blocked_callers').doc(receiverUid).get(),
  ]);
  if (receiverBlockDoc.exists || callerBlockDoc.exists) {
    return false;
  }
  if (!callDoc.exists) {
    return false;
  }
  const data = callDoc.data();
  const participants = data?.participantUids;
  return (
    data?.callerUid === callerUid &&
    data?.status === 'ongoing' &&
    Array.isArray(participants) &&
    participants.includes(callerUid) &&
    participants.includes(receiverUid)
  );
});
const groupSignaling = new GroupCallSignalingManager(io, sfu);
const liveStreamingSignaling = new LiveStreamingSignalingManager(io, sfu);
const liveP2PSignaling = new LiveP2PSignalingManager(io);

io.use(async (socket, next) => {
  const token: unknown = socket.handshake.auth.token;
  if (typeof token !== 'string' || !token) return next(new Error('Authentication required'));
  try {
    socket.data.uid = await verifyFirebaseToken(token);
    next();
  } catch {
    next(new Error('Invalid authentication token'));
  }
});
io.on('connection', socket => {
  let count = 0;
  let resetAt = Date.now() + 10000;
  socket.use(([_event], next) => {
    if (Date.now() > resetAt) { count = 0; resetAt = Date.now() + 10000; }
    if (++count > 200) return next(new Error('Rate limit exceeded'));
    next();
  });
  const uid = socket.data.uid as string;
  signaling.registerSocket(socket, uid);
  groupSignaling.registerHandlers(socket, uid);
  liveStreamingSignaling.registerHandlers(socket, uid);
  liveP2PSignaling.registerSocket(socket, uid);
});
const port = Number(process.env.PORT || 3000);

async function cleanupExpiredChatData() {
  const db = admin.firestore();
  const now = admin.firestore.Timestamp.now();
  const messages = await db.collectionGroup('messages')
    .where('expiresAt', '<=', now)
    .limit(100)
    .get();
  const voiceNotes = await db.collection('voice_notes')
    .where('expiresAt', '<=', now)
    .limit(100)
    .get();
  const disappearingRecords = await db.collection('disappearing_messages')
    .where('disappearsAt', '<=', now)
    .limit(100)
    .get();

  const batch = db.batch();
  const voiceNoteIds = new Set<string>();
  for (const doc of messages.docs) {
    const data = doc.data();
    batch.delete(doc.ref);
    if (typeof data.voiceNoteId === 'string' && data.voiceNoteId) {
      voiceNoteIds.add(data.voiceNoteId);
    }
  }
  for (const doc of voiceNotes.docs) {
    const data = doc.data();
    batch.delete(doc.ref);
    if (typeof data.messageId === 'string' && typeof data.conversationId === 'string') {
      batch.delete(db.collection('conversations').doc(data.conversationId)
        .collection('messages').doc(data.messageId));
    }
  }
  for (const id of voiceNoteIds) batch.delete(db.collection('voice_notes').doc(id));
  for (const doc of disappearingRecords.docs) {
    const data = doc.data();
    batch.delete(doc.ref);
    if (typeof data.messageId === 'string' && typeof data.conversationId === 'string') {
      const messageRef = db.collection('conversations').doc(data.conversationId)
        .collection('messages').doc(data.messageId);
      const message = await messageRef.get();
      if (message.exists) {
        const messageData = message.data() ?? {};
        batch.delete(messageRef);
        if (typeof messageData.voiceNoteId === 'string' && messageData.voiceNoteId) {
          batch.delete(db.collection('voice_notes').doc(messageData.voiceNoteId));
        }
      }
    }
  }
  if (messages.size || voiceNotes.size || disappearingRecords.size) {
    await batch.commit();
  }
}

const expiryCleanupTimer = setInterval(() => {
  void cleanupExpiredChatData().catch(error => {
    console.error('Expired chat cleanup failed:', error);
  });
}, 60_000);
expiryCleanupTimer.unref();
void cleanupExpiredChatData().catch(error => {
  console.error('Initial expired chat cleanup failed:', error);
});

server.listen(port, () => {
  console.log(
    JSON.stringify({
      event: 'server_started',
      port,
      env: process.env.NODE_ENV || 'development',
      turnConfigured: turnAuthManager !== null,
      timestamp: new Date().toISOString(),
    }),
  );
});

let shuttingDown = false;
async function gracefulShutdown(signal: string): Promise<void> {
  if (shuttingDown) return;
  shuttingDown = true;
  console.log(JSON.stringify({ event: 'server_shutdown_start', signal, timestamp: new Date().toISOString() }));
  clearInterval(expiryCleanupTimer);
  clearInterval(rateBucketCleanupTimer);
  signaling.shutdown();

  const forceExit = setTimeout(() => {
    console.error(JSON.stringify({ event: 'server_shutdown_forced', timestamp: new Date().toISOString() }));
    process.exit(1);
  }, 10_000);
  forceExit.unref();

  try {
    await new Promise<void>((resolve) => io.close(() => resolve()));
    await sfu.close();
    await new Promise<void>((resolve) => server.close(() => resolve()));
    clearTimeout(forceExit);
    console.log(JSON.stringify({ event: 'server_shutdown_complete', timestamp: new Date().toISOString() }));
    process.exit(0);
  } catch (error) {
    console.error(JSON.stringify({
      event: 'server_shutdown_error',
      error: error instanceof Error ? error.message : 'Unknown error',
      timestamp: new Date().toISOString(),
    }));
    process.exit(1);
  }
}

process.on('SIGTERM', () => { void gracefulShutdown('SIGTERM'); });
process.on('SIGINT', () => { void gracefulShutdown('SIGINT'); });
