import crypto from 'crypto';

export interface TurnCredentials {
  username: string;
  credential: string;
  urls: string[];
  ttl: number;
  expiresAt: number;
}

const MIN_TTL_SECONDS = 60;
const MAX_TTL_SECONDS = 86400;
const DEFAULT_TTL_SECONDS = 3600;

export class TurnAuthManager {
  private readonly secret: string;
  private readonly turnHost: string;
  private readonly stunPort: number;
  private readonly turnPort: number;
  private readonly turnsPort: number;

  constructor(
    secret: string = process.env.TURN_SECRET?.trim() || '',
    turnHost: string = process.env.TURN_HOST?.trim() || '',
    ports?: { stunPort?: number; turnPort?: number; turnsPort?: number },
  ) {
    if (!secret || secret.length < 16) {
      throw new Error('TURN_SECRET must be set to a strong secret (at least 16 characters).');
    }
    if (!turnHost || !/^[a-zA-Z0-9.-]+$/.test(turnHost)) {
      throw new Error('TURN_HOST must be a valid hostname or IP address.');
    }
    this.secret = secret;
    this.turnHost = turnHost;
    this.stunPort = ports?.stunPort ?? Number(process.env.STUN_PORT || 3478);
    this.turnPort = ports?.turnPort ?? Number(process.env.TURN_PORT || 3478);
    this.turnsPort = ports?.turnsPort ?? Number(process.env.TURNS_PORT || 5349);
  }

  /**
   * Generates short-lived HMAC-SHA1 TURN credentials (RFC 5766 REST API / coturn use-auth-secret).
   * Shared secrets remain strictly server-side and are never shipped to clients or logged.
   */
  public generateCredentials(uid: string, ttlSeconds: number = DEFAULT_TTL_SECONDS): TurnCredentials {
    const cleanUid = uid.replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 64);
    if (!cleanUid) {
      throw new Error('Valid user id is required to issue TURN credentials.');
    }
    const clampedTtl = Math.max(MIN_TTL_SECONDS, Math.min(MAX_TTL_SECONDS, Math.floor(ttlSeconds)));
    const expiresAt = Math.floor(Date.now() / 1000) + clampedTtl;
    const username = `${expiresAt}:${cleanUid}`;

    const hmac = crypto.createHmac('sha1', this.secret);
    hmac.update(username);
    const credential = hmac.digest('base64');

    return {
      username,
      credential,
      urls: [
        `stun:${this.turnHost}:${this.stunPort}`,
        `turn:${this.turnHost}:${this.turnPort}?transport=udp`,
        `turn:${this.turnHost}:${this.turnPort}?transport=tcp`,
        `turns:${this.turnHost}:${this.turnsPort}?transport=tcp`,
      ],
      ttl: clampedTtl,
      expiresAt,
    };
  }
}
