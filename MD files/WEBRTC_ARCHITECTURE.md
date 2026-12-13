# WEBRTC CALLING ARCHITECTURE

## Overview

Postgram implements a dual-mode WebRTC architecture:
1. **1-on-1 Voice & Video Calls**: Direct Peer-to-Peer (P2P) WebRTC connections with TURN relay fallback.
2. **Multi-Party Group Calls**: Selective Forwarding Unit (SFU) architecture using self-hosted `mediasoup`.

---

## 1-on-1 Call Lifecycle & State Machine

```
+--------+   initiate   +----------+   incoming   +---------+
|  IDLE  | ------------>| OUTGOING | ------------>| RINGING |
+--------+              +----------+              +----+----+
    ^                                                  |
    |                     accept                       |
    |       +------------------------------------------+
    |       |
    v       v
+---------------+  sdp/ice offer & answer  +-----------+
| CONNECTING    | ------------------------>| CONNECTED |
+---------------+                          +-----+-----+
    |                                            |
    +-------------- end / reject ----------------+
```

### Call States
- `IDLE`: No active call session.
- `OUTGOING`: Caller initiated outgoing call request.
- `RINGING`: Receiver device alerting with incoming overlay.
- `CONNECTING`: WebRTC SDP negotiation & ICE candidate gathering in progress.
- `CONNECTED`: Media tracks attached and streaming.
- `ENDED`: Session terminated and hardware tracks disposed.

---

## SFU Group Calling (mediasoup)

For group calls with 3 or more participants, Postgram routes media through `mediasoup`:
- **Transports**: Each client creates a WebRTC SendTransport (for outgoing mic/camera) and a RecvTransport (for receiving other participants' media).
- **Producers**: Audio/video tracks produced by a participant.
- **Consumers**: Media streams consumed by other room members.
