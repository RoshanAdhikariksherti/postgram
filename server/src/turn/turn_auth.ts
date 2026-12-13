import crypto from 'crypto';

export interface TurnCredentials {
  username: string;
  credential: string;
  urls: string[];
  ttl: number;
}

export class TurnAuthManager {
  private secret: string;
  private turnHost: string;

  constructor(secret: string = process.env.TURN_SECRET || 'postgram_secure_turn_secret', turnHost: string = process.env.TURN_HOST || 'coturn.postgram.app') {
    this.secret = secret;
    this.turnHost = turnHost;
  }

  // Generates time-limited HMAC-SHA1 TURN credentials (RFC 5389 / RFC 5766 REST API)
  // Ensures secrets are NEVER hardcoded in client applications
  public generateCredentials(uid: string, ttlSeconds: number = 86400): TurnCredentials {
    const timestamp = Math.floor(Date.now() / 1000) + ttlSeconds;
    const username = `${timestamp}:${uid}`;

    const hmac = crypto.createHmac('sha1', this.secret);
    hmac.update(username);
    const credential = hmac.digest('base64');

    return {
      username,
      credential,
      urls: [
        `stun:${this.turnHost}:3478`,
        `turn:${this.turnHost}:3478?transport=udp`,
        `turn:${this.turnHost}:3478?transport=tcp`,
        `turns:${this.turnHost}:5349?transport=tcp`,
      ],
      ttl: ttlSeconds,
    };
  }
}
