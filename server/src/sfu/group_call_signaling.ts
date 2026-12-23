import type { Server, Socket } from 'socket.io';
import type { Router, WebRtcTransport, Producer, Consumer } from 'mediasoup/types';
import admin from 'firebase-admin';
import { MediasoupSFUServer } from './mediasoup_server.js';

interface Peer {
  socket: Socket;
  transports: Map<string, WebRtcTransport>;
  producers: Map<string, Producer>;
  consumers: Map<string, Consumer>;
}

interface Room {
  router: Router | null;
  peers: Map<string, Peer>; // peerId -> Peer
}

const GROUP_ROOM_PATTERN = /^group_[a-zA-Z0-9_-]{1,128}$/;
const MAX_GROUP_CALL_PARTICIPANTS = 8;
const MAX_SDP_LENGTH = 100_000;
const MAX_ICE_LENGTH = 4_096;

function safeReply(callback: unknown, payload: unknown): void {
  if (typeof callback === 'function') {
    callback(payload);
  }
}

function readGroupSdp(value: unknown): { type: 'offer' | 'answer'; sdp: string } | null {
  if (!value || typeof value !== 'object') return null;
  const sdp = value as { type?: unknown; sdp?: unknown };
  if (
    (sdp.type !== 'offer' && sdp.type !== 'answer') ||
    typeof sdp.sdp !== 'string' ||
    sdp.sdp.length === 0 ||
    sdp.sdp.length > MAX_SDP_LENGTH
  ) {
    return null;
  }
  return { type: sdp.type, sdp: sdp.sdp };
}

function readGroupIce(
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
  return {
    candidate: ice.candidate,
    sdpMid: typeof ice.sdpMid === 'string' && ice.sdpMid.length <= 64 ? ice.sdpMid : undefined,
    sdpMLineIndex:
      typeof ice.sdpMLineIndex === 'number' && Number.isInteger(ice.sdpMLineIndex) && ice.sdpMLineIndex >= 0
        ? ice.sdpMLineIndex
        : undefined,
  };
}

export class GroupCallSignalingManager {
  private rooms: Map<string, Room> = new Map(); // roomId -> Room

  constructor(private io: Server, private sfu: MediasoupSFUServer) {}

  public registerHandlers(socket: Socket, uid: string) {
    socket.on('group:join', async (data, callback) => {
      try {
        const roomId = data?.roomId;
        if (typeof roomId !== 'string' || !GROUP_ROOM_PATTERN.test(roomId)) {
          return safeReply(callback, { error: 'Invalid group-call room.' });
        }
        const groupId = roomId.substring('group_'.length);
        const groupDoc = await admin.firestore().collection('groups').doc(groupId).get();
        const memberUids = groupDoc.data()?.memberUids;
        if (!groupDoc.exists || !Array.isArray(memberUids) || !memberUids.includes(uid)) {
          return safeReply(callback, { error: 'Only group members may join this call.' });
        }
        let room = this.rooms.get(roomId);
        let router: Router | null = room?.router ?? null;
        if (!room) {
          if (this.sfu.isReady()) {
            try {
              router = await this.sfu.getOrCreateRouter(roomId);
            } catch {
              router = null;
            }
          }
          room = { router, peers: new Map() };
          this.rooms.set(roomId, room);
        }

        if (!room.peers.has(uid) && room.peers.size >= MAX_GROUP_CALL_PARTICIPANTS) {
          return safeReply(callback, { error: 'This group call is full.' });
        }

        // If the same user rejoins from a new socket, cleanly close the stale peer.
        const existingPeer = room.peers.get(uid);
        if (existingPeer && existingPeer.socket.id !== socket.id) {
          for (const transport of existingPeer.transports.values()) transport.close();
          for (const producer of existingPeer.producers.values()) producer.close();
          for (const consumer of existingPeer.consumers.values()) consumer.close();
          existingPeer.socket.leave(roomId);
          room.peers.delete(uid);
        }

        const peerUids = [...room.peers.keys()].filter(peerUid => peerUid !== uid);
        let peer = room.peers.get(uid);
        if (!peer) {
          peer = { socket, transports: new Map(), producers: new Map(), consumers: new Map() };
          room.peers.set(uid, peer);
        }

        socket.join(roomId);

        // Notify others in room
        socket.to(roomId).emit('group:peer-joined', { uid });

        // Return router RTP capabilities to client (or fall back to mesh)
        safeReply(callback, {
          rtpCapabilities: router?.rtpCapabilities ?? null,
          transportMode: router ? 'sfu' : 'mesh',
          peerUids,
        });
      } catch (e: any) {
        safeReply(callback, { error: 'Could not join group call.' });
      }
    });

    socket.on('group:create-transport', async (data, callback) => {
      try {
        const roomId = data?.roomId;
        const room = typeof roomId === 'string' ? this.rooms.get(roomId) : undefined;
        if (!room) return safeReply(callback, { error: 'Room not found' });
        if (!room.router) return safeReply(callback, { error: 'SFU transport is unavailable; use the mesh media path.' });
        const peer = room.peers.get(uid);
        if (!peer || peer.socket.id !== socket.id) return safeReply(callback, { error: 'Peer not found' });

        const transport = await room.router.createWebRtcTransport({
          listenIps: [{ ip: '0.0.0.0', announcedIp: process.env.ANNOUNCED_IP || '127.0.0.1' }],
          enableUdp: true,
          enableTcp: true,
          preferUdp: true,
        });

        peer.transports.set(transport.id, transport);

        transport.on('dtlsstatechange', (dtlsState) => {
          if (dtlsState === 'closed') {
            transport.close();
            peer.transports.delete(transport.id);
          }
        });

        safeReply(callback, {
          id: transport.id,
          iceParameters: transport.iceParameters,
          iceCandidates: transport.iceCandidates,
          dtlsParameters: transport.dtlsParameters,
        });
      } catch {
        safeReply(callback, { error: 'Failed to create transport.' });
      }
    });

    socket.on('group:connect-transport', async (data, callback) => {
      try {
        const { roomId, transportId, dtlsParameters } = data ?? {};
        const room = typeof roomId === 'string' ? this.rooms.get(roomId) : undefined;
        if (!room) return safeReply(callback, { error: 'Room not found' });
        if (!room.router) return safeReply(callback, { error: 'SFU transport is unavailable; use the mesh media path.' });
        const peer = room.peers.get(uid);
        if (!peer || peer.socket.id !== socket.id) return safeReply(callback, { error: 'Peer not found' });
        const transport = typeof transportId === 'string' ? peer.transports.get(transportId) : undefined;
        if (!transport) return safeReply(callback, { error: 'Transport not found' });

        await transport.connect({ dtlsParameters });
        safeReply(callback, { success: true });
      } catch {
        safeReply(callback, { error: 'Failed to connect transport.' });
      }
    });

    socket.on('group:produce', async (data, callback) => {
      try {
        const { roomId, transportId, kind, rtpParameters } = data ?? {};
        if (kind !== 'audio' && kind !== 'video') {
          return safeReply(callback, { error: 'Invalid media kind.' });
        }
        const room = typeof roomId === 'string' ? this.rooms.get(roomId) : undefined;
        if (!room) return safeReply(callback, { error: 'Room not found' });
        if (!room.router) return safeReply(callback, { error: 'SFU transport is unavailable; use the mesh media path.' });
        const peer = room.peers.get(uid);
        if (!peer || peer.socket.id !== socket.id) return safeReply(callback, { error: 'Peer not found' });
        const transport = typeof transportId === 'string' ? peer.transports.get(transportId) : undefined;
        if (!transport) return safeReply(callback, { error: 'Transport not found' });

        const producer = await transport.produce({ kind, rtpParameters });
        peer.producers.set(producer.id, producer);

        producer.on('transportclose', () => {
          producer.close();
          peer.producers.delete(producer.id);
        });

        // Notify other peers in room about new producer
        socket.to(roomId).emit('group:new-producer', { producerId: producer.id, producerUid: uid, kind });

        safeReply(callback, { id: producer.id });
      } catch {
        safeReply(callback, { error: 'Failed to produce media.' });
      }
    });

    socket.on('group:consume', async (data, callback) => {
      try {
        const { roomId, transportId, producerId, rtpCapabilities } = data ?? {};
        const room = typeof roomId === 'string' ? this.rooms.get(roomId) : undefined;
        if (!room) return safeReply(callback, { error: 'Room not found' });
        if (!room.router) return safeReply(callback, { error: 'SFU transport is unavailable; use the mesh media path.' });
        const peer = room.peers.get(uid);
        if (!peer || peer.socket.id !== socket.id) return safeReply(callback, { error: 'Peer not found' });
        const transport = typeof transportId === 'string' ? peer.transports.get(transportId) : undefined;
        if (!transport) return safeReply(callback, { error: 'Transport not found' });

        if (typeof producerId !== 'string' || !room.router.canConsume({ producerId, rtpCapabilities })) {
          return safeReply(callback, { error: 'Cannot consume producer' });
        }

        const consumer = await transport.consume({
          producerId,
          rtpCapabilities,
          paused: true, // start paused, resume after setup
        });

        peer.consumers.set(consumer.id, consumer);

        consumer.on('transportclose', () => {
          consumer.close();
          peer.consumers.delete(consumer.id);
        });

        consumer.on('producerclose', () => {
          consumer.close();
          peer.consumers.delete(consumer.id);
          socket.emit('group:producer-closed', { producerId });
        });

        safeReply(callback, {
          id: consumer.id,
          producerId,
          kind: consumer.kind,
          rtpParameters: consumer.rtpParameters,
        });
      } catch {
        safeReply(callback, { error: 'Failed to consume media.' });
      }
    });

    socket.on('group:resume-consumer', async (data, callback) => {
      try {
        const { roomId, consumerId } = data ?? {};
        const room = typeof roomId === 'string' ? this.rooms.get(roomId) : undefined;
        if (!room) return safeReply(callback, { error: 'Room not found' });
        if (!room.router) return safeReply(callback, { error: 'SFU transport is unavailable; use the mesh media path.' });
        const peer = room.peers.get(uid);
        if (!peer || peer.socket.id !== socket.id) return safeReply(callback, { error: 'Peer not found' });
        const consumer = typeof consumerId === 'string' ? peer.consumers.get(consumerId) : undefined;
        if (!consumer) return safeReply(callback, { error: 'Consumer not found' });

        await consumer.resume();
        safeReply(callback, { success: true });
      } catch {
        safeReply(callback, { error: 'Failed to resume consumer.' });
      }
    });

    socket.on('group:mesh-offer', (data) => {
      const sdp = readGroupSdp(data?.sdp);
      if (!sdp) return;
      this.relayGroupSignal(socket, uid, data?.roomId, data?.targetUid, 'group:mesh-offer', { sdp });
    });
    socket.on('group:mesh-answer', (data) => {
      const sdp = readGroupSdp(data?.sdp);
      if (!sdp) return;
      this.relayGroupSignal(socket, uid, data?.roomId, data?.targetUid, 'group:mesh-answer', { sdp });
    });
    socket.on('group:mesh-ice', (data) => {
      const candidate = readGroupIce(data?.candidate);
      if (!candidate) return;
      this.relayGroupSignal(socket, uid, data?.roomId, data?.targetUid, 'group:mesh-ice', { candidate });
    });

    socket.on('group:leave', (data) => {
      if (typeof data?.roomId === 'string') this.leaveRoom(socket, uid, data.roomId);
    });

    socket.on('disconnect', () => {
      for (const [roomId, room] of [...this.rooms.entries()]) {
        if (room.peers.has(uid)) {
          this.leaveRoom(socket, uid, roomId);
        }
      }
    });
  }

  private relayGroupSignal(
    socket: Socket,
    uid: string,
    roomId: unknown,
    targetUid: unknown,
    event: 'group:mesh-offer' | 'group:mesh-answer' | 'group:mesh-ice',
    payload: { sdp?: unknown; candidate?: unknown },
  ) {
    if (typeof roomId !== 'string' || typeof targetUid !== 'string' || targetUid === uid) return;
    const room = this.rooms.get(roomId);
    if (!room) return;
    const sender = room.peers.get(uid);
    const target = room.peers.get(targetUid);
    if (!sender || !target || sender.socket.id !== socket.id) return;
    target.socket.emit(event, { roomId, fromUid: uid, ...payload });
  }

  private leaveRoom(socket: Socket, uid: string, roomId: string) {
    const room = this.rooms.get(roomId);
    const peer = room?.peers.get(uid);
    if (!room || !peer || peer.socket.id !== socket.id) return;
    for (const transport of peer.transports.values()) transport.close();
    for (const producer of peer.producers.values()) producer.close();
    for (const consumer of peer.consumers.values()) consumer.close();
    room.peers.delete(uid);
    socket.leave(roomId);
    socket.to(roomId).emit('group:peer-left', { uid });
    if (room.peers.size === 0) {
      if (room.router) {
        this.sfu.removeRouter(roomId);
      }
      this.rooms.delete(roomId);
    }
  }
}
