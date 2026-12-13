# GROUP CALL ARCHITECTURE (SFU MEDIASOUP)

For multi-party group voice and video calls (3+ participants), Postgram implements a self-hosted Selective Forwarding Unit (SFU) architecture using **mediasoup**.

---

## Architecture Flow
1. **Room Creation**: Client sends `room:create` to the Node.js signaling server. The server initializes a `mediasoup` Router.
2. **Transport Negotiation**: Participants join via `room:join`, establishing WebRTC SendTransports and RecvTransports.
3. **Producers & Consumers**:
   - Each client produces audio/video tracks (`room:producer_created`).
   - Other room participants consume those media streams (`room:consumer_created`).
4. **Host Controls & Permissions**: Moderators can remove participants or terminate rooms (`room:end`) with server-side authorization checks.
