import { httpError } from './http_utils.js';

const GIPHY_BASE = 'https://api.giphy.com/v1/gifs';
const CACHE_TTL_MS = 60_000;
const cache = new Map();

function apiKey() {
  const key = process.env.GIPHY_API_KEY?.trim();
  if (!key) throw httpError(503, 'GIF search is not configured on the server');
  return key;
}

function cached(key, loader) {
  const hit = cache.get(key);
  if (hit && Date.now() < hit.expiresAt) return Promise.resolve(hit.value);
  return loader().then(value => {
    cache.set(key, { value, expiresAt: Date.now() + CACHE_TTL_MS });
    if (cache.size > 500) cache.delete(cache.keys().next().value);
    return value;
  });
}

function mapGif(item) {
  const full = item?.images?.fixed_width;
  const still = item?.images?.fixed_width_still || full;
  if (!full?.url) return null;
  return {
    id: String(item.id),
    title: String(item.title || '').slice(0, 200),
    username: item.username ? `@${item.username}` : '',
    imageUrl: full.url,
    thumbnailUrl: still.url,
    width: Number(full.width) || 0,
    height: Number(full.height) || 0,
    source: 'GIPHY',
  };
}

async function callGiphy(path, params) {
  const query = new URLSearchParams({ api_key: apiKey(), rating: 'pg-13', ...params });
  const response = await fetch(`${GIPHY_BASE}${path}?${query}`, {
    signal: AbortSignal.timeout(8000),
  });
  if (!response.ok) throw httpError(502, `GIF provider responded ${response.status}`);
  const body = await response.json();
  const data = Array.isArray(body?.data) ? body.data : [];
  const gifs = data.map(mapGif).filter(Boolean);
  const pagination = body?.pagination || {};
  return {
    gifs,
    total: Number(pagination.total_count) || gifs.length,
    nextOffset: (Number(pagination.offset) || 0) + gifs.length,
  };
}

export function trendingGifs({ limit, offset }) {
  const key = `trending:${limit}:${offset}`;
  return cached(key, () => callGiphy('/trending', { limit, offset }));
}

export function searchGifs({ q, limit, offset }) {
  const key = `search:${q.toLowerCase()}:${limit}:${offset}`;
  return cached(key, () => callGiphy('/search', { q, limit, offset, lang: 'en' }));
}
