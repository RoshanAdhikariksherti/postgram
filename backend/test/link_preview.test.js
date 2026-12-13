import { test } from 'node:test';
import assert from 'node:assert/strict';
import { fetchLinkPreview } from '../src/link_preview.js';

test('rejects non-http schemes and malformed URLs', async () => {
  assert.equal(await fetchLinkPreview('ftp://example.com/x'), null);
  assert.equal(await fetchLinkPreview('not a url'), null);
});

test('blocks loopback and private targets (SSRF guard)', async () => {
  assert.equal(await fetchLinkPreview('http://127.0.0.1/admin'), null);
  assert.equal(await fetchLinkPreview('http://localhost:3100/health'), null);
  assert.equal(await fetchLinkPreview('http://192.168.1.10/'), null);
  assert.equal(await fetchLinkPreview('http://169.254.169.254/latest/meta-data'), null);
});

test('rejects URLs with embedded credentials', async () => {
  assert.equal(await fetchLinkPreview('https://user:pass@example.com/'), null);
});
