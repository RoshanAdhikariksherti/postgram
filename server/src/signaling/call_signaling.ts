import { Server, Socket } from 'socket.io';

type State = 'ringing' | 'connecting' | 'connected';
interface Session {
  id: string;
  caller: string;
  receiver: string;
  callerSocket: string;
  receiverSocket: string;
  state: State;
  timer: NodeJS.Timeout;
  offerSent: boolean;
}

/** Application-owned, authenticated one-to-one signaling; media never passes here. */
export class CallSignalingManager {
  private readonly sockets = new Map<string, Set<string>>();
  private readonly calls = new Map<string, Session>();
  constructor(private readonly io: Server) {}

  registerSocket(socket: Socket, uid: string): void {
    const ids = this.sockets.get(uid) ?? new Set<string>();
    ids.add(socket.id);
    this.sockets.set(uid, ids);
    const other = (s: Session) => socket.id === s.callerSocket ? s.receiverSocket : s.callerSocket;
    const member = (id: unknown): Session | undefined => {
      if (typeof id !== 'string') return undefined;
      const s = this.calls.get(id);
      return s && (socket.id === s.callerSocket || socket.id === s.receiverSocket) ? s : undefined;
    };
    const finish = (s: Session, event: string, reason?: string) => {
      clearTimeout(s.timer);
      this.calls.delete(s.id);
      this.io.to(s.callerSocket).to(s.receiverSocket).emit(event, { callId: s.id, reason });
    };
    socket.on('call:initiate', (data: unknown) => {
      if (!data || typeof data !== 'object') return;
      const { callId, receiverUid, isVideo } = data as Record<string, unknown>;
      if (typeof callId !== 'string' || !/^[a-zA-Z0-9_-]{1,128}$/.test(callId) ||
          typeof receiverUid !== 'string' || !receiverUid || receiverUid === uid || typeof isVideo !== 'boolean') {
        socket.emit('call:failed', { callId, reason: 'Invalid call request' }); return;
      }
      if (this.calls.has(callId) || [...this.calls.values()].some(s =>
        [s.caller, s.receiver].includes(uid) || [s.caller, s.receiver].includes(receiverUid))) {
        socket.emit('call:busy', { callId }); return;
      }
      const receiverSocket = this.sockets.get(receiverUid)?.values().next().value as string | undefined;
      if (!receiverSocket) { socket.emit('call:failed', { callId, reason: 'User is offline' }); return; }
      const timer = setTimeout(() => {
        const s = this.calls.get(callId);
        if (s) finish(s, 'call:missed');
      }, 60000);
      const s: Session = { id: callId, caller: uid, receiver: receiverUid,
        callerSocket: socket.id, receiverSocket, state: 'ringing', timer, offerSent: false };
      this.calls.set(callId, s);
      this.io.to(receiverSocket).emit('call:incoming', { callId, callerUid: uid, isVideo });
      socket.emit('call:ringing', { callId });
    });
    socket.on('call:accept', (data: { callId?: unknown } | null) => {
      const s = member(data?.callId);
      if (!s || socket.id !== s.receiverSocket || s.state !== 'ringing') return;
      s.state = 'connecting';
      this.io.to(s.callerSocket).emit('call:accepted', { callId: s.id });
    });
    socket.on('call:reject', (data: { callId?: unknown } | null) => {
      const s = member(data?.callId);
      if (s && socket.id === s.receiverSocket && s.state === 'ringing') finish(s, 'call:rejected');
    });
    socket.on('call:offer', (data: { callId?: unknown; sdp?: { type?: unknown; sdp?: unknown } } | null) => {
      const s = member(data?.callId);
      if (!s || socket.id !== s.callerSocket || s.state !== 'connecting' || data?.sdp?.type !== 'offer' ||
          typeof data.sdp.sdp !== 'string' || data.sdp.sdp.length > 100000) return;
      if (s.offerSent) return;
      s.offerSent = true;
      this.io.to(s.receiverSocket).emit('call:offer', { callId: s.id, sdp: data.sdp });
    });
    socket.on('call:answer', (data: { callId?: unknown; sdp?: { type?: unknown; sdp?: unknown } } | null) => {
      const s = member(data?.callId);
      if (!s || socket.id !== s.receiverSocket || s.state !== 'connecting' || !s.offerSent || data?.sdp?.type !== 'answer' ||
          typeof data.sdp.sdp !== 'string' || data.sdp.sdp.length > 100000) return;
      s.state = 'connected'; clearTimeout(s.timer);
      this.io.to(s.callerSocket).emit('call:answer', { callId: s.id, sdp: data.sdp });
    });
    socket.on('call:ice_candidate', (data: { callId?: unknown; candidate?: { candidate?: unknown } } | null) => {
      const s = member(data?.callId);
      if (!s || s.state === 'ringing' || typeof data?.candidate?.candidate !== 'string' || data.candidate.candidate.length > 4096) return;
      this.io.to(other(s)).emit('call:ice_candidate', { callId: s.id, candidate: data.candidate });
    });
    socket.on('call:end', (data: { callId?: unknown } | null) => {
      const s = member(data?.callId);
      if (s) finish(s, 'call:ended');
    });
    socket.on('disconnect', () => {
      ids.delete(socket.id);
      if (!ids.size) this.sockets.delete(uid);
      for (const s of this.calls.values()) {
        if (socket.id === s.callerSocket || socket.id === s.receiverSocket) finish(s, 'call:ended', 'Peer disconnected');
      }
    });
  }
}
