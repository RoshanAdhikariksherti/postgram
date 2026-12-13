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

export class GroupCallSignalingManager {
  private rooms: Map<string, Room> = new Map(); // roomId -> Room

  constructor(private io: Server, private sfu: MediasoupSFUServer) {}

  public registerHandlers(socket: Socket, uid: string) {
    socket.on('group:join', async ({ roomId }, callback) => {
      try {
        if (typeof roomId !== 'string' || !roomId.startsWith('group_')) {
          return callback({ error: 'Invalid group-call room.' });
        }
        const groupId = roomId.substring('group_'.length);
        const groupDoc = await admin.firestore().collection('groups').doc(groupId).get();
        const memberUids = groupDoc.data()?.memberUids;
        if (!groupDoc.exists || !Array.isArray(memberUids) || !memberUids.includes(uid)) {
          return callback({ error: 'Only group members may join this call.' });
        }
        let room = this.rooms.get(roomId);
        let router: Router | null = room?.router ?? null;
        if (!room) {
          router = await this.sfu.getOrCreateRouter(roomId);
          room = { router, peers: new Map() };
          this.rooms.set(roomId, room);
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

        // Return router RTP capabilities to client
        callback({
          rtpCapabilities: router?.rtpCapabilities ?? null,
          transportMode: router ? 'sfu' : 'mesh',
          peerUids,
        });
      } catch (e: any) {
        callback({ error: e.message });
      }
    });

    socket.on('group:create-transport', async ({ roomId, producing }, callback) => {
      try {
        const room = this.rooms.get(roomId);
        if (!room) return callback({ error: 'Room not found' });
        if (!room.router) return callback({ error: 'SFU transport is unavailable; use the mesh media path.' });
        const peer = room.peers.get(uid);
        if (!peer) return callback({ error: 'Peer not found' });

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

        callback({
          id: transport.id,
          iceParameters: transport.iceParameters,
          iceCandidates: transport.iceCandidates,
          dtlsParameters: transport.dtlsParameters,
        });
      } catch (e: any) {
        callback({ error: e.message });
      }
    });

    socket.on('group:connect-transport', async ({ roomId, transportId, dtlsParameters }, callback) => {
      try {
        const room = this.rooms.get(roomId);
        if (!room) return callback({ error: 'Room not found' });
        if (!room.router) return callback({ error: 'SFU transport is unavailable; use the mesh media path.' });
        const peer = room.peers.get(uid);
        if (!peer) return callback({ error: 'Peer not found' });
        const transport = peer.transports.get(transportId);
        if (!transport) return callback({ error: 'Transport not found' });

        await transport.connect({ dtlsParameters });
        callback({ success: true });
      } catch (e: any) {
        callback({ error: e.message });
      }
    });

    socket.on('group:produce', async ({ roomId, transportId, kind, rtpParameters }, callback) => {
      try {
        const room = this.rooms.get(roomId);
        if (!room) return callback({ error: 'Room not found' });
        if (!room.router) return callback({ error: 'SFU transport is unavailable; use the mesh media path.' });
        const peer = room.peers.get(uid);
        if (!peer) return callback({ error: 'Peer not found' });
        const transport = peer.transports.get(transportId);
        if (!transport) return callback({ error: 'Transport not found' });

        const producer = await transport.produce({ kind, rtpParameters });
        peer.producers.set(producer.id, producer);

        producer.on('transportclose', () => {
          producer.close();
          peer.producers.delete(producer.id);
        });

        // Notify other peers in room about new producer
        socket.to(roomId).emit('group:new-producer', { producerId: producer.id, producerUid: uid, kind });

        callback({ id: producer.id });
      } catch (e: any) {
        callback({ error: e.message });
      }
    });

    socket.on('group:consume', async ({ roomId, transportId, producerId, rtpCapabilities }, callback) => {
      try {
        const room = this.rooms.get(roomId);
        if (!room) return callback({ error: 'Room not found' });
        if (!room.router) return callback({ error: 'SFU transport is unavailable; use the mesh media path.' });
        const peer = room.peers.get(uid);
        if (!peer) return callback({ error: 'Peer not found' });
        const transport = peer.transports.get(transportId);
        if (!transport) return callback({ error: 'Transport not found' });

        if (!room.router.canConsume({ producerId, rtpCapabilities })) {
          return callback({ error: 'Cannot consume producer' });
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

        callback({
          id: consumer.id,
          producerId,
          kind: consumer.kind,
          rtpParameters: consumer.rtpParameters,
        });
      } catch (e: any) {
        callback({ error: e.message });
      }
    });

    socket.on('group:resume-consumer', async ({ roomId, consumerId }, callback) => {
      try {
        const room = this.rooms.get(roomId);
        if (!room) return callback({ error: 'Room not found' });
        if (!room.router) return callback({ error: 'SFU transport is unavailable; use the mesh media path.' });
        const peer = room.peers.get(uid);
        if (!peer) return callback({ error: 'Peer not found' });
        const consumer = peer.consumers.get(consumerId);
        if (!consumer) return callback({ error: 'Consumer not found' });

        await consumer.resume();
        callback({ success: true });
      } catch (e: any) {
        callback({ error: e.message });
      }
    });

    socket.on('group:mesh-offer', ({ roomId, targetUid, sdp }) => {
      this.relayGroupSignal(socket, uid, roomId, targetUid, 'group:mesh-offer', { sdp });
    });
    socket.on('group:mesh-answer', ({ roomId, targetUid, sdp }) => {
      this.relayGroupSignal(socket, uid, roomId, targetUid, 'group:mesh-answer', { sdp });
    });
    socket.on('group:mesh-ice', ({ roomId, targetUid, candidate }) => {
      this.relayGroupSignal(socket, uid, roomId, targetUid, 'group:mesh-ice', { candidate });
    });

    socket.on('group:leave', ({ roomId }) => {
      if (typeof roomId === 'string') this.leaveRoom(socket, uid, roomId);
    });

    socket.on('disconnect', () => {
      for (const [roomId, room] of this.rooms.entries()) {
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
    if (typeof roomId !== 'string' || typeof targetUid !== 'string') return;
    const room = this.rooms.get(roomId);
    if (!room) return;
    const sender = room.peers.get(uid);
    const target = room.peers.get(targetUid);
    if (!sender || !target || sender.socket.id !== socket.id) return;
    if (payload.sdp !== undefined && typeof payload.sdp !== 'object') return;
    if (payload.candidate !== undefined && typeof payload.candidate !== 'object') return;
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
      room.router?.close();
      this.rooms.delete(roomId);
    }
  }
}
