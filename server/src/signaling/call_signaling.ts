import { Server, Socket } from 'socket.io';

type State = 'ringing' | 'connecting' | 'connected';
interface Session {
  id: string;
  caller: string;
  receiver: string;
  callerSocket: string;
  receiverSocket: string;
  receiverSockets: Set<string>;
  state: State;
  timer: NodeJS.Timeout;
  offerSent: boolean;
}

const CALL_ID_PATTERN = /^[a-zA-Z0-9_-]{1,128}$/;
const MAX_SDP_LENGTH = 100_000;
const MAX_ICE_LENGTH = 4_096;
const RING_TIMEOUT_MS = 60_000;
const CONNECT_TIMEOUT_MS = 30_000;

export type CallAuthorizer = (params: {
  callId: string;
  callerUid: string;
  receiverUid: string;
}) => Promise<boolean>;

function sanitizeSdp(
  value: unknown,
  expectedType: 'offer' | 'answer',
): { type: 'offer' | 'answer'; sdp: string } | null {
  if (!value || typeof value !== 'object') return null;
  const sdp = value as { type?: unknown; sdp?: unknown };
  if (
    sdp.type !== expectedType ||
    typeof sdp.sdp !== 'string' ||
    sdp.sdp.length === 0 ||
    sdp.sdp.length > MAX_SDP_LENGTH
  ) {
    return null;
  }
  return { type: expectedType, sdp: sdp.sdp };
}

function sanitizeIce(
  value: unknown,
): { candidate: string; sdpMid?: string; sdpMLineIndex?: number } | null {
  if (!value || typeof value !== 'object') return null;
  const ice = value as {
    candidate?: unknown;
    sdpMid?: unknown;
    sdpMLineIndex?: unknown;
  };
  if (
    typeof ice.candidate !== 'string' ||
    ice.candidate.length === 0 ||
    ice.candidate.length > MAX_ICE_LENGTH
  ) {
    return null;
  }
  const clean: { candidate: string; sdpMid?: string; sdpMLineIndex?: number } = {
    candidate: ice.candidate,
  };
  if (typeof ice.sdpMid === 'string' && ice.sdpMid.length <= 64) {
    clean.sdpMid = ice.sdpMid;
  }
  if (
    typeof ice.sdpMLineIndex === 'number' &&
    Number.isInteger(ice.sdpMLineIndex) &&
    ice.sdpMLineIndex >= 0 &&
    ice.sdpMLineIndex <= 32
  ) {
    clean.sdpMLineIndex = ice.sdpMLineIndex;
  }
  return clean;
}

/** Application-owned, authenticated one-to-one signaling; media never passes here. */
export class CallSignalingManager {
  private readonly sockets = new Map<string, Set<string>>();
  private readonly calls = new Map<string, Session>();

  constructor(
    private readonly io: Server,
    private readonly authorizeCall?: CallAuthorizer,
  ) {}

  registerSocket(socket: Socket, uid: string): void {
    const ids = this.sockets.get(uid) ?? new Set<string>();
    ids.add(socket.id);
    this.sockets.set(uid, ids);
    const other = (s: Session) => socket.id === s.callerSocket ? s.receiverSocket : s.callerSocket;
    const member = (id: unknown): Session | undefined => {
      if (typeof id !== 'string') return undefined;
      const s = this.calls.get(id);
      if (!s) return undefined;
      if (socket.id === s.callerSocket) return s;
      if (s.state === 'ringing' && s.receiverSockets.has(socket.id)) return s;
      if (socket.id === s.receiverSocket) return s;
      return undefined;
    };
    const finish = (s: Session, event: string, reason?: string) => {
      clearTimeout(s.timer);
      this.calls.delete(s.id);
      const targets = new Set<string>([s.callerSocket, s.receiverSocket, ...s.receiverSockets]);
      for (const targetSocket of targets) {
        if (targetSocket) {
          this.io.to(targetSocket).emit(event, { callId: s.id, reason });
        }
      }
    };
    socket.on('call:initiate', async (data: unknown) => {
      if (!data || typeof data !== 'object') return;
      const { callId, receiverUid, isVideo } = data as Record<string, unknown>;
      if (typeof callId !== 'string' || !CALL_ID_PATTERN.test(callId) ||
          typeof receiverUid !== 'string' || !receiverUid || receiverUid === uid || typeof isVideo !== 'boolean') {
        socket.emit('call:failed', { callId, reason: 'Invalid call request' }); return;
      }
      if (this.calls.has(callId) || [...this.calls.values()].some(s =>
        [s.caller, s.receiver].includes(uid) || [s.caller, s.receiver].includes(receiverUid))) {
        socket.emit('call:busy', { callId }); return;
      }
      if (this.authorizeCall) {
        try {
          const allowed = await this.authorizeCall({ callId, callerUid: uid, receiverUid });
          if (!allowed) {
            socket.emit('call:failed', { callId, reason: 'Call not authorized' });
            return;
          }
        } catch {
          socket.emit('call:failed', { callId, reason: 'Call authorization failed' });
          return;
        }
      }
      // Re-check busy/duplicate after async authorization.
      if (this.calls.has(callId) || [...this.calls.values()].some(s =>
        [s.caller, s.receiver].includes(uid) || [s.caller, s.receiver].includes(receiverUid))) {
        socket.emit('call:busy', { callId }); return;
      }
      const receiverSocketSet = this.sockets.get(receiverUid);
      if (!receiverSocketSet || receiverSocketSet.size === 0) {
        socket.emit('call:failed', { callId, reason: 'User is offline' }); return;
      }
      const receiverSockets = new Set<string>(receiverSocketSet);
      const firstReceiverSocket = receiverSockets.values().next().value as string;
      const timer = setTimeout(() => {
        const s = this.calls.get(callId);
        if (s && s.state === 'ringing') finish(s, 'call:missed');
      }, RING_TIMEOUT_MS);
      timer.unref?.();
      const s: Session = {
        id: callId,
        caller: uid,
        receiver: receiverUid,
        callerSocket: socket.id,
        receiverSocket: firstReceiverSocket,
        receiverSockets,
        state: 'ringing',
        timer,
        offerSent: false,
      };
      this.calls.set(callId, s);
      for (const targetSocket of receiverSockets) {
        this.io.to(targetSocket).emit('call:incoming', { callId, callerUid: uid, isVideo });
      }
      socket.emit('call:ringing', { callId });
    });
    socket.on('call:accept', (data: { callId?: unknown } | null) => {
      const s = member(data?.callId);
      if (!s || !s.receiverSockets.has(socket.id) || s.state !== 'ringing') return;
      s.state = 'connecting';
      s.receiverSocket = socket.id;
      for (const otherReceiver of s.receiverSockets) {
        if (otherReceiver !== socket.id) {
          this.io.to(otherReceiver).emit('call:ended', { callId: s.id, reason: 'Answered elsewhere' });
        }
      }
      s.receiverSockets = new Set<string>([socket.id]);
      clearTimeout(s.timer);
      s.timer = setTimeout(() => {
        const active = this.calls.get(s.id);
        if (active && active.state === 'connecting') {
          finish(active, 'call:failed', 'Connection timed out');
        }
      }, CONNECT_TIMEOUT_MS);
      s.timer.unref?.();
      this.io.to(s.callerSocket).emit('call:accepted', { callId: s.id });
    });
    socket.on('call:reject', (data: { callId?: unknown } | null) => {
      const s = member(data?.callId);
      if (s && s.receiverSockets.has(socket.id) && s.state === 'ringing') finish(s, 'call:rejected');
    });
    socket.on('call:offer', (data: { callId?: unknown; sdp?: unknown } | null) => {
      const s = member(data?.callId);
      const cleanSdp = sanitizeSdp(data?.sdp, 'offer');
      if (!s || socket.id !== s.callerSocket || s.state !== 'connecting' || !cleanSdp) return;
      if (s.offerSent) return;
      s.offerSent = true;
      this.io.to(s.receiverSocket).emit('call:offer', { callId: s.id, sdp: cleanSdp });
    });
    socket.on('call:answer', (data: { callId?: unknown; sdp?: unknown } | null) => {
      const s = member(data?.callId);
      const cleanSdp = sanitizeSdp(data?.sdp, 'answer');
      if (!s || socket.id !== s.receiverSocket || s.state !== 'connecting' || !s.offerSent || !cleanSdp) return;
      s.state = 'connected';
      clearTimeout(s.timer);
      this.io.to(s.callerSocket).emit('call:answer', { callId: s.id, sdp: cleanSdp });
    });
    socket.on('call:ice_candidate', (data: { callId?: unknown; candidate?: unknown } | null) => {
      const s = member(data?.callId);
      const cleanIce = sanitizeIce(data?.candidate);
      if (!s || s.state === 'ringing' || !cleanIce) return;
      this.io.to(other(s)).emit('call:ice_candidate', { callId: s.id, candidate: cleanIce });
    });
    socket.on('call:end', (data: { callId?: unknown } | null) => {
      const s = member(data?.callId);
      if (s) finish(s, 'call:ended');
    });
    socket.on('disconnect', () => {
      ids.delete(socket.id);
      if (!ids.size) this.sockets.delete(uid);
      for (const s of [...this.calls.values()]) {
        if (socket.id === s.callerSocket || socket.id === s.receiverSocket) {
          finish(s, 'call:ended', 'Peer disconnected');
        } else if (s.state === 'ringing' && s.receiverSockets.has(socket.id)) {
          s.receiverSockets.delete(socket.id);
          if (s.receiverSockets.size === 0) {
            finish(s, 'call:ended', 'Peer disconnected');
          } else {
            s.receiverSocket = s.receiverSockets.values().next().value as string;
          }
        }
      }
    });
  }

  shutdown(): void {
    for (const s of [...this.calls.values()]) {
      clearTimeout(s.timer);
      this.calls.delete(s.id);
      const targets = new Set<string>([s.callerSocket, s.receiverSocket, ...s.receiverSockets]);
      for (const targetSocket of targets) {
        this.io.to(targetSocket).emit('call:ended', { callId: s.id, reason: 'Server restarting' });
      }
    }
    this.sockets.clear();
  }
}
