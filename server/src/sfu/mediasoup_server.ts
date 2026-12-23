import type { Router, WebRtcTransport, Producer, Consumer } from 'mediasoup/types';
import { createWorker } from 'mediasoup';
import type { Worker } from 'mediasoup/types';

export class MediasoupSFUServer {
  private worker?: Worker;
  private routers: Map<string, Router> = new Map();

  isReady(): boolean {
    return Boolean(this.worker && !this.worker.closed);
  }

  async initialize() {
    const rtcMinPort = Number(process.env.RTC_MIN_PORT || 40000);
    const rtcMaxPort = Number(process.env.RTC_MAX_PORT || 49999);
    if (!Number.isInteger(rtcMinPort) || !Number.isInteger(rtcMaxPort) || rtcMinPort < 1024 || rtcMaxPort > 65535 || rtcMinPort >= rtcMaxPort) {
      throw new Error(`Invalid RTC port range: ${rtcMinPort}-${rtcMaxPort}`);
    }

    this.worker = await createWorker({
      rtcMinPort,
      rtcMaxPort,
    });

    this.worker.on('died', () => {
      console.error('Mediasoup worker died, exiting in 2 seconds...');
      setTimeout(() => process.exit(1), 2000);
    });
  }

  async getOrCreateRouter(roomId: string): Promise<Router> {
    const existing = this.routers.get(roomId);
    if (existing) {
      if (!existing.closed) {
        return existing;
      }
      this.routers.delete(roomId);
    }

    if (!this.worker || this.worker.closed) {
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
      if (!router.closed) {
        router.close();
      }
      this.routers.delete(roomId);
    }
  }

  async close() {
    for (const [roomId, router] of this.routers.entries()) {
      if (!router.closed) {
        router.close();
      }
      this.routers.delete(roomId);
    }
    if (this.worker && !this.worker.closed) {
      this.worker.close();
    }
    this.worker = undefined;
  }
}
