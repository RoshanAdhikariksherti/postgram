const { test } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const { Server } = require('socket.io');
const { io: client } = require('socket.io-client');
const { LiveP2PSignalingManager } = require('../dist/sfu/live_p2p_signaling.js');

const once = (socket, event, ms = 2000) => new Promise((resolve, reject) => {
  const timer = setTimeout(() => reject(new Error(`Timeout: ${event}`)), ms);
  socket.once(event, data => { clearTimeout(timer); resolve(data); });
});
const track = (socket, event) => {
  const seen = [];
  socket.on(event, data => seen.push(data));
  return seen;
};
const settle = (ms = 250) => new Promise(resolve => setTimeout(resolve, ms));

test('live host relays SDP/ICE to viewers and refuses unauthenticated relays', async () => {
  const server = http.createServer();
  const io = new Server(server);
  const manager = new LiveP2PSignalingManager(io);
  io.on('connection', s => manager.registerSocket(s, s.handshake.auth.uid));
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const url = `http://127.0.0.1:${server.address().port}`;
  const sockets = [];
  const connect = async uid => {
    const s = client(url, { auth: { uid }, transports: ['websocket'], forceNew: true });
    sockets.push(s);
    await once(s, 'connect');
    return s;
  };

  try {
    const host = await connect('host1');
    const viewer = await connect('viewer1');
    const intruder = await connect('eve1');

    const ready = once(host, 'live:host-ready');
    host.emit('live:host', { streamId: 'stream_1', title: 'Night talk' });
    assert.equal((await ready).streamId, 'stream_1');

    const duplicate = once(intruder, 'live:host-failed');
    intruder.emit('live:host', { streamId: 'stream_1', title: 'hijack' });
    assert.match((await duplicate).reason, /already live/);

    const joined = once(host, 'live:viewer-joined');
    viewer.emit('live:watch', { streamId: 'stream_1' });
    const join = await joined;
    assert.equal(join.viewerUid, 'viewer1');
    assert.equal(join.viewerCount, 1);
    assert.ok(join.socketId);

    const offerAtViewer = once(viewer, 'live:offer');
    host.emit('live:relay-offer', {
      streamId: 'stream_1', targetSocketId: join.socketId,
      sdp: { type: 'offer', sdp: 'v=0 offer' },
    });
    assert.equal((await offerAtViewer).sdp.sdp, 'v=0 offer');

    const intruderOffers = track(viewer, 'live:offer');
    intruder.emit('live:relay-offer', {
      streamId: 'stream_1', targetSocketId: join.socketId,
      sdp: { type: 'offer', sdp: 'evil' },
    });
    await settle();
    assert.equal(intruderOffers.length, 0, 'non-host cannot push an offer');

    const answerAtHost = once(host, 'live:answer');
    viewer.emit('live:relay-answer', {
      streamId: 'stream_1', sdp: { type: 'answer', sdp: 'v=0 answer' },
    });
    const answer = await answerAtHost;
    assert.equal(answer.viewerUid, 'viewer1');
    assert.equal(answer.sdp.sdp, 'v=0 answer');

    const iceAtViewer = once(viewer, 'live:ice');
    host.emit('live:relay-ice', {
      streamId: 'stream_1', targetSocketId: join.socketId,
      candidate: { candidate: 'candidate:host', sdpMid: '0', sdpMLineIndex: 0 },
    });
    assert.equal((await iceAtViewer).candidate.candidate, 'candidate:host');

    const iceAtHost = once(host, 'live:ice');
    viewer.emit('live:relay-ice', {
      streamId: 'stream_1', candidate: { candidate: 'candidate:viewer' },
    });
    const viewerIce = await iceAtHost;
    assert.equal(viewerIce.viewerUid, 'viewer1');
    assert.equal(viewerIce.candidate.candidate, 'candidate:viewer');

    const malformedOffers = track(viewer, 'live:offer');
    host.emit('live:relay-offer', {
      streamId: 'stream_1', targetSocketId: join.socketId,
      sdp: { type: 'pranswer', sdp: 'nope' },
    });
    await settle();
    assert.equal(malformedOffers.length, 0, 'malformed SDP is dropped');

    const left = once(host, 'live:viewer-left');
    viewer.emit('live:unwatch', { streamId: 'stream_1' });
    assert.equal((await left).viewerCount, 0);

    const rejoin = once(host, 'live:viewer-joined');
    viewer.emit('live:watch', { streamId: 'stream_1' });
    assert.equal((await rejoin).viewerCount, 1);

    const endedForViewer = once(viewer, 'live:stream-ended');
    host.emit('live:stop', { streamId: 'stream_1' });
    await endedForViewer;

    const second = once(host, 'live:host-ready');
    host.emit('live:host', { streamId: 'stream_2', title: 'Second' });
    await second;
    const joinSecond = once(host, 'live:viewer-joined');
    viewer.emit('live:watch', { streamId: 'stream_2' });
    await joinSecond;

    const endedOnDisconnect = once(viewer, 'live:stream-ended');
    host.disconnect();
    await endedOnDisconnect;
  } finally {
    for (const s of sockets) s.disconnect();
    await new Promise(resolve => io.close(resolve));
  }
});
