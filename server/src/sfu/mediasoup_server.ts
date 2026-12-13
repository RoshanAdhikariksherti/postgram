import type { Router, WebRtcTransport, Producer, Consumer } from 'mediasoup/types';
import { createWorker } from 'mediasoup';
import type { Worker } from 'mediasoup/types';

export class MediasoupSFUServer {
  private worker?: Worker;
  private routers: Map<string, Router> = new Map();

  async initialize() {
    this.worker = await createWorker({
      rtcMinPort: 40000,
      rtcMaxPort: 49999,
    });

    this.worker.on('died', () => {
      console.error('Mediasoup worker died, exiting in 2 seconds...');
      setTimeout(() => process.exit(1), 2000);
    });
  }

  async getOrCreateRouter(roomId: string): Promise<Router> {
    if (this.routers.has(roomId)) {
      return this.routers.get(roomId)!;
    }

    if (!this.worker) {
      throw new Error('Mediasoup worker not initialized');
    }

    const router = await this.worker.createRouter({
      mediaCodecs: [
        {
          kind: 'audio',
          mimeType: 'audio/opus',
          clockRate: 48000,
          channels: 2,
        },
        {
          kind: 'video',
          mimeType: 'video/VP8',
          clockRate: 90000,
          parameters: {
            'x-google-start-bitrate': 1000,
          },
        },
      ],
    });

    this.routers.set(roomId, router);
    return router;
  }

  removeRouter(roomId: string) {
    const router = this.routers.get(roomId);
    if (router) {
      router.close();
      this.routers.delete(roomId);
    }
  }
}
