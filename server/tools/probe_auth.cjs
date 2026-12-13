const { io } = require('socket.io-client');
const key = 'AIzaSyBtcyVD7cf-aINwUoJJedwAyuweHkvKPf0';
(async () => {
  const r = await fetch(`https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${key}`, {method:'POST', headers:{'Content-Type':'application/json'}, body: JSON.stringify({email:'test@postgram.com', password:'12345678', returnSecureToken:true})});
  const d = await r.json();
  if (!d.idToken) throw new Error('signin failed: ' + JSON.stringify(d));
  const s = io('http://127.0.0.1:3000', { auth: { token: d.idToken }, transports: ['websocket'], forceNew: true });
  s.on('connect', () => { console.log('SOCKET_OK', s.id); s.emit('live:watch', { streamId: 'probe_stream' }); });
  s.on('live:not-found', p => { console.log('NOT_FOUND_OK', JSON.stringify(p)); s.close(); process.exit(0); });
  s.on('connect_error', e => { console.log('CONNECT_ERROR', e.message); process.exit(1); });
  setTimeout(() => { console.log('TIMEOUT'); process.exit(1); }, 12000);
})();
