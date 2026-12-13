const CLOUDFLARE_ACCOUNT_ID = process.env.CLOUDFLARE_ACCOUNT_ID;
const CLOUDFLARE_API_TOKEN = process.env.CLOUDFLARE_API_TOKEN;

/** Creates time-limited direct-upload URLs for Cloudflare Stream; keys stay server-side. */
export class VideoManager {
  static isConfigured(): boolean {
    return Boolean(CLOUDFLARE_ACCOUNT_ID && CLOUDFLARE_API_TOKEN);
  }

  static async getUploadUrl(maxDurationSeconds = 60): Promise<{ uploadUrl: string; uid: string }> {
    if (!this.isConfigured()) {
      throw new Error('Cloudflare Stream is not configured (set CLOUDFLARE_ACCOUNT_ID and CLOUDFLARE_API_TOKEN)');
    }
    const response = await fetch(
      `https://api.cloudflare.com/client/v4/accounts/${CLOUDFLARE_ACCOUNT_ID}/stream/direct_upload`,
      {
        method: 'POST',
        headers: {
          'Authorization': `Bearer ${CLOUDFLARE_API_TOKEN}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          maxDurationSeconds: Math.min(Math.max(1, Math.floor(maxDurationSeconds)), 300),
          requireSignedURLs: false,
        }),
      },
    );
    const payload = (await response.json()) as {
      success: boolean;
      errors: { message: string }[];
      result?: { uploadURL?: string; uid?: string };
    };
    if (!response.ok || !payload.success || !payload.result?.uploadURL || !payload.result?.uid) {
      const message = payload.errors?.[0]?.message ?? `Cloudflare returned ${response.status}`;
      throw new Error(`Cloudflare Stream upload URL failed: ${message}`);
    }
    return { uploadUrl: payload.result.uploadURL!, uid: payload.result.uid! };
  }

  static async getVideoStatus(videoUid: string): Promise<{ readyToStream: boolean; status: unknown; playbackUrl: string | null }> {
    if (!this.isConfigured()) {
      throw new Error('Cloudflare Stream is not configured');
    }
    if (!/^[a-f0-9]{32}$/i.test(videoUid)) {
      throw new Error('Invalid video id');
    }
    const response = await fetch(
      `https://api.cloudflare.com/client/v4/accounts/${CLOUDFLARE_ACCOUNT_ID}/stream/${videoUid}`,
      { headers: { 'Authorization': `Bearer ${CLOUDFLARE_API_TOKEN}` } },
    );
    const payload = (await response.json()) as {
      success: boolean;
      errors: { message: string }[];
      result?: { readyToStream?: boolean; status?: unknown; playback?: { hls?: string; dash?: string } };
    };
    if (!response.ok || !payload.success || !payload.result) {
      const message = payload.errors?.[0]?.message ?? `Cloudflare returned ${response.status}`;
      throw new Error(`Cloudflare Stream status failed: ${message}`);
    }
    const result = payload.result;
    return {
      readyToStream: result.readyToStream === true,
      status: result.status,
      playbackUrl: result.playback?.hls ?? null,
    };
  }
}
