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
import { VideoManager } from './video/video_manager.js';

dotenv.config();
admin.initializeApp();

/**
 * Local development fallback: without a service-account key firebase-admin
 * cannot verify ID tokens, so a Firebase web API key can verify them through
 * the Identity Toolkit REST API instead. Never set DEV_AUTH_API_KEY in
 * production; the admin SDK path is used whenever it is absent.
 */
const devAuthApiKey = process.env.DEV_AUTH_API_KEY?.trim();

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

const app = express();
app.use(cors());
app.use(express.json());

app.get('/health', (_req, res) => res.json({ status: 'ok', service: 'Postgram signaling' }));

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

const server = http.createServer(app);
const io = new Server(server, { cors: { origin: process.env.CORS_ORIGIN || '*' }, maxHttpBufferSize: 128 * 1024 });

const sfu = new MediasoupSFUServer();
sfu.initialize().catch(err => console.error('SFU Init failed:', err));

const signaling = new CallSignalingManager(io);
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

server.listen(port, () => console.log(`Postgram signaling listening on ${port}`));
