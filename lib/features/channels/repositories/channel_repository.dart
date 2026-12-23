import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:postgram/features/channels/models/channel_models.dart';
import 'package:postgram/features/channels/repositories/channel_management.dart';
import 'package:postgram/shared/models/channel_model.dart';

final channelRepositoryProvider = Provider<ChannelRepository>((ref) {
  return ChannelRepository(FirebaseFirestore.instance);
});

class ChannelRepository {
  final FirebaseFirestore _firestore;

  ChannelRepository(this._firestore)
      : management = ChannelManagement(_firestore);

  /// Membership, moderation, pinned/scheduled posts and analytics.
  final ChannelManagement management;

  Future<void> createChannel({
    required String name,
    required String channelUsername,
    required String description,
    required String ownerUid,
    required bool isPrivate,
    String category = 'Travel',
    File? channelPhoto,
  }) async {
    String? photoUrl;
    final normalizedUsername =
        channelUsername.trim().replaceFirst('@', '').toLowerCase();
    if (!RegExp(r'^[a-z0-9_.]{3,32}$').hasMatch(normalizedUsername)) {
      throw ArgumentError('Channel username must be 3–32 valid characters.');
    }
    if (!await isUsernameAvailable(
      normalizedUsername,
      excludingChannelId: '',
    )) {
      throw StateError('That channel username is already taken.');
    }
    final docRef = _firestore.collection(AppConstants.channelsCollection).doc();

    final channel = ChannelModel(
      id: docRef.id,
      name: name,
      channelUsername: normalizedUsername,
      description: description,
      photoUrl: photoUrl,
      ownerUid: ownerUid,
      adminUids: [ownerUid],
      subscribersCount: 1,
      isPrivate: isPrivate,
      createdAt: DateTime.now(),
      category: category,
    );

    await docRef.set({
      ...channel.toMap(),
      'subscriberUids': [ownerUid],
    });
    await docRef.collection('members').doc(ownerUid).set({
      ...ChannelMember(
        uid: ownerUid,
        displayName: channel.name,
        username: ownerUid,
        role: ChannelRole.owner,
        joinedAt: DateTime.now(),
      ).toMap(),
      'roleRank': ChannelRole.owner.rank,
    });
    if (channelPhoto != null) {
      final result = await MediaStorageService()
          .uploadImageFile(
        channelPhoto,
        folder: 'channels/${docRef.id}',
        fileName: 'profile.jpg',
        maxBytes: MediaSizeLimits.avatarMaxImageBytes,
      );
      photoUrl = result.url;
      await docRef.update({'photoUrl': photoUrl});
    }
  }

  Future<void> subscribeChannel({
    required String channelId,
    required String userUid,
    String displayName = '',
    String username = '',
    String? photoUrl,
  }) async {
    final channelRef =
        _firestore.collection(AppConstants.channelsCollection).doc(channelId);
    final memberRef = channelRef.collection('members').doc(userUid);
    final memberDoc = await memberRef.get();
    final banned = await channelRef.collection('bans').doc(userUid).get();
    if (banned.exists && ChannelBan.fromDoc(banned).isActive) {
      throw StateError('You are banned from this channel.');
    }
    await _firestore.runTransaction((transaction) async {
      final doc = await transaction.get(channelRef);
      if (!doc.exists) throw StateError('Channel not found.');
      final data = doc.data()!;
      final isPrivate = data['isPrivate'] == true;
      final invited = memberDoc.exists;
      if (isPrivate && !invited) {
        throw StateError('This channel is private; an invitation is required.');
      }
      final members =
          List<String>.from(data['subscriberUids'] ?? [data['ownerUid']]);
      if (members.contains(userUid)) return;
      members.add(userUid);
      transaction.update(channelRef, {
        'subscriberUids': members,
        'subscribersCount': members.length,
      });
      if (!invited) {
        transaction.set(memberRef, {
          ...ChannelMember(
            uid: userUid,
            displayName: displayName,
            username: username,
            photoUrl: photoUrl,
            joinedAt: DateTime.now(),
          ).toMap(),
          'roleRank': ChannelRole.member.rank,
        });
      }
    });
  }

  Future<void> unsubscribeChannel({
    required String channelId,
    required String userUid,
  }) async {
    final channelRef =
        _firestore.collection(AppConstants.channelsCollection).doc(channelId);
    await _firestore.runTransaction((transaction) async {
      final doc = await transaction.get(channelRef);
      if (!doc.exists) throw StateError('Channel not found.');
      final data = doc.data()!;
      if (data['ownerUid'] == userUid) {
        throw StateError('The owner cannot leave their own channel.');
      }
      final members =
          List<String>.from(data['subscriberUids'] ?? [data['ownerUid']]);
      if (!members.remove(userUid)) return;
      transaction.update(channelRef, {
        'subscriberUids': members,
        'subscribersCount': members.length,
        'adminUids': List<String>.from(data['adminUids'] ?? [])
            .where((uid) => uid != userUid)
            .toList(),
      });
      transaction.delete(channelRef.collection('members').doc(userUid));
    });
  }

  Future<void> publishChannelPost({
    required String channelId,
    required String content,
    required String adminUid,
    File? mediaFile,
  }) async {
    final channelDoc = await _firestore
        .collection(AppConstants.channelsCollection)
        .doc(channelId)
        .get();
    if (!channelDoc.exists) throw Exception('Channel not found');

    final adminUids = List<String>.from(channelDoc.data()?['adminUids'] ?? []);
    if (!adminUids.contains(adminUid)) {
      throw Exception(
        'Unauthorized: Only authorized channel administrators can publish content',
      );
    }

    String? mediaUrl;
    if (mediaFile != null) {
      final result = await MediaStorageService()
          .uploadImageFile(
        mediaFile,
        folder: 'channels/$channelId/posts',
        fileName: '${DateTime.now().millisecondsSinceEpoch}.jpg',
        maxBytes: MediaSizeLimits.postMaxImageBytes,
      );
      mediaUrl = result.url;
    }

    await _firestore
        .collection(AppConstants.channelsCollection)
        .doc(channelId)
        .collection('posts')
        .add({
      'content': content,
      'mediaUrl': mediaUrl,
      'publisherUid': adminUid,
      'viewsCount': 0,
      'createdAt': DateTime.now().toIso8601String(),
    });
  }

  Stream<List<ChannelModel>> streamChannels() {
    return _firestore
        .collection(AppConstants.channelsCollection)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => ChannelModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  Stream<ChannelModel?> streamChannel(String channelId) {
    return _firestore
        .collection(AppConstants.channelsCollection)
        .doc(channelId)
        .snapshots()
        .map((doc) =>
            doc.exists ? ChannelModel.fromMap(doc.data()!, doc.id) : null);
  }

  Future<ChannelModel?> getChannel(String channelId) async {
    final doc = await _firestore
        .collection(AppConstants.channelsCollection)
        .doc(channelId)
        .get();
    if (!doc.exists) return null;
    return ChannelModel.fromMap(doc.data()!, doc.id);
  }

  Future<bool> isUsernameAvailable(
    String username, {
    required String excludingChannelId,
  }) async {
    final normalized = username.trim().replaceFirst('@', '').toLowerCase();
    final matches = await _firestore
        .collection(AppConstants.channelsCollection)
        .where('channelUsername', isEqualTo: normalized)
        .limit(2)
        .get();
    return matches.docs.every((doc) => doc.id == excludingChannelId);
  }

  Future<void> updateChannelDetails({
    required String channelId,
    required String name,
    required String channelUsername,
    required String description,
    required bool isPrivate,
    required String category,
    required String website,
  }) async {
    await _firestore
        .collection(AppConstants.channelsCollection)
        .doc(channelId)
        .update({
      'name': name.trim(),
      'channelUsername':
          channelUsername.trim().replaceFirst('@', '').toLowerCase(),
      'description': description.trim(),
      'isPrivate': isPrivate,
      'category': category,
      'website': website.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
  Future<String> updateChannelPhoto({
    required String channelId,
    required File photo,
  }) async {
    final result = await MediaStorageService().uploadImageFile(
      photo,
      folder: 'channels/$channelId',
      fileName: 'profile_${DateTime.now().millisecondsSinceEpoch}.jpg',
      maxBytes: MediaSizeLimits.avatarMaxImageBytes,
    );
    await _firestore
        .collection(AppConstants.channelsCollection)
        .doc(channelId)
        .update({
      'photoUrl': result.url,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return result.url;
  }

  Stream<Set<String>> streamSubscribedChannelIds(String uid) {
    if (uid.isEmpty) return Stream.value(<String>{});
    return _firestore
        .collection(AppConstants.channelsCollection)
        .where('subscriberUids', arrayContains: uid)
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toSet());
  }

  /// Deletes the channel with its posts and memberships (owner only).
  Future<void> deleteChannel(String channelId) =>
      management.deleteChannel(channelId);

  /// Searches user profiles for the member pickers (invite / add admin).
  /// Matching is case-sensitive prefix search because Firestore has no
  /// case-insensitive contains; callers also filter locally.
  Future<List<ChannelMember>> searchPeople(String query, {int limit = 20}) async {
    final term = query.trim();
    if (term.isEmpty) return const [];
    final results = <String, ChannelMember>{};
    for (final field in const ['username', 'displayName']) {
      try {
        final snapshot = await _firestore
            .collection(AppConstants.usersCollection)
            .orderBy(field)
            .startAt([term])
            .endAt(['$term\\uf8ff'])
            .limit(limit)
            .get();
        for (final doc in snapshot.docs) {
          final data = doc.data();
          results[doc.id] = ChannelMember(
            uid: doc.id,
            displayName: (data['displayName'] as String?) ?? '',
            username: (data['username'] as String?) ?? '',
            photoUrl: data['photoUrl'] as String?,
          );
        }
      } catch (_) {
        // A missing index or restricted field just narrows the search.
      }
    }
    return results.values.toList();
  }
}
