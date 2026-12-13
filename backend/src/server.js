import http from 'node:http';
import { URL } from 'node:url';
import { verifyIdToken } from './auth.js';
import { searchGifs, trendingGifs } from './gifs.js';
import { fetchLinkPreview } from './link_preview.js';
import { createRateLimiter, sendJson, readClientIp } from './http_utils.js';

const port = Number(process.env.PORT || 3100);
const allowedOrigin = process.env.CORS_ORIGIN || '*';
const limiter = createRateLimiter({ windowMs: 60_000, max: 120 });

function cors(res) {
  res.setHeader('Access-Control-Allow-Origin', allowedOrigin);
  res.setHeader('Access-Control-Allow-Headers', 'Authorization, Content-Type');
  res.setHeader('Access-Control-Allow-Methods', 'GET, OPTIONS');
}

async function requireUser(req, res) {
  const header = req.headers.authorization || '';
  if (!header.startsWith('Bearer ')) {
    sendJson(res, 401, { error: 'Unauthorized' });
    return null;
  }
  try {
    return await verifyIdToken(header.slice(7));
  } catch (error) {
    // A missing server key (503) is a configuration problem, not a bad token.
    if (error?.status === 503) {
      sendJson(res, 503, { error: error.message });
      return null;
    }
    sendJson(res, 401, { error: 'Invalid authentication token' });
    return null;
  }
}

function clampInt(value, min, max, fallback) {
  const n = Number.parseInt(value ?? '', 10);
  if (Number.isNaN(n)) return fallback;
  return Math.min(max, Math.max(min, n));
}

const server = http.createServer(async (req, res) => {
  cors(res);
  if (req.method === 'OPTIONS') {
    res.writeHead(204);
    return res.end();
  }
  if (req.method !== 'GET') return sendJson(res, 405, { error: 'Method not allowed' });

  const url = new URL(req.url || '/', 'http://localhost');

  if (url.pathname === '/health') {
    return sendJson(res, 200, { status: 'ok', service: 'postgram-backend' });
  }

  if (!limiter.allow(readClientIp(req))) {
    return sendJson(res, 429, { error: 'Too many requests' });
  }

  const user = await requireUser(req, res);
  if (!user) return;

  try {
    if (url.pathname === '/v1/gifs/trending') {
      const limit = clampInt(url.searchParams.get('limit'), 1, 50, 24);
      const offset = clampInt(url.searchParams.get('offset'), 0, 5000, 0);
      return sendJson(res, 200, await trendingGifs({ limit, offset }));
    }

    if (url.pathname === '/v1/gifs/search') {
      const q = (url.searchParams.get('q') || '').trim().slice(0, 100);
      if (!q) return sendJson(res, 400, { error: 'Query "q" is required' });
      const limit = clampInt(url.searchParams.get('limit'), 1, 50, 24);
      const offset = clampInt(url.searchParams.get('offset'), 0, 5000, 0);
      return sendJson(res, 200, await searchGifs({ q, limit, offset }));
    }

    if (url.pathname === '/v1/link-preview') {
      const target = url.searchParams.get('url') || '';
      const preview = await fetchLinkPreview(target);
      if (!preview) return sendJson(res, 400, { error: 'Invalid or blocked URL' });
      return sendJson(res, 200, preview);
    }

    return sendJson(res, 404, { error: 'Not found' });
  } catch (error) {
    const status = error?.status || 500;
    const message = status === 500 ? 'Internal error' : error.message;
    if (status === 500) console.error('[backend]', error);
    return sendJson(res, status, { error: message });
  }
});

server.listen(port, () => {
  console.log(`postgram-backend listening on :${port}`);
});
