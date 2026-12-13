import { test } from 'node:test';
import assert from 'node:assert/strict';
import { trendingGifs } from '../src/gifs.js';

test('returns 503 when GIPHY_API_KEY is not configured', async () => {
  const previous = process.env.GIPHY_API_KEY;
  delete process.env.GIPHY_API_KEY;
  try {
    await assert.rejects(trendingGifs({ limit: 5, offset: 0 }), error => error.status === 503);
  } finally {
    if (previous !== undefined) process.env.GIPHY_API_KEY = previous;
  }
});
