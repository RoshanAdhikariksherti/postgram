import type { Server, Socket } from 'socket.io';

/**
 * From-scratch P2P live streaming relay: the host keeps a direct WebRTC peer
 * connection per viewer; this manager only relays offers, answers and ICE and
 * tracks which sockets belong to which stream. Media never passes here.
 */
interface LiveSession {
  streamId: string;
  hostUid: string;
  hostSocket: string;
  title: string;
  viewers: Map<string, string>; // viewer uid -> socket id
}

const MAX_SDP = 100000;
const MAX_ICE = 4096;

function readSdp(value: unknown): { type: string; sdp: string } | null {
  if (!value || typeof value !== 'object') return null;
  const sdp = value as { type?: unknown; sdp?: unknown };
  if ((sdp.type !== 'offer' && sdp.type !== 'answer') || typeof sdp.sdp !== 'string' ||
      sdp.sdp.length === 0 || sdp.sdp.length > MAX_SDP) return null;
  return { type: sdp.type, sdp: sdp.sdp };
}

function readIce(value: unknown): { candidate: string; sdpMid?: string; sdpMLineIndex?: number } | null {
  if (!value || typeof value !== 'object') return null;
  const ice = value as { candidate?: unknown; sdpMid?: unknown; sdpMLineIndex?: unknown };
  if (typeof ice.candidate !== 'string' || ice.candidate.length === 0 || ice.candidate.length > MAX_ICE) return null;
  return {
    candidate: ice.candidate,
    sdpMid: typeof ice.sdpMid === 'string' ? ice.sdpMid : undefined,
    sdpMLineIndex: typeof ice.sdpMLineIndex === 'number' ? ice.sdpMLineIndex : undefined,
  };
}

export class LiveP2PSignalingManager {
  private readonly sessions = new Map<string, LiveSession>();

  constructor(private readonly io: Server) {}

  registerSocket(socket: Socket, uid: string): void {
    const list = () => Array.from(this.sessions.values()).map(s => ({
      streamId: s.streamId, hostUid: s.hostUid, title: s.title, viewerCount: s.viewers.size,
    }));

    socket.on('live:host', (data: unknown) => {
      if (!data || typeof data !== 'object') return;
      const { streamId, title } = data as { streamId?: unknown; title?: unknown };
      if (typeof streamId !== 'string' || !/^[a-zA-Z0-9_-]{1,128}$/.test(streamId)) return;
      if (this.sessions.has(streamId)) { socket.emit('live:host-failed', { reason: 'Stream id already live' }); return; }
      this.sessions.set(streamId, {
        streamId, hostUid: uid, hostSocket: socket.id,
        title: typeof title === 'string' && title.length <= 200 ? title : 'Live',
        viewers: new Map(),
      });
      socket.join(`live:${streamId}`);
      this.io.emit('live:list-update', list());
      socket.emit('live:host-ready', { streamId });
    });

    socket.on('live:watch', (data: unknown) => {
      if (!data || typeof data !== 'object') return;
      const { streamId } = data as { streamId?: unknown };
      if (typeof streamId !== 'string') return;
      const session = this.sessions.get(streamId);
      if (!session) { socket.emit('live:not-found', { streamId }); return; }
      session.viewers.set(uid, socket.id);
      socket.join(`live:${streamId}`);
      this.io.to(session.hostSocket).emit('live:viewer-joined', { streamId, viewerUid: uid, socketId: socket.id, viewerCount: session.viewers.size });
      this.io.emit('live:list-update', list());
    });

    socket.on('live:relay-offer', (data: unknown) => {
      if (!data || typeof data !== 'object') return;
      const { streamId, targetSocketId, sdp } = data as { streamId?: unknown; targetSocketId?: unknown; sdp?: unknown };
      const session = typeof streamId === 'string' ? this.sessions.get(streamId) : undefined;
      const clean = readSdp(sdp);
      if (!session || session.hostSocket !== socket.id || typeof targetSocketId !== 'string' ||
          !Array.from(session.viewers.values()).includes(targetSocketId) || !clean) return;
      this.io.to(targetSocketId).emit('live:offer', { streamId, sdp: clean });
    });

    socket.on('live:relay-answer', (data: unknown) => {
      if (!data || typeof data !== 'object') return;
      const { streamId, sdp } = data as { streamId?: unknown; sdp?: unknown };
      const session = typeof streamId === 'string' ? this.sessions.get(streamId) : undefined;
      const clean = readSdp(sdp);
      if (!session || session.viewers.get(uid) !== socket.id || !clean) return;
      this.io.to(session.hostSocket).emit('live:answer', { streamId, viewerUid: uid, sdp: clean });
    });

    socket.on('live:relay-ice', (data: unknown) => {
      if (!data || typeof data !== 'object') return;
      const { streamId, targetSocketId, candidate } = data as { streamId?: unknown; targetSocketId?: unknown; candidate?: unknown };
      const session = typeof streamId === 'string' ? this.sessions.get(streamId) : undefined;
      const clean = readIce(candidate);
      if (!session || !clean) return;
      if (session.hostSocket === socket.id) {
        // Host -> specific viewer
        if (typeof targetSocketId !== 'string' || !Array.from(session.viewers.values()).includes(targetSocketId)) return;
        this.io.to(targetSocketId).emit('live:ice', { streamId, candidate: clean });
      } else if (session.viewers.get(uid) === socket.id) {
        // Viewer -> host
        this.io.to(session.hostSocket).emit('live:ice', { streamId, viewerUid: uid, candidate: clean });
      }
    });

    socket.on('live:unwatch', (data: unknown) => {
      if (!data || typeof data !== 'object') return;
      const { streamId } = data as { streamId?: unknown };
      const session = typeof streamId === 'string' ? this.sessions.get(streamId) : undefined;
      if (!session || session.viewers.get(uid) !== socket.id) return;
      session.viewers.delete(uid);
      socket.leave(`live:${streamId}`);
      this.io.to(session.hostSocket).emit('live:viewer-left', {
        streamId, viewerUid: uid, viewerCount: session.viewers.size,
      });
      this.io.emit('live:list-update', list());
    });

    socket.on('live:stop', (data: unknown) => {
      if (!data || typeof data !== 'object') return;
      const { streamId } = data as { streamId?: unknown };
      if (typeof streamId !== 'string') return;
      const session = this.sessions.get(streamId);
      if (!session || session.hostUid !== uid) return;
      this.close(streamId);
    });

    socket.on('disconnect', () => {
      for (const [streamId, session] of this.sessions.entries()) {
        if (session.hostSocket === socket.id) {
          this.close(streamId);
        } else if (Array.from(session.viewers.values()).includes(socket.id)) {
          for (const [vUid, sId] of session.viewers.entries()) {
            if (sId !== socket.id) continue;
            session.viewers.delete(vUid);
            this.io.to(session.hostSocket).emit('live:viewer-left', {
              streamId, viewerUid: vUid, viewerCount: session.viewers.size,
            });
          }
          this.io.emit('live:list-update', list());
        }
      }
    });
  }

  private close(streamId: string): void {
    const session = this.sessions.get(streamId);
    if (!session) return;
    this.sessions.delete(streamId);
    this.io.to(`live:${streamId}`).emit('live:stream-ended', { streamId });
    this.io.emit('live:list-update', Array.from(this.sessions.values()).map(s => ({
      streamId: s.streamId, hostUid: s.hostUid, title: s.title, viewerCount: s.viewers.size,
    })));
  }
}
