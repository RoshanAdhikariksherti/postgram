# Postgram (React Web)

Postgram is a modern social media web application rewritten from the original **Flutter** (`RoshanAdhikariksherti/postgram`) repository into **React 19 + TypeScript + Vite + Tailwind CSS v4**.

## Features Ported

- **Feed & Stories**: Multi-tab feed (`For You`, `Following`, `Trending`, `Polls`, `Channels`, `Latest`), polls with live voting, quote posts, drafts, scheduled posts, pinned posts, hashtags/mentions, comments, bookmarks, story rail, and full-screen story viewer.
- **Reels**: Vertical short-form feed with likes, bookmarks, audio metadata, and creator modal.
- **Live Streaming**: Live discovery, interactive chat, visual effects, and the 16-item virtual gift catalog.
- **Direct Messages**: Conversations, text and voice-note placeholders, replies, emoji reactions, message deletion, and disappearing message toggles.
- **Discovery**: Trending topics, instant search across users/posts/hashtags with recent search history, and notification center.
- **Social Hubs**: Groups (public/private with optional approval), Channels, and Communities with creation flows.
- **Shop & Market**: Product catalog, category filters, seller listings, shopping cart, and order history.
- **Profile & Settings**: Editable profiles, follow/close-friend controls, highlights, Light / Dark / OLED theme modes, dynamic accent colors, and data reset.
- **Brand Identity**: Preserves the official Postgram violet palette (`#6425ED`, `#713BEE`, `#8E54FF`), Light (`#F5F3FC`), Dark (`#151426`), and OLED (`#000000`) modes with `DM Sans` typography.

## Local Persistence & Optional Firebase

State persists locally in the browser via `localStorage` (`postgram_web_state_v1`) so every interactive flow works immediately out of the box.

Optional Firebase client wiring is prepared in `src/lib/firebase.ts` using Vite environment variables:

- `VITE_FIREBASE_API_KEY`
- `VITE_FIREBASE_AUTH_DOMAIN`
- `VITE_FIREBASE_PROJECT_ID`
- `VITE_FIREBASE_STORAGE_BUCKET`
- `VITE_FIREBASE_MESSAGING_SENDER_ID`
- `VITE_FIREBASE_APP_ID`

## Stubbed / Simulated Capabilities

- Live WebRTC/SFU video streaming and camera capture
- Real payment checkout processing
- Server-side push notifications and remote Firebase Auth/Firestore sync

## Development

```bash
npm install
npm run dev
npm run lint
npm run build
```

The development server runs on port `3000`.
