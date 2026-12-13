export function sendJson(res, status, body) {
  const payload = JSON.stringify(body);
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': Buffer.byteLength(payload),
    'Cache-Control': 'no-store',
  });
  res.end(payload);
}

export function readClientIp(req) {
  const forwarded = req.headers['x-forwarded-for'];
  if (typeof forwarded === 'string' && forwarded.length > 0) {
    return forwarded.split(',')[0].trim();
  }
  return req.socket.remoteAddress || 'unknown';
}

/** Fixed-window in-memory limiter. Good for one instance; use Redis for many. */
export function createRateLimiter({ windowMs, max }) {
  const buckets = new Map();
  return {
    allow(key) {
      const now = Date.now();
      const bucket = buckets.get(key);
      if (!bucket || now > bucket.resetAt) {
        buckets.set(key, { count: 1, resetAt: now + windowMs });
        if (buckets.size > 10_000) buckets.clear();
        return true;
      }
      bucket.count += 1;
      return bucket.count <= max;
    },
  };
}

export function httpError(status, message) {
  const error = new Error(message);
  error.status = status;
  return error;
}
