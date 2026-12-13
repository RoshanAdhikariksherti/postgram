# WebRTC calling setup

Postgram's `server/` provides authenticated Socket.IO signaling for one-to-one
WebRTC calls; audio/video is exchanged directly between peers or via a TURN
relay. The Flutter app uses its existing `flutter_webrtc` native binding, not a
hosted calling SDK. Both users must be signed in and have the app running;
incoming call delivery in the background or when the app is closed is not yet
implemented. Group calling and call history are not connected to this flow.

1. Configure Firebase Admin application-default credentials and the Firebase
   project used by the app on the signaling host. Install dependencies with
   `npm --prefix server ci`, then run `npm --prefix server run build` and
   `npm --prefix server start`. Set `PORT` and optionally `CORS_ORIGIN`.
2. Use TLS/WSS behind a reverse proxy in production. Configure the app using
   `flutter run --dart-define=SIGNALING_URL=https://your-signaling-host`.
   `localhost` points at the device itself; Android emulator hosts commonly use
   `10.0.2.2`. Real devices require a reachable host. Browser camera/microphone
   access requires HTTPS or localhost.
3. For calls across NATs, operate your own STUN/TURN server and pass
   `--dart-define=STUN_URL=stun:your-host:3478` and
   `--dart-define=TURN_URL=turn:your-host:3478` plus `TURN_USERNAME` and
   `TURN_CREDENTIAL`. Without a TURN relay some networks cannot connect. Values
   compiled into apps are extractable; use scoped/short-lived TURN credentials
   from a trusted backend for production rather than a permanent shared secret.
4. Allow camera and microphone access. Open a chat and use its call buttons,
   or select a user from Calls > New Call. The other signed-in foreground app
   can accept or decline.

The signaling server validates Firebase ID tokens, authorizes each call against
its bound sockets, and relays offers, answers and ICE. It times out unanswered
calls and cleans up on disconnect. Run `npm --prefix server test` for signaling
integration tests. A production deployment needs a real two-device media test,
TURN deployment, HTTPS and its own monitoring and abuse controls.
