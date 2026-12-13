/**
 * Postgram Cloudflare R2 + CDN + Security Worker
 *
 * Endpoints:
 *   POST /presign   -> Verifies Firebase Auth ID token, returns short-lived PUT uploadUrl + publicUrl
 *   PUT  /upload/*  -> Verifies HMAC upload signature and stores large video/media in R2
 *   GET  /*         -> Serves R2 objects via Cloudflare CDN with Range support & security headers
 */

const SECURITY_HEADERS = {
  'X-Content-Type-Options': 'nosniff',
  'X-Frame-Options': 'DENY',
  'Referrer-Policy': 'strict-origin-when-cross-origin',
  'Strict-Transport-Security': 'max-age=31536000; includeSubDomains; preload',
};

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, HEAD, PUT, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Authorization, Content-Type, Range',
  'Access-Control-Expose-Headers': 'Content-Length, Content-Range, Accept-Ranges, ETag',
};

function jsonResponse(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'Content-Type': 'application/json',
      ...CORS_HEADERS,
      ...SECURITY_HEADERS,
    },
  });
}

function base64UrlToUint8Array(str) {
  const padded = str.replace(/-/g, '+').replace(/_/g, '/') +
    '==='.slice((str.length + 3) % 4);
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

async function hmacSign(secret, message) {
  const enc = new TextEncoder();
  const key = await crypto.subtle.importKey(
    'raw',
    enc.encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign', 'verify'],
  );
  const sig = await crypto.subtle.sign('HMAC', key, enc.encode(message));
  return Array.from(new Uint8Array(sig))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

async function verifyFirebaseIdToken(authHeader, projectId) {
  if (!authHeader || !authHeader.startsWith('Bearer ')) return null;
  const token = authHeader.slice(7).trim();
  const parts = token.split('.');
  if (parts.length !== 3) return null;

  try {
    const header = JSON.parse(new TextDecoder().decode(base64UrlToUint8Array(parts[0])));
    const payload = JSON.parse(new TextDecoder().decode(base64UrlToUint8Array(parts[1])));
    const now = Math.floor(Date.now() / 1000);
    if (payload.aud !== projectId) return null;
    if (payload.iss !== `https://securetoken.google.com/${projectId}`) return null;
    if (!payload.sub || payload.exp <= now) return null;

    const certsResp = await fetch(
      'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com',
      { cf: { cacheTtl: 3600, cacheEverything: true } },
    );
    const { keys } = await certsResp.json();
    const jwk = keys.find((k) => k.kid === header.kid);
    if (!jwk) return null;

    const cryptoKey = await crypto.subtle.importKey(
      'jwk',
      jwk,
      { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
      false,
      ['verify'],
    );
    const signedData = new TextEncoder().encode(`${parts[0]}.${parts[1]}`);
    const signature = base64UrlToUint8Array(parts[2]);
    const valid = await crypto.subtle.verify('RSASSA-PKCS1-v1_5', cryptoKey, signature, signedData);
    return valid ? payload : null;
  } catch {
    return null;
  }
}

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    const url = new URL(request.url);

    // 1. Issue short-lived upload URL for authenticated users
    if (request.method === 'POST' && url.pathname === '/presign') {
      const user = await verifyFirebaseIdToken(
        request.headers.get('Authorization'),
        env.FIREBASE_PROJECT_ID,
      );
      if (!user) {
        return jsonResponse({ error: 'Unauthorized' }, 401);
      }

      const body = await request.json().catch(() => null);
      const rawKey = String(body?.key || '').replace(/^\/+/, '');
      const contentType = String(body?.contentType || 'application/octet-stream');
      const sizeBytes = Number(body?.sizeBytes || 0);
      const maxBytes = Number(env.MAX_UPLOAD_BYTES || 524288000);

      if (!rawKey || rawKey.includes('..')) {
        return jsonResponse({ error: 'Invalid object key' }, 400);
      }
      if (sizeBytes > maxBytes) {
        return jsonResponse({ error: 'File exceeds maximum allowed size' }, 413);
      }

      const expiresAt = Math.floor(Date.now() / 1000) + 900; // 15 minutes
      const secret = env.UPLOAD_SIGNING_SECRET || env.FIREBASE_PROJECT_ID;
      const sig = await hmacSign(secret, `${rawKey}:${contentType}:${expiresAt}:${user.sub}`);

      const uploadUrl = new URL(`/upload/${rawKey}`, url.origin);
      uploadUrl.searchParams.set('expires', String(expiresAt));
      uploadUrl.searchParams.set('uid', user.sub);
      uploadUrl.searchParams.set('ct', contentType);
      uploadUrl.searchParams.set('sig', sig);

      const cdnBase = (env.PUBLIC_CDN_BASE_URL || url.origin).replace(/\/+$/, '');
      return jsonResponse({
        uploadUrl: uploadUrl.toString(),
        publicUrl: `${cdnBase}/${rawKey}`,
        expiresAt,
      });
    }

    // 2. Direct PUT upload to Cloudflare R2
    if (request.method === 'PUT' && url.pathname.startsWith('/upload/')) {
      const key = decodeURIComponent(url.pathname.slice('/upload/'.length));
      const expires = Number(url.searchParams.get('expires') || 0);
      const uid = url.searchParams.get('uid') || '';
      const ct = url.searchParams.get('ct') || request.headers.get('Content-Type') || 'application/octet-stream';
      const sig = url.searchParams.get('sig') || '';

      if (!key || key.includes('..') || expires < Math.floor(Date.now() / 1000)) {
        return jsonResponse({ error: 'Upload URL expired or invalid' }, 403);
      }

      const secret = env.UPLOAD_SIGNING_SECRET || env.FIREBASE_PROJECT_ID;
      const expected = await hmacSign(secret, `${key}:${ct}:${expires}:${uid}`);
      if (sig !== expected) {
        return jsonResponse({ error: 'Invalid upload signature' }, 403);
      }

      await env.POSTGRAM_BUCKET.put(key, request.body, {
        httpMetadata: { contentType: ct },
        customMetadata: { uploadedBy: uid },
      });

      return jsonResponse({ ok: true, key }, 200);
    }

    // 3. Serve media via Cloudflare CDN with Range request support for large videos
    if (request.method === 'GET' || request.method === 'HEAD') {
      const key = decodeURIComponent(url.pathname.replace(/^\/+/, ''));
      if (!key) {
        return jsonResponse({ service: 'postgram-r2-media', status: 'ok' }, 200);
      }

      const rangeHeader = request.headers.get('Range');
      const object = await env.POSTGRAM_BUCKET.get(key, rangeHeader ? { range: request.headers } : undefined);
      if (!object) {
        return new Response('Not Found', { status: 404, headers: { ...CORS_HEADERS, ...SECURITY_HEADERS } });
      }

      const headers = new Headers();
      object.writeHttpMetadata(headers);
      headers.set('ETag', object.httpEtag);
      headers.set('Accept-Ranges', 'bytes');
      headers.set('Cache-Control', 'public, max-age=31536000, immutable');
      for (const [k, v] of Object.entries({ ...CORS_HEADERS, ...SECURITY_HEADERS })) {
        headers.set(k, v);
      }

      if (object.range) {
        const { offset, length } = object.range;
        headers.set('Content-Range', `bytes ${offset}-${offset + length - 1}/${object.size}`);
        headers.set('Content-Length', String(length));
        return new Response(request.method === 'HEAD' ? null : object.body, { status: 206, headers });
      }

      headers.set('Content-Length', String(object.size));
      return new Response(request.method === 'HEAD' ? null : object.body, { status: 200, headers });
    }

    return jsonResponse({ error: 'Method Not Allowed' }, 405);
  },
};
