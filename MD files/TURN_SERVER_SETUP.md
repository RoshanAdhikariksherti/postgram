# COTURN STUN/TURN INFRASTRUCTURE & DEPLOYMENT SPECIFICATION

Postgram utilizes a production-grade **coturn** server for STUN and TURN relay connectivity across restrictive NATs and firewalls.

---

## 1. Core Features & Architecture
- **STUN & TURN Support**: STUN binding requests, TURN over UDP (`:3478`), TURN over TCP (`:3478`), and TURN over TLS (`:5349`).
- **Time-Limited Credentials & Dynamic Rotation**: Credentials are dynamically generated via HMAC-SHA1 time-expiring tokens (`server/src/turn/turn_auth.ts`). **TURN secrets are NEVER hardcoded inside Flutter applications.**
- **Relay Fallback**: Automatically falls back to relay when direct P2P (UDP hole punching) is blocked by symmetric NATs.

---

## 2. Firewall Port Requirements
To ensure uninterrupted TURN relay connectivity, open the following ports on your cloud firewall / security group:
- `3478/UDP`: STUN & TURN UDP listener port
- `3478/TCP`: TURN TCP listener port
- `5349/TCP`: TURN over TLS listener port
- `49152-65535/UDP`: TURN media relay allocation port range

---

## 3. Production Configuration (`/etc/turnserver.conf`)
```ini
# Listening Ports
listening-port=3478
tls-listening-port=5349

# Server Identity & Realm
realm=coturn.postgram.app
server-name=postgram-turn-relay-01

# External IP of VPS
external-ip=YOUR_PUBLIC_SERVER_IP

# Security & Authentication (Time-Limited REST API / HMAC)
lt-cred-mech
use-auth-secret
static-auth-secret=postgram_secure_turn_secret

# Performance & Logging
fingerprint
no-multicast-peers
no-cli
verbose
```

---

## 4. Connectivity & Network Testing Plan
Verify WebRTC and TURN relay connectivity across scenarios:
1. **Same Wi-Fi**: Verifies local candidate exchange and STUN latency.
2. **Different Wi-Fi**: Verifies server reflexive candidate exchange.
3. **Mobile Data (4G/5G)**: Verifies carrier-grade NAT traversal.
4. **Restrictive NAT (Symmetric Firewall)**: Verifies successful TURN relay allocation (`turn:...` relay fallback).
5. **Network Switching (Wi-Fi <-> Cellular)**: Verifies ICE restart and reconnection signaling events (`call:reconnect`).
6. **TURN Relay Verification**: Inspect chrome://webrtc-internals to confirm `relay` candidate pairs (`typ relay`) are actively relaying packets.
