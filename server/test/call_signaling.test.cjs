const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const { Server } = require('socket.io');
const { io: client } = require('socket.io-client');
const { CallSignalingManager } = require('../dist/signaling/call_signaling.js');

const once = (socket, event) => new Promise((resolve, reject) => {
  const timeout = setTimeout(() => reject(new Error(`Timeout: ${event}`)), 1500);
  socket.once(event, data => { clearTimeout(timeout); resolve(data); });
});
test('authenticated socket sessions negotiate, reject and clean up safely', async () => {
  const server = http.createServer();
  const io = new Server(server);
  const manager = new CallSignalingManager(io);
  io.on('connection', s => manager.registerSocket(s, s.handshake.auth.uid));
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const url = `http://127.0.0.1:${server.address().port}`;
  const sockets = [];
  async function connect(uid) {
    const s = client(url, { auth: { uid }, transports: ['websocket'], forceNew: true });
    sockets.push(s); await once(s, 'connect'); return s;
  }
  try {
    const a = await connect('alice'), b = await connect('bob'), e = await connect('eve');
    let incoming = once(b, 'call:incoming');
    let ringing = once(a, 'call:ringing');
    a.emit('call:initiate', { callId: 'call1', receiverUid: 'bob', isVideo: true });
    assert.equal((await incoming).callerUid, 'alice'); await ringing;
    const busy = once(e, 'call:busy');
    e.emit('call:initiate', { callId: 'call2', receiverUid: 'bob', isVideo: true });
    await busy;
    const accepted = once(a, 'call:accepted');
    e.emit('call:accept', { callId: 'call1' });
    b.emit('call:accept', { callId: 'call1' });
    assert.equal((await accepted).callId, 'call1');
    const offer = once(b, 'call:offer');
    a.emit('call:offer', { callId: 'call1', sdp: { type: 'offer', sdp: 'offer' } });
    assert.equal((await offer).sdp.sdp, 'offer');
    const ice = once(b, 'call:ice_candidate');
    a.emit('call:ice_candidate', { callId: 'call1', candidate: { candidate: 'candidate' } });
    assert.equal((await ice).candidate.candidate, 'candidate');
    const answer = once(a, 'call:answer');
    b.emit('call:answer', { callId: 'call1', sdp: { type: 'answer', sdp: 'answer' } });
    assert.equal((await answer).sdp.sdp, 'answer');
    const ended = once(a, 'call:ended');
    b.disconnect();
    assert.equal((await ended).reason, 'Peer disconnected');
    const offline = once(a, 'call:failed');
    a.emit('call:initiate', { callId: 'call3', receiverUid: 'bob', isVideo: true });
    assert.equal((await offline).reason, 'User is offline');
    const b2 = await connect('bob');
    incoming = once(b2, 'call:incoming'); ringing = once(a, 'call:ringing');
    a.emit('call:initiate', { callId: 'call4', receiverUid: 'bob', isVideo: false });
    await incoming; await ringing;
    const rejected = once(a, 'call:rejected');
    b2.emit('call:reject', { callId: 'call4' });
    await rejected;
  } finally {
    for (const s of sockets) s.disconnect();
    await new Promise(resolve => io.close(resolve));
  }
});

test('authorizer blocks unauthorized calls and multi-device accept ends other ringers', async () => {
  const server = http.createServer();
  const io = new Server(server);
  const manager = new CallSignalingManager(io, async ({ callerUid, receiverUid }) => {
    return !(callerUid === 'blocked' && receiverUid === 'bob');
  });
  io.on('connection', s => manager.registerSocket(s, s.handshake.auth.uid));
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const url = `http://127.0.0.1:${server.address().port}`;
  const sockets = [];
  async function connect(uid) {
    const s = client(url, { auth: { uid }, transports: ['websocket'], forceNew: true });
    sockets.push(s); await once(s, 'connect'); return s;
  }
  try {
    const blocked = await connect('blocked');
    const alice = await connect('alice');
    const bob1 = await connect('bob');
    const bob2 = await connect('bob');

    const failed = once(blocked, 'call:failed');
    blocked.emit('call:initiate', { callId: 'blocked_call', receiverUid: 'bob', isVideo: false });
    assert.equal((await failed).reason, 'Call not authorized');

    const inc1 = once(bob1, 'call:incoming');
    const inc2 = once(bob2, 'call:incoming');
    alice.emit('call:initiate', { callId: 'multi1', receiverUid: 'bob', isVideo: true });
    await Promise.all([inc1, inc2]);

    const accepted = once(alice, 'call:accepted');
    const otherEnded = once(bob2, 'call:ended');
    bob1.emit('call:accept', { callId: 'multi1' });
    await accepted;
    assert.equal((await otherEnded).reason, 'Answered elsewhere');

    const endA = once(alice, 'call:ended');
    bob1.emit('call:end', { callId: 'multi1' });
    await endA;
  } finally {
    for (const s of sockets) s.disconnect();
    await new Promise(resolve => io.close(resolve));
  }
});
