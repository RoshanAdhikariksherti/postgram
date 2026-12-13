import type { Server, Socket } from 'socket.io';
import type { Router, WebRtcTransport, Producer, Consumer } from 'mediasoup/types';
import admin from 'firebase-admin';
import { MediasoupSFUServer } from './mediasoup_server.js';

interface LiveStream {
  streamId: string;
  hostUid: string;
  router: Router;
  hostPeer: {
    socket: Socket;
    transports: Map<string, WebRtcTransport>;
    producers: Map<string, Producer>;
  };
  viewers: Map<string, {
    socket: Socket;
    transports: Map<string, WebRtcTransport>;
    consumers: Map<string, Consumer>;
  }>;
  title: string;
  startedAt: number;
}

export class LiveStreamingSignalingManager {
  private streams: Map<string, LiveStream> = new Map(); // streamId -> LiveStream

  constructor(private io: Server, private sfu: MediasoupSFUServer) {}

  public registerHandlers(socket: Socket, uid: string) {
    socket.on('live:start', async ({ streamId, title }, callback) => {
      try {
        if (typeof streamId !== 'string' || !streamId) {
          return callback({ error: 'Invalid stream id.' });
        }
        // The Firestore live_streams document is the authority on who hosts a
        // stream: the host creates it before going live, so an id owned by
        // another account, or one the caller cannot prove, is refused here
        // instead of silently replacing the running session.
        const running = this.streams.get(streamId);
        if (running && running.hostUid !== uid) {
          return callback({ error: 'This stream is already live.' });
        }
        const streamDoc = await admin
          .firestore()
          .collection('live_streams')
          .doc(streamId)
          .get();
        if (!streamDoc.exists || streamDoc.data()?.hostUid !== uid) {
          return callback({ error: 'Only the host may start this stream.' });
        }
        const router = await this.sfu.getOrCreateRouter(streamId);
        if (!router) return callback({ error: 'SFU Router unavailable' });

        const stream: LiveStream = {
          streamId,
          hostUid: uid,
          router,
          hostPeer: {
            socket,
            transports: new Map(),
            producers: new Map(),
          },
          viewers: new Map(),
          title: title || 'Live Stream',
          startedAt: Date.now(),
        };

        this.streams.set(streamId, stream);
        socket.join(`live:${streamId}`);
        this.io.emit('live:list-update', this.getPublicStreams());
        callback({ rtpCapabilities: router.rtpCapabilities });
      } catch (e: any) {
        callback({ error: e.message });
      }
    });

    socket.on('live:join', async ({ streamId }, callback) => {
      try {
        const stream = this.streams.get(streamId);
        if (!stream) return callback({ error: 'Stream not found' });

        let viewer = stream.viewers.get(uid);
        if (!viewer) {
          viewer = { socket, transports: new Map(), consumers: new Map() };
          stream.viewers.set(uid, viewer);
        }

        socket.join(`live:${streamId}`);
        const producers = Array.from(stream.hostPeer.producers.values()).map(p => ({
          producerId: p.id,
          kind: p.kind,
          producerUid: stream.hostUid,
        }));

        callback({
          rtpCapabilities: stream.router.rtpCapabilities,
          producers,
          title: stream.title,
          hostUid: stream.hostUid,
        });
      } catch (e: any) {
        callback({ error: e.message });
      }
    });

    socket.on('live:create-transport', async ({ streamId, direction }, callback) => {
      try {
        const stream = this.streams.get(streamId);
        if (!stream) return callback({ error: 'Stream not found' });

        const transport = await stream.router.createWebRtcTransport({
          listenIps: [{ ip: '0.0.0.0', announcedIp: process.env.ANNOUNCED_IP || '127.0.0.1' }],
          enableUdp: true,
          enableTcp: true,
          preferUdp: true,
        });

        if (uid === stream.hostUid && direction === 'send') {
          stream.hostPeer.transports.set(transport.id, transport);
        } else {
          const viewer = stream.viewers.get(uid);
          if (viewer) viewer.transports.set(transport.id, transport);
        }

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

    socket.on('live:connect-transport', async ({ streamId, transportId, dtlsParameters }, callback) => {
      try {
        const stream = this.streams.get(streamId);
        if (!stream) return callback({ error: 'Stream not found' });

        let transport: WebRtcTransport | undefined;
        if (uid === stream.hostUid) {
          transport = stream.hostPeer.transports.get(transportId);
        } else {
          transport = stream.viewers.get(uid)?.transports.get(transportId);
        }

        if (!transport) return callback({ error: 'Transport not found' });
        await transport.connect({ dtlsParameters });
        callback({ success: true });
      } catch (e: any) {
        callback({ error: e.message });
      }
    });

    socket.on('live:produce', async ({ streamId, transportId, kind, rtpParameters }, callback) => {
      try {
        const stream = this.streams.get(streamId);
        if (!stream || stream.hostUid !== uid) return callback({ error: 'Unauthorized or stream not found' });

        const transport = stream.hostPeer.transports.get(transportId);
        if (!transport) return callback({ error: 'Transport not found' });

        const producer = await transport.produce({ kind, rtpParameters });
        stream.hostPeer.producers.set(producer.id, producer);

        socket.to(`live:${streamId}`).emit('live:new-producer', {
          producerId: producer.id,
          kind: producer.kind,
          producerUid: uid,
        });

        callback({ id: producer.id });
      } catch (e: any) {
        callback({ error: e.message });
      }
    });

    socket.on('live:consume', async ({ streamId, transportId, producerId, rtpCapabilities }, callback) => {
      try {
        const stream = this.streams.get(streamId);
        if (!stream) return callback({ error: 'Stream not found' });

        const viewer = stream.viewers.get(uid);
        if (!viewer) return callback({ error: 'Not a viewer' });

        const transport = viewer.transports.get(transportId);
        if (!transport) return callback({ error: 'Transport not found' });

        if (!stream.router.canConsume({ producerId, rtpCapabilities })) {
          return callback({ error: 'Cannot consume producer' });
        }

        const consumer = await transport.consume({
          producerId,
          rtpCapabilities,
          paused: true,
        });

        viewer.consumers.set(consumer.id, consumer);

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

    socket.on('live:resume-consumer', async ({ streamId, consumerId }, callback) => {
      try {
        const stream = this.streams.get(streamId);
        if (!stream) return callback({ error: 'Stream not found' });

        const viewer = stream.viewers.get(uid);
        const consumer = viewer?.consumers.get(consumerId);
        if (!consumer) return callback({ error: 'Consumer not found' });

        await consumer.resume();
        callback({ success: true });
      } catch (e: any) {
        callback({ error: e.message });
      }
    });

    socket.on('live:get-streams', (callback) => {
      callback(this.getPublicStreams());
    });

    socket.on('disconnect', () => {
      this.handleCleanup(uid);
    });

    socket.on('live:stop', ({ streamId }) => {
      const stream = this.streams.get(streamId);
      if (stream && stream.hostUid === uid) {
        this.closeStream(streamId);
      }
    });
  }

  private getPublicStreams() {
    return Array.from(this.streams.values()).map(s => ({
      streamId: s.streamId,
      hostUid: s.hostUid,
      title: s.title,
      viewerCount: s.viewers.size,
      startedAt: s.startedAt,
    }));
  }

  private handleCleanup(uid: string) {
    for (const [streamId, stream] of this.streams.entries()) {
      if (stream.hostUid === uid) {
        this.closeStream(streamId);
      } else if (stream.viewers.has(uid)) {
        const viewer = stream.viewers.get(uid)!;
        for (const t of viewer.transports.values()) t.close();
        stream.viewers.delete(uid);
        this.io.emit('live:list-update', this.getPublicStreams());
      }
    }
  }

  private closeStream(streamId: string) {
    const stream = this.streams.get(streamId);
    if (stream) {
      this.io.to(`live:${streamId}`).emit('live:ended');
      for (const t of stream.hostPeer.transports.values()) t.close();
      for (const v of stream.viewers.values()) {
        for (const t of v.transports.values()) t.close();
      }
      // Free the router through the SFU so a later stream reusing this id gets a
      // live router instead of the closed one still cached in the SFU registry.
      this.sfu.removeRouter(streamId);
      this.streams.delete(streamId);
      this.io.emit('live:list-update', this.getPublicStreams());
    }
  }
}
