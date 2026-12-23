const { test } = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { TurnAuthManager } = require('../dist/turn/turn_auth.js');

test('TurnAuthManager rejects missing or weak secrets', () => {
  assert.throws(() => new TurnAuthManager('', 'turn.example.com'));
  assert.throws(() => new TurnAuthManager('too-short', 'turn.example.com'));
  assert.throws(() => new TurnAuthManager('a_valid_long_secret_1234', ''));
  assert.throws(() => new TurnAuthManager('a_valid_long_secret_1234', 'bad host!'));
});

test('TurnAuthManager issues valid RFC 5766 HMAC-SHA1 ephemeral credentials', () => {
  const secret = 'super_secret_coturn_key_for_testing_12345';
  const host = 'turn.example.com';
  const mgr = new TurnAuthManager(secret, host);
  const before = Math.floor(Date.now() / 1000);
  const creds = mgr.generateCredentials('user:abc_123', 1800);

  assert.equal(creds.ttl, 1800);
  assert.ok(creds.expiresAt >= before + 1800);
  assert.match(creds.username, /^\d+:userabc_123$/);

  const expected = crypto.createHmac('sha1', secret).update(creds.username).digest('base64');
  assert.equal(creds.credential, expected);

  assert.deepEqual(creds.urls, [
    'stun:turn.example.com:3478',
    'turn:turn.example.com:3478?transport=udp',
    'turn:turn.example.com:3478?transport=tcp',
    'turns:turn.example.com:5349?transport=tcp',
  ]);
});

test('TurnAuthManager clamps TTL to safe bounds', () => {
  const mgr = new TurnAuthManager('super_secret_coturn_key_for_testing_12345', 'turn.example.com');
  assert.equal(mgr.generateCredentials('u1', 1).ttl, 60);
  assert.equal(mgr.generateCredentials('u1', 999999).ttl, 86400);
});
