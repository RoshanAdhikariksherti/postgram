# POSTGRAM SYSTEM ARCHITECTURE

## Overview

Postgram is architected as a hybrid cloud platform:
1. **Primary Backend & Data Persistence**: Firebase (Authentication, Cloud Firestore, FCM Cloud Messaging, Cloud Functions); Cloudinary stores all new uploaded media.
2. **Real-Time Communication & SFU Media Routing**: Handled by a custom Node.js + TypeScript WebRTC signaling server and self-hosted `mediasoup` SFU server.
3. **Cross-Platform Client**: Built with Flutter & Riverpod, featuring responsive layouts for Mobile, Tablet, and Desktop Web.

---

## Component Architecture

```
+-----------------------------------------------------------------------+
|                 FLUTTER CROSS-PLATFORM CLIENT                         |
|  Material 3 Responsive UI | Riverpod Providers | GoRouter Navigation  |
+-----------------------------------+-----------------------------------+
                                    |
            +-----------------------+-----------------------+
            |                                               |
            v                                               v
+-----------------------+                       +-----------------------+
|   FIREBASE BACKEND    |                       | CUSTOM WEBRTC BACKEND |
|  - Firebase Auth      |                       |  - Node.js + TS Server|
|  - Cloud Firestore    |                       |  - Socket.IO Signaling|
|  - Cloudinary Media   |                       |  - mediasoup SFU      |
|  - Cloud Messaging    |                       |  - coturn STUN/TURN   |
+-----------------------+                       +-----------------------+
```

---

## Key Data Flow Policies
- **Authentication**: Clients authenticate with Firebase Auth and present Firebase ID tokens to the Node.js signaling WebSocket server.
- **Feeds & Posts**: Posts are created in Cloud Firestore with cursor pagination. New images, video and audio uploads go directly to Cloudinary.
- **1-on-1 Voice/Video Calling**: Peer-to-peer WebRTC connections established via WebSocket SDP/ICE candidate exchange.
- **Group Voice/Video Calling**: Multi-party rooms negotiated through the self-hosted `mediasoup` SFU server to ensure scalable bandwidth distribution.
