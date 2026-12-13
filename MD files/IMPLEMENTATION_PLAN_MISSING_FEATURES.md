# Postgram - Missing Features Implementation Plan

## Overview

This document outlines the implementation plan for all missing features identified in the Postgram application. Each feature is categorized by priority and includes technical specifications, database schema, and implementation steps.

---

## 📋 Feature Status

### ✅ Completed Features
- [x] Design System (Colors, Typography, Spacing, Themes)
- [x] Test Account Setup (test@postgram.com / 12345678)
- [x] Emulator Support
- [x] Bug Fixes (Row overflow, etc.)

### ❌ Missing Features (To Be Implemented)

---

## 🎯 Priority 1: Media Features

### 1. Reels (Vertical Video Feed)

**Status**: ✅ IN PROGRESS - Implementation Started

#### Description
Short-form vertical videos (15-60 seconds) with full-screen playback, similar to TikTok/Instagram Reels.

#### Files Created
- ✅ `lib/features/reels/models/reel_model.dart`
- ✅ `lib/features/reels/repositories/reel_repository.dart`
- ✅ `lib/features/reels/services/reel_service.dart`
- ✅ `lib/features/reels/cubits/reels_cubit.dart`
- ✅ `lib/features/reels/screens/reels_screen.dart`
- ✅ `lib/features/reels/widgets/reel_player_widget.dart`

#### Technical Requirements
- ✅ Video upload to Firebase Storage
- ✅ Firestore data structure
- ✅ Vertical swipe navigation
- ✅ Video player with controls
- ✅ Like, comment, share, save actions
- ✅ View count tracking
- ✅ Trending algorithm (basic)

#### Database Schema
```javascript
// reels collection
{
  id: string,
  creatorId: string,
  videoUrl: string,
  thumbnailUrl: string,
  caption: string,
  hashtags: string[],
  mentions: string[],
  musicId: string?,
  musicName: string?,
  musicArtist: string?,
  duration: number, // seconds
  views: number,
  likes: number,
  comments: number,
  shares: number,
  saves: number,
  isPublic: boolean,
  allowComments: boolean,
  allowDuet: boolean,
  allowRemix: boolean,
  createdAt: timestamp,
  updatedAt: timestamp,
  location: string?,
  privacySetting: 'public' | 'followers' | 'private',
  coverImageUrl: string?
}

// reel_comments collection
{
  id: string,
  reelId: string,
  userId: string,
  text: string,
  likes: number,
  createdAt: timestamp,
  isReply: boolean,
  parentCommentId: string?
}

// reel_likes, reel_saves, reel_views collections
{
  id: string,
  reelId: string,
  userId: string,
  createdAt: timestamp
}
```

#### Features to Complete
- [ ] Reel creation screen with camera integration
- [ ] Video recording and editing
- [ ] Music selection from library
- [ ] Hashtag and mention suggestions
- [ ] Duet/Remix functionality
- [ ] Reels feed algorithm (improved)
- [ ] Reels analytics for creators
- [ ] Reels discovery page
- [ ] Reels search by hashtag/music

#### Dependencies
- `video_player: ^2.8.0`
- `camera: ^0.10.0`
- `path_provider: ^2.1.0`
- `path: ^1.8.0`

---

### 2. Voice Notes (Audio Messages)

**Status**: ⏳ NOT STARTED

#### Description
Send and receive voice messages in chats. Users can record, play, pause, and seek through voice notes.

#### Files to Create
```
lib/features/voice_notes/
├── models/
│   ├── voice_note_model.dart
│   └── voice_note_status.dart
├── repositories/
│   └── voice_note_repository.dart
├── services/
│   ├── voice_note_service.dart
│   └── audio_player_service.dart
├── screens/
│   └── voice_note_player_screen.dart
├── widgets/
│   ├── voice_recorder_widget.dart
│   ├── voice_player_widget.dart
│   └── voice_note_bubble.dart
└── cubits/
    ├── voice_recorder_cubit.dart
    └── voice_player_cubit.dart
```

#### Technical Requirements
- Record audio from microphone
- Play audio with waveform visualization
- Pause/resume playback
- Seek functionality
- Audio compression
- Storage optimization
- Background playback support

#### Database Schema
```javascript
// messages collection (existing) - add voice note support
{
  id: string,
  conversationId: string,
  senderId: string,
  type: 'text' | 'image' | 'video' | 'voice' | 'file',
  // For voice notes:
  audioUrl: string?,
  audioDuration: number?,
  audioWaveform: string?,
  isPlayed: boolean,
  playedAt: timestamp?,
  // ... other fields
}

// voice_notes collection (optional - for metadata)
{
  id: string,
  messageId: string,
  userId: string,
  duration: number,
  waveformData: string,
  isPlayed: boolean,
  createdAt: timestamp
}
```

#### Features
- [ ] Voice note recording in chat
- [ ] Waveform visualization
- [ ] Audio compression (MP3, Opus)
- [ ] Playback controls (play, pause, stop, seek)
- [ ] Background playback
- [ ] Read receipts for voice notes
- [ ] Voice note transcriptions (optional)
- [ ] Speed control (0.5x, 1x, 1.5x, 2x)

#### Dependencies
- `audioplayers: ^5.0.0`
- `record: ^5.0.0`
- `flutter_sound: ^9.0.0` (alternative)
- `waveform: ^0.0.2` (for waveform visualization)
- `just_audio: ^0.9.0`
- `audio_session: ^0.1.0`

---

## 📝 Priority 2: Messaging Features

### 3. Disappearing Messages

**Status**: ⏳ NOT STARTED

#### Description
Messages that automatically delete after a set time (24 hours, 7 days, or custom duration).

#### Files to Create
```
lib/features/disappearing_messages/
├── models/
│   ├── disappearing_message_model.dart
│   └── disappearing_settings.dart
├── repositories/
│   └── disappearing_message_repository.dart
├── services/
│   └── disappearing_message_service.dart
├── screens/
│   └── disappearing_timer_selector.dart
├── widgets/
│   └── disappearing_message_badge.dart
└── cubits/
    └── disappearing_message_cubit.dart
```

#### Technical Requirements
- Set timer for messages (24h, 7d, custom)
- Automatically delete messages from Firestore
- Client-side cleanup
- Visual indicator for disappearing messages
- Option to disable for specific chats

#### Database Schema
```javascript
// conversations collection - add disappearing settings
{
  id: string,
  // ... existing fields
  disappearingMessagesEnabled: boolean,
  disappearingMessageDuration: '24h' | '7d' | 'custom',
  disappearingMessageCustomHours: number?,
  disappearingMessageUpdatedAt: timestamp,
  disappearingMessageUpdatedBy: string
}

// messages collection - add expiration
{
  id: string,
  // ... existing fields
  disappearsAt: timestamp?, // When message should be deleted
  isDisappearing: boolean,
}

// Scheduled Firestore cleanup (Cloud Function)
// Runs daily to delete expired messages
```

#### Features
- [ ] Per-conversation disappearing message settings
- [ ] Timer selection (24h, 7d, custom)
- [ ] Visual timer indicator on messages
- [ ] Warning before messages disappear
- [ ] Option to save specific messages
- [ ] Screenshot detection (optional)
- [ ] Forward restriction for disappearing messages

#### Cloud Function (Required)
```javascript
// scheduledFunctions.js
const functions = require('firebase-functions');
const admin = require('firebase-admin');
admin.initializeApp();

exports.cleanupDisappearingMessages = functions
  .pubsub.schedule('every 24 hours')
  .onRun(async (context) => {
    const now = admin.firestore.FieldValue.serverTimestamp();
    const expiredMessages = await admin.firestore()
      .collection('messages')
      .where('disappearsAt', '<', now)
      .get();

    const batch = admin.firestore().batch();
    expiredMessages.docs.forEach(doc => {
      batch.delete(doc.ref);
    });

    await batch.commit();
    return null;
  });
```

---

### 4. End-to-End Encryption (E2EE)

**Status**: ⏳ NOT STARTED

#### Description
Encrypt messages so only the sender and recipient can read them. Uses industry-standard encryption protocols.

#### Files to Create
```
lib/features/encryption/
├── models/
│   ├── encryption_key_pair.dart
│   ├── encrypted_message.dart
│   └── e2ee_settings.dart
├── repositories/
│   └── encryption_key_repository.dart
├── services/
│   ├── encryption_service.dart
│   ├── key_exchange_service.dart
│   └── secure_storage_service.dart
├── utils/
│   ├── crypto_utils.dart
│   └── message_encryptor.dart
└── cubits/
    └── encryption_cubit.dart
```

#### Technical Requirements
- Generate RSA key pairs for users
- Securely store private keys
- Exchange public keys between users
- Encrypt/decrypt messages using AES
- Message authentication (HMAC)
- Perfect forward secrecy (PFS)

#### Implementation Approach

**Option 1: Signal Protocol (Recommended)**
- Use libsignal-protocol (same as WhatsApp/Signal)
- Double Ratchet algorithm
- Full E2EE with PFS

**Option 2: Custom Implementation (Simpler)**
- RSA for key exchange
- AES-GCM for message encryption
- HMAC for message authentication

#### Database Schema
```javascript
// users collection - add public key
{
  id: string,
  // ... existing fields
  publicKey: string, // Base64 encoded RSA public key
  publicKeyFingerprint: string,
  e2eeEnabled: boolean,
  e2eeKeyCreatedAt: timestamp
}

// conversations collection - add encryption info
{
  id: string,
  // ... existing fields
  isE2EE: boolean,
  sharedSecret: string?, // Encrypted shared secret
  encryptionKeyVersion: number
}

// messages collection - store encrypted content
{
  id: string,
  // ... existing fields
  isEncrypted: boolean,
  encryptedContent: string?,
  encryptionIV: string?, // Initialization vector
  encryptionAuthTag: string?, // Authentication tag
  encryptionVersion: number?
}

// encryption_keys collection
{
  id: string,
  userId: string,
  privateKey: string, // Encrypted with user's password
  publicKey: string,
  createdAt: timestamp,
  expiresAt: timestamp,
  isActive: boolean
}
```

#### Features
- [ ] Enable/disable E2EE per conversation
- [ ] Key verification (fingerprint comparison)
- [ ] Encrypt text messages
- [ ] Encrypt media messages
- [ ] Message integrity verification
- [ ] Security audit logging
- [ ] Key rotation
- [ ] Backup and recovery

#### Dependencies
- `encrypt: ^5.0.0` (for Flutter encryption)
- `pointycastle: ^3.6.0` (crypto library)
- `flutter_secure_storage: ^8.0.0` (secure key storage)
- `libsignal_protocol_dart: ^1.0.0` (optional - Signal protocol)

#### Security Considerations
- Private keys must never leave the device
- Use hardware-backed keystore when available
- Implement secure key backup
- Add rate limiting to prevent brute force attacks
- Validate all inputs to prevent injection

---

## 📞 Priority 3: Call Features

### 5. Call History

**Status**: ⏳ NOT STARTED

#### Description
Track all voice and video calls with timestamps, duration, participants, and call type.

#### Files to Create
```
lib/features/call_history/
├── models/
│   ├── call_history_model.dart
│   └── call_participant_model.dart
├── repositories/
│   └── call_history_repository.dart
├── services/
│   └── call_history_service.dart
├── screens/
│   ├── call_history_screen.dart
│   └── call_details_screen.dart
├── widgets/
│   ├── call_history_item.dart
│   └── call_participant_list.dart
└── cubits/
    └── call_history_cubit.dart
```

#### Database Schema
```javascript
// call_history collection
{
  id: string,
  callId: string,
  initiatedBy: string,
  participants: [
    {
      userId: string,
      joinedAt: timestamp,
      leftAt: timestamp?,
      status: 'joined' | 'left' | 'declined' | 'missed',
      isVideo: boolean
    }
  ],
  callType: 'voice' | 'video' | 'group_voice' | 'group_video',
  status: 'started' | 'ended' | 'missed' | 'declined',
  startTime: timestamp,
  endTime: timestamp?,
  duration: number?, // in seconds
  isGroup: boolean,
  groupId: string?, // For group calls
  recordingUrl: string?, // If call was recorded
  hasRecording: boolean,
  createdAt: timestamp
}

// call_recordings collection (if recording is enabled)
{
  id: string,
  callId: string,
  recordingUrl: string,
  duration: number,
  recordedBy: string,
  recordedAt: timestamp,
  storagePath: string
}
```

#### Features
- [ ] Call history list with filtering
- [ ] Search call history
- [ ] Call details screen
- [ ] Call duration tracking
- [ ] Call recording (with consent)
- [ ] Delete call history
- [ ] Export call history
- [ ] Missed call notifications

---

## 📸 Priority 4: Story Features

### 6. Story Highlights

**Status**: ⏳ NOT STARTED

#### Description
Save important stories to your profile as highlights that don't disappear after 24 hours.

#### Files to Create
```
lib/features/story_highlights/
├── models/
│   ├── story_highlight_model.dart
│   └── highlight_cover_model.dart
├── repositories/
│   └── story_highlight_repository.dart
├── services/
│   └── story_highlight_service.dart
├── screens/
│   ├── story_highlights_screen.dart
│   ├── create_highlight_screen.dart
│   └── highlight_viewer_screen.dart
├── widgets/
│   ├── highlight_circle.dart
│   ├── highlight_cover_editor.dart
│   └── highlight_story_list.dart
└── cubits/
    └── story_highlight_cubit.dart
```

#### Database Schema
```javascript
// story_highlights collection
{
  id: string,
  userId: string,
  name: string,
  coverImageUrl: string,
  coverEmoji: string?,
  coverColor: string?,
  storyIds: string[], // Ordered list of story IDs
  createdAt: timestamp,
  updatedAt: timestamp,
  isPrivate: boolean,
  viewers: string[] // Users who can view this highlight
}

// stories collection (existing) - add highlight info
{
  id: string,
  // ... existing fields
  isHighlighted: boolean,
  highlightId: string?
}
```

#### Features
- [ ] Create highlight from existing stories
- [ ] Create highlight from new story
- [ ] Custom highlight cover (image or color)
- [ ] Highlight name
- [ ] Reorder stories in highlight
- [ ] Remove stories from highlight
- [ ] Delete highlight
- [ ] Highlight privacy settings
- [ ] Highlight viewer list
- [ ] Highlight insights (views, reach)

---

## 📈 Priority 5: Algorithm Features

### 7. Trending Algorithm

**Status**: ⏳ NOT STARTED

#### Description
Algorithm to determine trending content based on engagement, recency, and user preferences.

#### Files to Create
```
lib/features/trending/
├── models/
│   ├── trending_item_model.dart
│   └── trending_category.dart
├── repositories/
│   └── trending_repository.dart
├── services/
│   ├── trending_service.dart
│   └── trending_algorithm.dart
├── screens/
│   ├── trending_screen.dart
│   └── trending_details_screen.dart
├── widgets/
│   ├── trending_item_card.dart
│   └── trending_category_chip.dart
└── cubits/
    └── trending_cubit.dart
```

#### Algorithm Logic

**Basic Trending Score Formula:**
```
trendingScore =
  (likes * 0.4) +
  (comments * 0.3) +
  (shares * 0.5) +
  (saves * 0.8) +
  (views * 0.1) +
  (recentBoost * timeDecay)
```

**Factors:**
1. **Engagement Rate**: Likes, comments, shares, saves
2. **Recency**: Newer posts get a temporary boost
3. **Velocity**: Rate of engagement growth
4. **User Preferences**: Based on user's past interactions
5. **Content Type**: Videos, images, links have different weights
6. **Author Reputation**: Posts from popular users get a boost
7. **Viral Coefficient**: How many users are sharing relative to views

#### Database Schema
```javascript
// trending collection
{
  id: string,
  contentType: 'post' | 'reel' | 'story' | 'user',
  contentId: string,
  category: string?,
  score: number,
  rank: number,
  trendStartTime: timestamp,
  trendEndTime: timestamp?,
  metadata: {
    likes: number,
    comments: number,
    shares: number,
    views: number,
    saves: number
  },
  createdAt: timestamp,
  updatedAt: timestamp
}

// trending_categories collection
{
  id: string,
  name: string,
  description: string,
  icon: string,
  isActive: boolean,
  createdAt: timestamp
}
```

#### Features
- [ ] Trending posts feed
- [ ] Trending by category
- [ ] Trending users (creators)
- [ ] Trending hashtags
- [ ] Trending music (for reels)
- [ ] Personalized trending
- [ ] Trending history
- [ ] Trending notifications

#### Cloud Function (For Real-time Updates)
```javascript
// trendingFunctions.js
exports.updateTrendingScore = functions.firestore
  .document('posts/{postId}')
  .onUpdate(async (change, context) => {
    const newData = change.after.data();
    const oldData = change.before.data();

    // Calculate new score based on engagement changes
    const score = calculateTrendingScore(newData);

    // Update or create trending document
    await admin.firestore().collection('trending').doc(context.params.postId).set({
      contentType: 'post',
      contentId: context.params.postId,
      score: score,
      metadata: {
        likes: newData.likes,
        comments: newData.comments,
        shares: newData.shares,
        views: newData.views,
        saves: newData.saves
      },
      updatedAt: admin.firestore.FieldValue.serverTimestamp()
    });
  });

function calculateTrendingScore(post) {
  const now = new Date();
  const createdAt = post.createdAt.toDate();
  const hoursOld = (now - createdAt) / (1000 * 60 * 60);

  // Time decay: newer posts get more weight
  const timeDecay = Math.exp(-hoursOld / 24);

  // Engagement score
  const engagement =
    (post.likes * 0.4) +
    (post.comments * 0.3) +
    (post.shares * 0.5) +
    (post.saves * 0.8);

  // Velocity: recent engagement growth
  const velocity = post.recentEngagementRate || 0;

  // Final score
  return engagement * timeDecay * (1 + velocity);
}
```

---

## 🔐 Priority 6: Security Features

### 8. Two-Factor Authentication (2FA)

**Status**: ⏳ NOT STARTED

#### Description
Add an extra layer of security by requiring a second factor (SMS, authenticator app, or email) in addition to password.

#### Files to Create
```
lib/features/two_factor_auth/
├── models/
│   ├── two_factor_model.dart
│   ├── two_factor_method.dart
│   └── backup_codes.dart
├── repositories/
│   └── two_factor_repository.dart
├── services/
│   ├── two_factor_service.dart
│   ├── sms_service.dart
│   ├── totp_service.dart
│   └── backup_codes_service.dart
├── screens/
│   ├── setup_2fa_screen.dart
│   ├── verify_2fa_screen.dart
│   ├── backup_codes_screen.dart
│   └── recovery_codes_screen.dart
├── widgets/
│   ├── two_factor_method_selector.dart
│   └── totp_setup_dialog.dart
└── cubits/
    ├── two_factor_cubit.dart
    └── two_factor_verification_cubit.dart
```

#### Implementation Options

**Option 1: TOTP (Time-based One-Time Password)**
- Uses apps like Google Authenticator, Authy
- Standard RFC 6238
- Most secure option

**Option 2: SMS-based**
- Send code via SMS
- Requires phone number verification
- Less secure (SIM swapping attacks)

**Option 3: Email-based**
- Send code via email
- Good fallback option

**Option 4: Backup Codes**
- Generate one-time-use backup codes
- For recovery when primary 2FA is unavailable

#### Database Schema
```javascript
// users collection - add 2FA info
{
  id: string,
  // ... existing fields
  twoFactorEnabled: boolean,
  twoFactorMethods: [
    {
      type: 'totp' | 'sms' | 'email',
      verified: boolean,
      phoneNumber: string?, // For SMS
      email: string?, // For email
      secret: string?, // For TOTP - encrypted
      createdAt: timestamp,
      isDefault: boolean
    }
  ],
  backupCodes: string[], // Encrypted
  backupCodesUsed: number[], // Indices of used codes
  twoFactorSetupAt: timestamp?,
  twoFactorLastUsedAt: timestamp?
}

// two_factor_attempts collection (for security)
{
  id: string,
  userId: string,
  method: string,
  attempts: number,
  lastAttemptAt: timestamp,
  isLocked: boolean,
  lockExpiresAt: timestamp?
}
```

#### Features
- [ ] Enable/disable 2FA
- [ ] Setup TOTP (Google Authenticator)
- [ ] Setup SMS 2FA
- [ ] Setup Email 2FA
- [ ] Generate backup codes
- [ ] Verify 2FA during login
- [ ] Remember this device (trusted devices)
- [ ] Rate limiting for 2FA attempts
- [ ] Recovery options
- [ ] 2FA for sensitive actions (password change, etc.)

#### Dependencies
- `otp: ^3.1.0` (for TOTP generation/verification)
- `qr: ^3.0.0` (for TOTP QR code)
- `flutter_sms: ^2.3.0` (optional - for SMS)
- `firebase_auth: ^4.0.0` (phone auth)
- `encrypt: ^5.0.0` (for secret encryption)

#### Security Considerations
- Rate limit 2FA attempts (5 attempts, then lockout)
- Encrypt TOTP secrets at rest
- Use secure random for secret generation
- Validate phone numbers and emails
- Implement proper error messages (don't reveal which factor failed)

---

### 9. Sessions Management

**Status**: ⏳ NOT STARTED

#### Description
View and manage all active sessions (devices) where the user is logged in. Allow remote logout from other devices.

#### Files to Create
```
lib/features/sessions/
├── models/
│   ├── session_model.dart
│   └── device_info.dart
├── repositories/
│   └── session_repository.dart
├── services/
│   ├── session_service.dart
│   └── device_info_service.dart
├── screens/
│   ├── sessions_screen.dart
│   └── session_details_screen.dart
├── widgets/
│   ├── session_item.dart
│   └── active_sessions_list.dart
└── cubits/
    └── sessions_cubit.dart
```

#### Database Schema
```javascript
// user_sessions collection
{
  id: string,
  userId: string,
  deviceId: string,
  deviceType: 'mobile' | 'tablet' | 'web' | 'desktop',
  deviceName: string,
  deviceModel: string,
  os: string,
  osVersion: string,
  ipAddress: string,
  location: {
    city: string,
    country: string,
    timezone: string
  },
  userAgent: string,
  lastActiveAt: timestamp,
  createdAt: timestamp,
  isCurrent: boolean,
  isActive: boolean
}

// session_tokens collection
{
  id: string,
  sessionId: string,
  token: string, // Encrypted
  expiresAt: timestamp,
  createdAt: timestamp,
  isRevoked: boolean,
  revokedAt: timestamp?,
  revokedBy: string?
}

// users collection - add last activity
{
  id: string,
  // ... existing fields
  lastActiveAt: timestamp,
  lastActiveDevice: string,
  lastActiveIP: string,
  activeSessions: number
}
```

#### Features
- [ ] List all active sessions
- [ ] Session details (device info, location, last active)
- [ ] Current session indicator
- [ ] End session (logout from other devices)
- [ ] End all other sessions
- [ ] Session notifications (new login from unknown device)
- [ ] Device recognition (mark as trusted)
- [ ] Session timeout settings
- [ ] IP whitelist/blacklist

#### Security Considerations
- Store minimal device information
- Encrypt sensitive data
- Implement proper authentication for session management
- Log all session management actions
- Rate limit session creation

---

## 📊 Implementation Timeline

### Phase 1: Core Features (Week 1-2)
- [x] Reels feature (in progress)
- [ ] Voice Notes
- [ ] Call History

### Phase 2: Security Features (Week 3-4)
- [ ] Disappearing Messages
- [ ] End-to-End Encryption
- [ ] Two-Factor Authentication
- [ ] Sessions Management

### Phase 3: Social Features (Week 5-6)
- [ ] Story Highlights
- [ ] Trending Algorithm

### Phase 4: Polish & Testing (Week 7-8)
- [ ] Integration testing
- [ ] Performance optimization
- [ ] UI/UX polish
- [ ] Bug fixes
- [ ] Documentation

---

## 🛠️ Technical Dependencies

### Flutter Packages to Add

```yaml
# Media
video_player: ^2.8.0
camera: ^0.10.0
path_provider: ^2.1.0
path: ^1.8.0
audioplayers: ^5.0.0
record: ^5.0.0
flutter_sound: ^9.0.0
waveform: ^0.0.2
just_audio: ^0.9.0
audio_session: ^0.1.0

# Security
encrypt: ^5.0.0
pointycastle: ^3.6.0
flutter_secure_storage: ^8.0.0
libsignal_protocol_dart: ^1.0.0
otp: ^3.1.0
qr: ^3.0.0

# UI
flutter_svg: ^2.0.0
cached_network_image: ^3.3.0
shimmer: ^3.0.0
pull_to_refresh: ^2.0.0
provider: ^6.1.0
```

### Firebase Services to Enable
- [x] Authentication
- [x] Firestore
- [x] Storage
- [x] Cloud Functions
- [ ] App Check (for security)
- [ ] Crashlytics
- [ ] Performance Monitoring
- [ ] Remote Config (optional - for feature flags)

---

## 📁 Project Structure

```
lib/
├── core/
│   ├── design_system/
│   ├── models/
│   ├── services/
│   ├── utils/
│   └── config/
│
├── features/
│   ├── reels/                    ✅ IN PROGRESS
│   │   ├── models/
│   │   ├── repositories/
│   │   ├── services/
│   │   ├── cubits/
│   │   ├── screens/
│   │   └── widgets/
│   │
│   ├── voice_notes/              ⏳ NOT STARTED
│   │   ├── models/
│   │   ├── repositories/
│   │   ├── services/
│   │   ├── cubits/
│   │   ├── screens/
│   │   └── widgets/
│   │
│   ├── disappearing_messages/   ⏳ NOT STARTED
│   │   ├── models/
│   │   ├── repositories/
│   │   ├── services/
│   │   ├── cubits/
│   │   ├── screens/
│   │   └── widgets/
│   │
│   ├── encryption/               ⏳ NOT STARTED
│   │   ├── models/
│   │   ├── repositories/
│   │   ├── services/
│   │   ├── utils/
│   │   └── cubits/
│   │
│   ├── call_history/             ⏳ NOT STARTED
│   │   ├── models/
│   │   ├── repositories/
│   │   ├── services/
│   │   ├── cubits/
│   │   ├── screens/
│   │   └── widgets/
│   │
│   ├── story_highlights/         ⏳ NOT STARTED
│   │   ├── models/
│   │   ├── repositories/
│   │   ├── services/
│   │   ├── cubits/
│   │   ├── screens/
│   │   └── widgets/
│   │
│   ├── trending/                 ⏳ NOT STARTED
│   │   ├── models/
│   │   ├── repositories/
│   │   ├── services/
│   │   ├── cubits/
│   │   ├── screens/
│   │   └── widgets/
│   │
│   ├── two_factor_auth/          ⏳ NOT STARTED
│   │   ├── models/
│   │   ├── repositories/
│   │   ├── services/
│   │   ├── cubits/
│   │   ├── screens/
│   │   └── widgets/
│   │
│   └── sessions/                 ⏳ NOT STARTED
│       ├── models/
│       ├── repositories/
│       ├── services/
│       ├── cubits/
│       ├── screens/
│       └── widgets/
│
├── shared/
│   ├── widgets/
│   ├── utils/
│   └── constants/
│
└── main.dart
```

---

## 🎯 Next Steps

1. **Continue Reels Implementation**
   - Complete reel creation screen
   - Add video recording and editing
   - Add music selection
   - Test on iOS and Android

2. **Implement Voice Notes**
   - Create audio recording/playback functionality
   - Add waveform visualization
   - Integrate with messaging

3. **Implement Disappearing Messages**
   - Add timer settings
   - Create cloud function for cleanup
   - Add visual indicators

4. **Implement E2EE**
   - Research encryption libraries
   - Implement key exchange
   - Add message encryption/decryption

5. **Implement Call History**
   - Create call tracking service
   - Add call history UI
   - Integrate with WebRTC

6. **Implement Story Highlights**
   - Add highlight creation
   - Create highlight viewer
   - Add privacy controls

7. **Implement Trending Algorithm**
   - Create scoring algorithm
   - Add cloud functions for updates
   - Create trending UI

8. **Implement 2FA**
   - Add TOTP setup
   - Integrate with login
   - Add recovery options

9. **Implement Sessions Management**
   - Track active sessions
   - Create session management UI
   - Add remote logout

---

## 📞 Need Clarification?

For each feature, I need to know:

1. **Reels**:
   - Maximum video duration? (15s, 30s, 60s, custom?)
   - Maximum video size?
   - Supported video formats?
   - Music library integration? (Internal, Spotify, etc.)

2. **Voice Notes**:
   - Maximum recording duration?
   - Audio quality settings?
   - Waveform visualization required?

3. **Disappearing Messages**:
   - Default timer? (24h, 7d)
   - Custom timer options?
   - Screenshot prevention?

4. **E2EE**:
   - Which encryption protocol? (Signal, custom)
   - Key backup strategy?
   - Device trust management?

5. **Call History**:
   - Record calls? (With consent)
   - Storage limits?
   - Export options?

6. **Story Highlights**:
   - Maximum stories per highlight?
   - Cover image requirements?
   - Privacy options?

7. **Trending Algorithm**:
   - Update frequency? (Real-time, hourly, daily)
   - Categories? (Posts, Reels, Users, Hashtags)
   - Personalization level?

8. **2FA**:
   - Which methods? (TOTP, SMS, Email)
   - Required or optional?
   - Backup code count?

9. **Sessions Management**:
   - Maximum active sessions?
   - Session timeout?
   - New device notifications?

Please confirm these details so I can continue with the implementation!
