/// Test Account Setup Script for Postgram
///
/// This script creates a test account (test@postgram.com / 12345678)
/// for testing purposes.
///
/// Run with: dart run test/create_test_account.dart

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:postgram/firebase_options.dart';

Future<void> main() async {
  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  final auth = FirebaseAuth.instance;
  final firestore = FirebaseFirestore.instance;

  const email = 'test@postgram.com';
  const password = '12345678';
  const displayName = 'Test User';
  const username = 'testuser';

  try {
    // Check if user already exists
    final userQuery = await firestore
        .collection('users')
        .where('email', isEqualTo: email)
        .limit(1)
        .get();

    if (userQuery.docs.isNotEmpty) {
      print('✅ Test account already exists!');
      print('   Email: $email');
      print('   Password: $password');
      print('   UID: ${userQuery.docs.first.id}');
      return;
    }

    // Create user with email/password
    print('🔥 Creating test account...');
    final userCredential = await auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    final user = userCredential.user!;
    print('✅ User created: ${user.uid}');

    // Create user profile in Firestore
    final profileData = {
      'uid': user.uid,
      'email': email,
      'displayName': displayName,
      'username': username,
      'bio': 'Test account for Postgram',
      'photoUrl': null,
      'coverUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'isVerified': true,
      'isPrivate': false,
      'followersCount': 0,
      'followingCount': 0,
      'postsCount': 0,
    };

    await firestore.collection('users').doc(user.uid).set(profileData);
    print('✅ User profile created in Firestore');

    // Reserve username
    await firestore.collection('usernames').doc(username.toLowerCase()).set({
      'uid': user.uid,
      'reservedAt': FieldValue.serverTimestamp(),
    });
    print('✅ Username reserved: $username');

    // Create demo data
    print('📝 Creating demo data...');
    await _createDemoPosts(firestore, user.uid);
    await _createDemoFollowers(firestore, user.uid);

    print('\n✅ Test account setup complete!');
    print('   Email: $email');
    print('   Password: $password');
    print('   Username: $username');
    print('   UID: ${user.uid}');

  } catch (e) {
    print('❌ Error creating test account: $e');
    rethrow;
  }
}

Future<void> _createDemoPosts(FirebaseFirestore firestore, String userId) async {
  final demoPosts = [
    {
      'authorUid': userId,
      'content': 'Hello Postgram! This is my first test post. 🚀',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'likesCount': 0,
      'commentsCount': 0,
      'repostsCount': 0,
      'viewsCount': 0,
      'bookmarksCount': 0,
      'isPublic': true,
      'hashtags': ['#test', '#postgram', '#hello'],
    },
    {
      'authorUid': userId,
      'content': 'Testing the social features of Postgram. This app is amazing! ❤️',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'likesCount': 5,
      'commentsCount': 2,
      'repostsCount': 1,
      'viewsCount': 10,
      'bookmarksCount': 1,
      'isPublic': true,
      'hashtags': ['#social', '#app', '#testing'],
    },
  ];

  for (final postData in demoPosts) {
    await firestore.collection('posts').add(postData);
  }
  print('   ✓ Created ${demoPosts.length} demo posts');
}

Future<void> _createDemoFollowers(FirebaseFirestore firestore, String userId) async {
  // Create a few demo users to follow
  final demoUsers = [
    {'displayName': 'John Doe', 'username': 'johndoe', 'email': 'john@postgram.com'},
    {'displayName': 'Jane Smith', 'username': 'janesmith', 'email': 'jane@postgram.com'},
    {'displayName': 'Alex Johnson', 'username': 'alexj', 'email': 'alex@postgram.com'},
  ];

  for (final userData in demoUsers) {
    final demoUserDoc = await firestore.collection('users').add({
      ...userData,
      'createdAt': FieldValue.serverTimestamp(),
      'followersCount': 0,
      'followingCount': 0,
      'postsCount': 0,
    });

    // Follow the demo user
    await firestore
        .collection('users')
        .doc(userId)
        .collection('following')
        .doc(demoUserDoc.id)
        .set({'followedAt': FieldValue.serverTimestamp()});

    // Add to demo user's followers
    await firestore
        .collection('users')
        .doc(demoUserDoc.id)
        .collection('followers')
        .doc(userId)
        .set({'followedAt': FieldValue.serverTimestamp()});
  }
  print('   ✓ Created ${demoUsers.length} demo users to follow');
}
