import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final onboardingPreferencesRepositoryProvider =
    Provider<OnboardingPreferencesRepository>((ref) {
  return OnboardingPreferencesRepository(
    firestore: FirebaseFirestore.instance,
    auth: FirebaseAuth.instance,
  );
});

class SelectableCatalogOption {
  const SelectableCatalogOption({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
  });

  final String id;
  final String name;
  final String description;
  final IconData icon;
}

class AccountVerificationSnapshot {
  const AccountVerificationSnapshot({
    required this.isSignedIn,
    required this.email,
    required this.emailVerified,
    required this.phoneNumber,
    required this.isVerifiedBadge,
    required this.verificationStatus,
  });

  final bool isSignedIn;
  final String email;
  final bool emailVerified;
  final String phoneNumber;
  final bool isVerifiedBadge;
  final String verificationStatus; // 'none' | 'pending' | 'approved' | 'rejected'
}

class OnboardingPreferencesRepository {
  OnboardingPreferencesRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static const List<SelectableCatalogOption> defaultSports = [
    SelectableCatalogOption(
      id: 'football',
      name: 'Football',
      description: 'Leagues, match highlights & fan clubs',
      icon: Icons.sports_soccer_rounded,
    ),
    SelectableCatalogOption(
      id: 'cricket',
      name: 'Cricket',
      description: 'T20, ODI, Test matches & fantasy talk',
      icon: Icons.sports_cricket_rounded,
    ),
    SelectableCatalogOption(
      id: 'basketball',
      name: 'Basketball',
      description: 'NBA, streetball & game breakdowns',
      icon: Icons.sports_basketball_rounded,
    ),
    SelectableCatalogOption(
      id: 'tennis',
      name: 'Tennis',
      description: 'Grand Slams, rankings & rallies',
      icon: Icons.sports_tennis_rounded,
    ),
    SelectableCatalogOption(
      id: 'fitness',
      name: 'Gym & Fitness',
      description: 'Strength training, workouts & nutrition',
      icon: Icons.fitness_center_rounded,
    ),
    SelectableCatalogOption(
      id: 'running',
      name: 'Running',
      description: 'Marathons, trail runs & pace clubs',
      icon: Icons.directions_run_rounded,
    ),
    SelectableCatalogOption(
      id: 'cycling',
      name: 'Cycling',
      description: 'Road cycling, MTB & endurance rides',
      icon: Icons.directions_bike_rounded,
    ),
    SelectableCatalogOption(
      id: 'esports',
      name: 'Esports',
      description: 'Tournaments, streamers & pro teams',
      icon: Icons.sports_esports_rounded,
    ),
    SelectableCatalogOption(
      id: 'volleyball',
      name: 'Volleyball',
      description: 'Indoor & beach volleyball communities',
      icon: Icons.sports_volleyball_rounded,
    ),
    SelectableCatalogOption(
      id: 'martial_arts',
      name: 'Martial Arts',
      description: 'MMA, boxing, judo & combat sports',
      icon: Icons.sports_mma_rounded,
    ),
    SelectableCatalogOption(
      id: 'swimming',
      name: 'Swimming',
      description: 'Pool laps, open water & aquatics',
      icon: Icons.pool_rounded,
    ),
    SelectableCatalogOption(
      id: 'motorsport',
      name: 'Motorsport',
      description: 'F1, MotoGP & rally racing',
      icon: Icons.sports_motorsports_rounded,
    ),
  ];

  static const List<SelectableCatalogOption> defaultRoles = [
    SelectableCatalogOption(
      id: 'creator',
      name: 'Content Creator',
      description: 'Share posts, reels, stories & build an audience',
      icon: Icons.auto_awesome_rounded,
    ),
    SelectableCatalogOption(
      id: 'photographer',
      name: 'Photographer',
      description: 'Showcase photo galleries & visual storytelling',
      icon: Icons.camera_alt_rounded,
    ),
    SelectableCatalogOption(
      id: 'videographer',
      name: 'Videographer',
      description: 'Publish short reels, vlogs & live broadcasts',
      icon: Icons.videocam_rounded,
    ),
    SelectableCatalogOption(
      id: 'athlete',
      name: 'Athlete / Coach',
      description: 'Share training logs, matches & sports tips',
      icon: Icons.emoji_events_rounded,
    ),
    SelectableCatalogOption(
      id: 'developer',
      name: 'Developer / Tech',
      description: 'Discuss software, AI, gadgets & projects',
      icon: Icons.code_rounded,
    ),
    SelectableCatalogOption(
      id: 'musician',
      name: 'Musician / Audio',
      description: 'Share tracks, podcasts & live audio sessions',
      icon: Icons.music_note_rounded,
    ),
    SelectableCatalogOption(
      id: 'community_leader',
      name: 'Community Leader',
      description: 'Run groups, channels & host live events',
      icon: Icons.groups_rounded,
    ),
    SelectableCatalogOption(
      id: 'writer',
      name: 'Writer / Journalist',
      description: 'Publish commentary, threads & news updates',
      icon: Icons.edit_note_rounded,
    ),
    SelectableCatalogOption(
      id: 'brand',
      name: 'Brand / Business',
      description: 'Connect with customers & promote launches',
      icon: Icons.storefront_rounded,
    ),
    SelectableCatalogOption(
      id: 'explorer',
      name: 'Explorer',
      description: 'Discover trending topics, creators & feeds',
      icon: Icons.explore_rounded,
    ),
  ];

  Future<List<String>> loadSelectedSports() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return const [];
    final doc = await _firestore.collection('users').doc(uid).get();
    return (doc.data()?['sports'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const [];
  }

  Future<void> saveSelectedSports(List<String> sportIds) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('Sign in to save your sports preferences.');
    }
    await _firestore.collection('users').doc(uid).set({
      'sports': sportIds,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<List<String>> loadSelectedRoles() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return const [];
    final doc = await _firestore.collection('users').doc(uid).get();
    return (doc.data()?['roles'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const [];
  }

  Future<void> saveSelectedRoles(List<String> roleIds) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('Sign in to save your roles.');
    }
    await _firestore.collection('users').doc(uid).set({
      'roles': roleIds,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<AccountVerificationSnapshot> loadVerificationStatus() async {
    final user = _auth.currentUser;
    if (user == null) {
      return const AccountVerificationSnapshot(
        isSignedIn: false,
        email: '',
        emailVerified: false,
        phoneNumber: '',
        isVerifiedBadge: false,
        verificationStatus: 'none',
      );
    }
    await user.reload();
    final fresh = _auth.currentUser ?? user;
    final doc = await _firestore.collection('users').doc(fresh.uid).get();
    final data = doc.data() ?? const <String, dynamic>{};
    return AccountVerificationSnapshot(
      isSignedIn: true,
      email: fresh.email ?? '',
      emailVerified: fresh.emailVerified,
      phoneNumber: fresh.phoneNumber ?? '',
      isVerifiedBadge: data['isVerified'] == true,
      verificationStatus:
          (data['verificationStatus'] ?? 'none').toString(),
    );
  }

  Future<void> submitVerificationRequest({
    required String category,
    required String fullName,
    required String referenceLink,
    String notes = '',
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in to request account verification.');
    }
    final uid = user.uid;
    final batch = _firestore.batch();
    batch.set(
      _firestore.collection('verification_requests').doc(uid),
      {
        'uid': uid,
        'email': user.email ?? '',
        'category': category.trim(),
        'fullName': fullName.trim(),
        'referenceLink': referenceLink.trim(),
        'notes': notes.trim(),
        'status': 'pending',
        'submittedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    batch.set(
      _firestore.collection('users').doc(uid),
      {
        'verificationStatus': 'pending',
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    await batch.commit();
  }
}
