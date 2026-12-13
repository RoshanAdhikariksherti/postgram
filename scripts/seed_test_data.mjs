// ─────────────────────────────────────────────────────────────────────────────
// Postgram — seed the TEST ACCOUNT + demo data into the Firebase Emulator Suite.
//
//   Test account:  test@postgram.com  /  12345678  (username: @testgram)
//   Demo friend:   demo@postgram.com  /  12345678  (username: @demogram)
//
// Run (from the project root):
//   firebase emulators:exec --only auth,firestore "node scripts/seed_test_data.mjs"
//
// or start emulators once and then:
//   firebase emulators:start   # in one terminal
//   node scripts/seed_test_data.mjs   # in another (env vars set manually):
//   FIREBASE_AUTH_EMULATOR_HOST=localhost:9099 \
//   FIRESTORE_EMULATOR_HOST=localhost:8081 \
//   node scripts/seed_test_data.mjs
//
// Then run the app against the emulators:
//   flutter run -d chrome --dart-define=USE_FIREBASE_EMULATOR=true
// and tap "Use test account" on the login screen.
// ─────────────────────────────────────────────────────────────────────────────
import admin from 'firebase-admin';

const PROJECT_ID = process.env.GCLOUD_PROJECT || 'postgram-51dc3';

if (!process.env.FIREBASE_AUTH_EMULATOR_HOST || !process.env.FIRESTORE_EMULATOR_HOST) {
  console.error('✘ Emulator env vars missing. Run via:');
  console.error('  firebase emulators:exec --only auth,firestore "node scripts/seed_test_data.mjs"');
  process.exit(1);
}

admin.initializeApp({ projectId: PROJECT_ID });
const auth = admin.auth();
const db = admin.firestore();

const TEST = { email: 'test@postgram.com', password: '12345678', username: 'testgram', displayName: 'Postgram Test Account' };
const DEMO = { email: 'demo@postgram.com', password: '12345678', username: 'demogram', displayName: 'Demo User' };

async function ensureUser(u, bio) {
  let user;
  try {
    user = await auth.getUserByEmail(u.email);
    console.log(`ℹ Auth user ${u.email} already exists (uid=${user.uid})`);
  } catch {
    user = await auth.createUser({
      email: u.email,
      password: u.password,
      displayName: u.displayName,
      emailVerified: true,
    });
    console.log(`✔ Created Auth user ${u.email} (uid=${user.uid})`);
  }
  const now = new Date().toISOString();
  const profile = {
    uid: user.uid,
    email: u.email,
    username: u.username,
    displayName: u.displayName,
    photoUrl: `https://i.pravatar.cc/150?u=${u.username}`,
    coverUrl: null,
    bio,
    location: 'Test Lab',
    website: null,
    isVerified: false,
    isPrivate: false,
    isDeactivated: false,
    followersCount: 0,
    followingCount: 0,
    postsCount: 0,
    createdAt: now,
  };
  await db.collection('users').doc(user.uid).set(profile, { merge: true });
  await db.collection('usernames').doc(u.username).set({ uid: user.uid }, { merge: true });
  console.log(`✔ Firestore profile + username @${u.username} ready`);
  return { uid: user.uid, profile };
}

const iso = (d) => d.toISOString();
const hoursAgo = (h) => new Date(Date.now() - h * 3600 * 1000);

async function main() {
  console.log(`==> Seeding emulators for project "${PROJECT_ID}" ...`);

  const test = await ensureUser(TEST, 'Official Postgram test account — used for automated testing. 🧪');
  const demo = await ensureUser(DEMO, 'I am the demo friend for testing chats & follows 👋');

  // ── Social graph: demo follows test ───────────────────────────────────────
  await db.collection('users').doc(test.uid).collection('followers').doc(demo.uid).set({
    uid: demo.uid, username: demo.profile.username, displayName: demo.profile.displayName,
    photoUrl: demo.profile.photoUrl, createdAt: iso(new Date()),
  });
  await db.collection('users').doc(demo.uid).collection('following').doc(test.uid).set({
    uid: test.uid, username: test.profile.username, displayName: test.profile.displayName,
    photoUrl: test.profile.photoUrl, createdAt: iso(new Date()),
  });
  await db.collection('users').doc(test.uid).update({ followersCount: 1 });
  await db.collection('users').doc(demo.uid).update({ followingCount: 1 });

  // ── Posts ─────────────────────────────────────────────────────────────────
  const posts = [
    {
      content: 'Welcome to Postgram! 🚀 This is the seeded test account — like, comment, repost and bookmark this post to test the feed. #Postgram #Testing @demogram',
      hashtags: ['#Postgram', '#Testing'], mentions: ['@demogram'], likesCount: 3, commentsCount: 1, repostsCount: 1, viewsCount: 42,
      createdAt: hoursAgo(2),
    },
    {
      content: 'What should we build next in Postgram? Vote in this poll! 📊 #poll #community',
      hashtags: ['#poll', '#community'], mentions: [], pollOptions: ['Reels', 'Spaces', 'Secret chats', 'Mini programs'],
      likesCount: 7, commentsCount: 0, repostsCount: 0, viewsCount: 55, createdAt: hoursAgo(5),
    },
    {
      content: 'Scheduled post demo — this one was scheduled for later ⏰ #schedule',
      hashtags: ['#schedule'], mentions: [], isDraft: false, scheduledFor: new Date(Date.now() + 3600 * 1000),
      likesCount: 0, commentsCount: 0, repostsCount: 0, viewsCount: 3, createdAt: hoursAgo(26),
    },
  ];
  for (const p of posts) {
    const ref = db.collection('posts').doc();
    await ref.set({
      id: ref.id,
      authorUid: test.uid,
      authorUsername: test.profile.username,
      authorDisplayName: test.profile.displayName,
      authorPhotoUrl: test.profile.photoUrl,
      authorIsVerified: false,
      content: p.content,
      mediaUrls: p.content.includes('📊') ? ['https://picsum.photos/seed/postgram1/800/450'] : [],
      videoUrl: null,
      pollOptions: p.pollOptions
        ? p.pollOptions.map((t) => ({ text: t, votes: 0, voterUids: [] }))
        : null,
      hashtags: p.hashtags, mentions: p.mentions, location: null,
      isDraft: p.isDraft ?? false,
      scheduledFor: p.scheduledFor ? iso(p.scheduledFor) : null,
      originalPostId: null,
      likesCount: p.likesCount, commentsCount: p.commentsCount,
      repostsCount: p.repostsCount, viewsCount: p.viewsCount,
      isPinned: false, likedByUids: [demo.uid], repostedByUids: [],
      createdAt: iso(p.createdAt),
    });
    console.log(`✔ Seeded post ${ref.id}`);
  }
  await db.collection('users').doc(test.uid).update({ postsCount: posts.length });

  // ── Comment on the first post ─────────────────────────────────────────────
  const firstPost = (await db.collection('posts').orderBy('createdAt').limit(1).get()).docs[0];
  const commentRef = db.collection('posts').doc(firstPost.id).collection('comments').doc();
  await commentRef.set({
    id: commentRef.id, postId: firstPost.id, authorUid: demo.uid,
    authorUsername: demo.profile.username, authorDisplayName: demo.profile.displayName,
    authorPhotoUrl: demo.profile.photoUrl, content: 'Great first post! Testing comments works ✅',
    likesCount: 1, likedByUids: [test.uid], parentCommentId: null,
    replyCount: 0, createdAt: iso(hoursAgo(1)),
  });

  // ── Story (24h) ────────────────────────────────────────────────────────────
  const storyRef = db.collection('stories').doc();
  await storyRef.set({
    id: storyRef.id, authorUid: test.uid, authorUsername: test.profile.username,
    authorDisplayName: test.profile.displayName, authorPhotoUrl: test.profile.photoUrl,
    mediaUrl: 'https://picsum.photos/seed/postgramstory/720/1280',
    mediaType: 'image', caption: 'Testing stories from the test account 📸',
    viewerUids: [demo.uid], createdAt: iso(new Date()), expiresAt: iso(new Date(Date.now() + 24 * 3600 * 1000)),
  });
  console.log(`✔ Seeded story ${storyRef.id}`);

  // ── Group, Channel, Community ─────────────────────────────────────────────
  const groupRef = db.collection('groups').doc();
  await groupRef.set({
    id: groupRef.id, name: 'Postgram Testers', description: 'Group to test group chat features',
    photoUrl: null, ownerUid: test.uid, adminUids: [test.uid], memberUids: [test.uid, demo.uid],
    inviteLink: `https://postgram.app/invite/${groupRef.id}`, lastMessage: 'Welcome to the group!',
    lastMessageTime: iso(new Date()), createdAt: iso(new Date()),
  });
  const channelRef = db.collection('channels').doc();
  await channelRef.set({
    id: channelRef.id, name: 'Postgram Announcements', channelUsername: 'postgram_news',
    description: 'Official test channel', photoUrl: null, ownerUid: test.uid, adminUids: [test.uid],
    subscribersCount: 1, isPrivate: false, createdAt: iso(new Date()),
  });
  await db.collection('channels').doc(channelRef.id).collection('subscribers').doc(demo.uid).set({ uid: demo.uid });
  const communityRef = db.collection('communities').doc();
  await communityRef.set({
    id: communityRef.id, name: 'Flutter & Firebase', description: 'Community for Flutter devs on Postgram',
    bannerUrl: null, ownerUid: test.uid, moderatorUids: [test.uid], memberUids: [test.uid, demo.uid],
    topics: ['flutter', 'firebase', 'webrtc'], isPrivate: false, createdAt: iso(new Date()),
  });
  console.log('✔ Seeded group, channel, community');

  // ── Conversation between test and demo + messages ─────────────────────────
  const convId = [test.uid, demo.uid].sort().join('_');
  await db.collection('conversations').doc(convId).set({
    participants: [test.uid, demo.uid],
    lastMessage: 'See you in the group call! 📞',
    lastMessageTime: iso(new Date()),
    updatedAt: iso(new Date()),
    createdAt: iso(new Date()),
  });
  const m1 = db.collection('conversations').doc(convId).collection('messages').doc();
  await m1.set({
    id: m1.id, conversationId: convId, senderUid: demo.uid,
    senderUsername: demo.profile.username, senderDisplayName: demo.profile.displayName,
    senderPhotoUrl: demo.profile.photoUrl, content: 'Hey! This is a test message 👋',
    type: 'text', mediaUrl: null, fileName: null, fileSize: null,
    latitude: null, longitude: null, replyToMessageId: null, replyToText: null,
    reactions: {}, readByUids: [demo.uid, test.uid], isEdited: false, isDeleted: false,
    createdAt: iso(hoursAgo(1)),
  });
  const m2 = db.collection('conversations').doc(convId).collection('messages').doc();
  await m2.set({
    id: m2.id, conversationId: convId, senderUid: test.uid,
    senderUsername: test.profile.username, senderDisplayName: test.profile.displayName,
    senderPhotoUrl: test.profile.photoUrl, content: 'Hi! Replying from the test account ✅',
    type: 'text', mediaUrl: null, fileName: null, fileSize: null,
    latitude: null, longitude: null, replyToMessageId: m1.id, replyToText: 'Hey! This is a test message 👋',
    reactions: { [demo.uid]: '❤️' }, readByUids: [test.uid], isEdited: false, isDeleted: false,
    createdAt: iso(new Date()),
  });
  console.log(`✔ Seeded conversation ${convId} with 2 messages`);

  // ── Notifications for the test account ────────────────────────────────────
  const notifRef = db.collection('notifications').doc();
  await notifRef.set({
    id: notifRef.id, targetUid: test.uid, actorUid: demo.uid,
    actorUsername: demo.profile.username, actorDisplayName: demo.profile.displayName,
    actorPhotoUrl: demo.profile.photoUrl, type: 'follow', postId: null,
    previewText: null, isRead: false, createdAt: iso(new Date()),
  });
  const notif2 = db.collection('notifications').doc();
  await notif2.set({
    id: notif2.id, targetUid: test.uid, actorUid: demo.uid,
    actorUsername: demo.profile.username, actorDisplayName: demo.profile.displayName,
    actorPhotoUrl: demo.profile.photoUrl, type: 'message', postId: null,
    previewText: 'Hey! This is a test message 👋', isRead: false, createdAt: iso(new Date()),
  });
  console.log('✔ Seeded notifications');

  console.log('\n✅ Seeding complete! Test credentials:');
  console.log('   test account: test@postgram.com / 12345678  (@testgram)');
  console.log('   demo friend:  demo@postgram.com / 12345678  (@demogram)');
  console.log('\nRun the app with:');
  console.log('   flutter run -d chrome --dart-define=USE_FIREBASE_EMULATOR=true');
  console.log('and tap "Use test account" on the login screen.\n');
}

main().then(() => process.exit(0)).catch((e) => { console.error('✘ Seed failed:', e); process.exit(1); });
