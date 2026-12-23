import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:postgram/shared/models/community_model.dart';

final communityRepositoryProvider = Provider<CommunityRepository>((ref) {
  return CommunityRepository(FirebaseFirestore.instance);
});

class CommunityRepository {
  final FirebaseFirestore _firestore;

  CommunityRepository(this._firestore);

  Future<void> createCommunity({
    required String name,
    required String description,
    required String ownerUid,
    required List<String> topics,
    required bool isPrivate,
    File? bannerFile,
  }) async {
    final docRef =
        _firestore.collection(AppConstants.communitiesCollection).doc();

    final community = CommunityModel(
      id: docRef.id,
      name: name,
      description: description,
      bannerUrl: null,
      ownerUid: ownerUid,
      moderatorUids: [ownerUid],
      memberUids: [ownerUid],
      topics: topics,
      isPrivate: isPrivate,
      createdAt: DateTime.now(),
    );

    await docRef.set({
      ...community.toMap(),
      'settings': {
        'memberApproval': isPrivate,
        'allowMemberPosts': true,
        'allowMemberInvites': false,
        'allowMediaSharing': true,
        'allowPolls': true,
        'allowAnnouncements': true,
      },
    });
    if (bannerFile != null) {
      final result = await const MediaStorageService()
          .uploadImageFile(
        bannerFile,
        folder: 'communities/${docRef.id}',
        fileName: 'banner.jpg',
        maxBytes: MediaSizeLimits.avatarMaxImageBytes,
      );
      await docRef.update({'bannerUrl': result.url});
    }
  }

  Future<bool> joinCommunity({
    required String communityId,
    required String userUid,
  }) async {
    final communityRef = _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId);
    return _firestore.runTransaction<bool>((transaction) async {
      final snapshot = await transaction.get(communityRef);
      if (!snapshot.exists) throw StateError('Community no longer exists.');
      final data = snapshot.data() ?? <String, dynamic>{};
      final members = List<String>.from(data['memberUids'] ?? []);
      if (members.contains(userUid)) return false;
      final settings = Map<String, dynamic>.from(data['settings'] ?? {});
      final requiresApproval =
          data['isPrivate'] == true || settings['memberApproval'] == true;
      if (requiresApproval) {
        final requestRef =
            communityRef.collection('join_requests').doc(userUid);
        transaction.set(requestRef, {
          'uid': userUid,
          'status': 'pending',
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        transaction.update(communityRef, {
          'memberUids': FieldValue.arrayUnion([userUid]),
        });
      }
      return requiresApproval;
    });
  }

  Future<void> cancelJoinRequest(String communityId, String userUid) =>
      _firestore
          .collection(AppConstants.communitiesCollection)
          .doc(communityId)
          .collection('join_requests')
          .doc(userUid)
          .delete();

  Stream<bool> streamJoinRequest(String communityId, String userUid) =>
      _firestore
          .collection(AppConstants.communitiesCollection)
          .doc(communityId)
          .collection('join_requests')
          .doc(userUid)
          .snapshots()
          .map((snapshot) =>
              snapshot.exists && snapshot.data()?['status'] == 'pending');

  Stream<List<Map<String, dynamic>>> streamJoinRequests(String communityId) =>
      _firestore
          .collection(AppConstants.communitiesCollection)
          .doc(communityId)
          .collection('join_requests')
          .where('status', isEqualTo: 'pending')
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map((snapshot) => snapshot.docs
              .map((doc) => {'id': doc.id, ...doc.data()})
              .toList());

  Future<void> resolveJoinRequest({
    required String communityId,
    required String userUid,
    required bool approve,
    required String actorUid,
  }) async {
    await _requirePermission(
      communityId,
      actorUid,
      CommunityPermissions.approveRequests,
    );
    final communityRef = _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId);
    final requestRef = communityRef.collection('join_requests').doc(userUid);
    await _firestore.runTransaction((transaction) async {
      final request = await transaction.get(requestRef);
      if (!request.exists || request.data()?['status'] != 'pending') return;
      transaction.update(requestRef, {
        'status': approve ? 'approved' : 'declined',
        'resolvedAt': FieldValue.serverTimestamp(),
      });
      if (approve) {
        transaction.update(communityRef, {
          'memberUids': FieldValue.arrayUnion([userUid]),
        });
      }
    });
  }

  Stream<List<Map<String, dynamic>>> streamMembers(String communityId) =>
      _firestore
          .collection(AppConstants.communitiesCollection)
          .doc(communityId)
          .snapshots()
          .asyncMap((snapshot) async {
        final data = snapshot.data();
        if (data == null) return <Map<String, dynamic>>[];
        final members = List<String>.from(data['memberUids'] ?? []);
        if (members.isEmpty) return <Map<String, dynamic>>[];
        final users = await Future.wait(members
            .map((uid) => _firestore.collection('users').doc(uid).get()));
        final moderators = List<String>.from(data['moderatorUids'] ?? []);
        return users.map((user) {
          final profile = user.data() ?? <String, dynamic>{};
          return <String, dynamic>{
            'uid': user.id,
            ...profile,
            'role': user.id == data['ownerUid']
                ? 'Owner'
                : moderators.contains(user.id)
                    ? 'Moderator'
                    : 'Member',
          };
        }).toList();
      });

  Future<Map<String, dynamic>> getUserProfile(String userUid) async =>
      (await _firestore.collection('users').doc(userUid).get()).data() ??
      <String, dynamic>{};

  Future<void> removeMember({
    required String communityId,
    required String userUid,
    required String actorUid,
  }) async {
    await _requirePermission(
      communityId,
      actorUid,
      CommunityPermissions.manageMembers,
    );
    await _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .update({
      'memberUids': FieldValue.arrayRemove([userUid]),
      'moderatorUids': FieldValue.arrayRemove([userUid]),
    });
  }

  Future<void> addMembers({
    required String communityId,
    required List<String> userUids,
    required String actorUid,
  }) async {
    await _requirePermission(
      communityId,
      actorUid,
      CommunityPermissions.manageMembers,
    );
    final uniqueUids = userUids.where((uid) => uid.isNotEmpty).toSet();
    if (uniqueUids.isEmpty) return;
    await _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .update({
      'memberUids': FieldValue.arrayUnion(uniqueUids.toList()),
    });
  }

  Future<void> setModerator({
    required String communityId,
    required String userUid,
    required bool isModerator,
    required String actorUid,
  }) async {
    await _requirePermission(
      communityId,
      actorUid,
      CommunityPermissions.manageMembers,
    );
    await _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .update({
      'moderatorUids': isModerator
          ? FieldValue.arrayUnion([userUid])
          : FieldValue.arrayRemove([userUid]),
    });
  }

  // ── Custom roles ──────────────────────────────────────────────────────────
  // Stored inside the community document's `customRoles` array. Reads and
  // writes run in a transaction so concurrent edits don't clobber each other.

  List<CommunityRole> _rolesFrom(Map<String, dynamic>? data) {
    final raw = data?['customRoles'];
    return raw is List
        ? raw
            .whereType<Map>()
            .map((e) => CommunityRole.fromMap(Map<String, dynamic>.from(e)))
            .toList()
        : <CommunityRole>[];
  }

  /// The permission keys a user effectively holds: owner / moderator get the
  /// full set, custom-role members get the union of their roles' permissions.
  Future<Set<String>> getEffectivePermissions(
    String communityId,
    String uid,
  ) async {
    if (uid.isEmpty) return const <String>{};
    final doc = await _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .get();
    return _permissionsFromData(doc.data(), uid);
  }

  /// Pure permission resolution from a community document map (no I/O) so the
  /// same rules can be reused inside already-loaded flows.
  Set<String> _permissionsFromData(Map<String, dynamic>? data, String uid) {
    if (uid.isEmpty || data == null) return const <String>{};
    if ((data['ownerUid'] ?? '') == uid) {
      return CommunityPermissions.allKeys.toSet();
    }
    final perms = <String>{};
    if (List<String>.from(data['moderatorUids'] ?? const []).contains(uid)) {
      perms.addAll(CommunityPermissions.allKeys);
    }
    for (final role in _rolesFrom(data)) {
      if (role.memberUids.contains(uid)) perms.addAll(role.permissions);
    }
    return perms;
  }

  /// Throws unless [uid] holds [permission] in [communityId].
  Future<void> _requirePermission(
    String communityId,
    String uid,
    String permission,
  ) async {
    final perms = await getEffectivePermissions(communityId, uid);
    if (!perms.contains(permission)) {
      throw StateError(
        'You do not have permission to ${CommunityPermissions.label(permission).toLowerCase()}.',
      );
    }
  }

  /// Throws unless [uid] is the owner or a built-in moderator. Used for the
  /// most sensitive operation — creating/editing roles — which custom roles
  /// (even `manageSettings`) must never be able to escalate.
  Future<void> _requireAdmin(String communityId, String uid) async {
    if (uid.isEmpty) {
      throw StateError('Sign in to manage community roles.');
    }
    final doc = await _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .get();
    final data = doc.data();
    if (data == null) throw StateError('Community not found.');
    final isAdmin = (data['ownerUid'] ?? '') == uid ||
        List<String>.from(data['moderatorUids'] ?? const []).contains(uid);
    if (!isAdmin) {
      throw StateError('Only owners and moderators can manage roles.');
    }
  }

  Future<void> addCustomRole({
    required String communityId,
    required CommunityRole role,
    required String actorUid,
  }) async {
    await _requireAdmin(communityId, actorUid);
    final ref = _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId);
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final roles = _rolesFrom(snap.data());
      roles.add(role);
      tx.update(ref, {
        'customRoles': roles.map((r) => r.toMap()).toList(),
        'rolePermUids': buildRolePermissionIndex(roles),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> updateCustomRole({
    required String communityId,
    required CommunityRole role,
    required String actorUid,
  }) async {
    await _requireAdmin(communityId, actorUid);
    final ref = _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId);
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final roles = _rolesFrom(snap.data());
      final index = roles.indexWhere((r) => r.id == role.id);
      if (index < 0) return;
      roles[index] = role;
      tx.update(ref, {
        'customRoles': roles.map((r) => r.toMap()).toList(),
        'rolePermUids': buildRolePermissionIndex(roles),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> deleteCustomRole({
    required String communityId,
    required String roleId,
    required String actorUid,
  }) async {
    await _requireAdmin(communityId, actorUid);
    final ref = _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId);
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final roles = _rolesFrom(snap.data());
      roles.removeWhere((r) => r.id == roleId);
      tx.update(ref, {
        'customRoles': roles.map((r) => r.toMap()).toList(),
        'rolePermUids': buildRolePermissionIndex(roles),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> leaveCommunity({
    required String communityId,
    required String userUid,
  }) async {
    await _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .update({
      'memberUids': FieldValue.arrayRemove([userUid]),
      'moderatorUids': FieldValue.arrayRemove([userUid]),
    });
  }

  Stream<List<CommunityModel>> streamCommunities() {
    return _firestore
        .collection(AppConstants.communitiesCollection)
        .where('isPrivate', isEqualTo: false)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => CommunityModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  /// Every community [uid] belongs to — public **and** private. Owner, built-in
  /// moderators and custom-role members are all stored in `memberUids` (the
  /// owner is added at creation; moderators are promoted from members), so a
  /// single `arrayContains` on `memberUids` covers them. Used by the Activity
  /// and Invite screens so private-community role holders get entry points too.
  /// Single-field array-contains → auto-indexed, no composite index required.
  Stream<List<CommunityModel>> streamMemberCommunities(String uid) {
    if (uid.isEmpty) return Stream.value(const <CommunityModel>[]);
    return _firestore
        .collection(AppConstants.communitiesCollection)
        .where('memberUids', arrayContains: uid)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => CommunityModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  Stream<CommunityModel?> streamCommunity(String communityId) => _firestore
      .collection(AppConstants.communitiesCollection)
      .doc(communityId)
      .snapshots()
      .map((snapshot) => snapshot.exists && snapshot.data() != null
          ? CommunityModel.fromMap(snapshot.data()!, snapshot.id)
          : null);

  Future<CommunityModel?> getCommunity(String communityId) async {
    final snapshot = await _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .get();
    final data = snapshot.data();
    return snapshot.exists && data != null
        ? CommunityModel.fromMap(data, snapshot.id)
        : null;
  }

  Future<void> updateCommunityInfo(
    String communityId, {
    String? name,
    String? description,
    List<String>? topics,
    bool? isPrivate,
    required String actorUid,
  }) async {
    await _requirePermission(
      communityId,
      actorUid,
      CommunityPermissions.manageSettings,
    );
    final updates = <String, dynamic>{
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (name != null) updates['name'] = name.trim();
    if (description != null) updates['description'] = description.trim();
    if (topics != null) updates['topics'] = topics;
    if (isPrivate != null) updates['isPrivate'] = isPrivate;
    await _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .update(updates);
  }

  Future<Map<String, dynamic>> getSettings(String communityId) async {
    final doc = await _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .get();
    final value = doc.data()?['settings'];
    return value is Map<String, dynamic>
        ? Map<String, dynamic>.from(value)
        : <String, dynamic>{};
  }

  /// Live community rules (each `{title, description}`). Empty list means the
  /// screen should fall back to default guidelines.
  Stream<List<Map<String, dynamic>>> streamCommunityRules(String communityId) {
    return _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .snapshots()
        .map((snapshot) {
      final raw = snapshot.data()?['rules'];
      return raw is List
          ? raw
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : const <Map<String, dynamic>>[];
    });
  }

  /// Persist the full rules list for a community (owner/moderator or a member
  /// granted `manageSettings`, per the `communities` update rules).
  Future<void> updateCommunityRules(
    String communityId,
    List<Map<String, dynamic>> rules, {
    required String actorUid,
  }) async {
    await _requirePermission(
      communityId,
      actorUid,
      CommunityPermissions.manageSettings,
    );
    await _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .update({
      'rules': rules,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// People the signed-in user follows, excluding anyone already in the
  /// community. Used by the invite screen instead of a hardcoded friend list.
  Future<List<Map<String, dynamic>>> loadInvitableFollowers({
    required String uid,
    required String communityId,
  }) async {
    if (uid.isEmpty) return [];
    final community = await _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .get();
    final memberUids = List<String>.from(
      community.data()?['memberUids'] ?? const <String>[],
    );
    final following = await _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection('following')
        .limit(50)
        .get();
    final profiles = <Map<String, dynamic>>[];
    for (final doc in following.docs) {
      if (memberUids.contains(doc.id)) continue;
      final user = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(doc.id)
          .get();
      if (!user.exists) continue;
      final data = user.data() ?? <String, dynamic>{};
      profiles.add({
        'uid': user.id,
        'displayName': (data['displayName'] ?? data['username'] ?? 'User')
            .toString(),
        'username': (data['username'] ?? '').toString(),
        'photoUrl': data['photoUrl']?.toString(),
      });
    }
    return profiles;
  }

  /// Writes one pending invitation per person and a notification they can
  /// accept from. Skips people who were already invited and not yet resolved.
  Future<int> sendInvitations({
    required String communityId,
    required String fromUid,
    required List<String> toUids,
  }) async {
    final unique = toUids.where((uid) => uid.isNotEmpty && uid != fromUid).toSet();
    if (unique.isEmpty) return 0;
    final communityDoc = await _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .get();
    final community = communityDoc.data();
    if (community == null) {
      throw StateError('Community not found.');
    }
    final moderators = List<String>.from(community['moderatorUids'] ?? []);
    final members = List<String>.from(community['memberUids'] ?? []);
    final settings = community['settings'] is Map
        ? Map<String, dynamic>.from(community['settings'] as Map)
        : const <String, dynamic>{};
    final allowMemberInvites = settings['allowMemberInvites'] == true;
    final isModerator =
        community['ownerUid'] == fromUid || moderators.contains(fromUid);
    if (!isModerator && !(allowMemberInvites && members.contains(fromUid))) {
      throw StateError(
          'Only moderators can invite people unless member invites are enabled.');
    }
    final sender = await _firestore
        .collection(AppConstants.usersCollection)
        .doc(fromUid)
        .get();
    final senderData = sender.data() ?? <String, dynamic>{};
    var sent = 0;
    for (final toUid in unique) {
      final invitationId = '${communityId}_$toUid';
      final invitationRef =
          _firestore.collection('community_invitations').doc(invitationId);
      final existing = await invitationRef.get();
      if (existing.exists && existing.data()?['status'] == 'pending') continue;
      final batch = _firestore.batch();
      batch.set(invitationRef, {
        'communityId': communityId,
        'communityName': (community['name'] ?? '').toString(),
        'fromUid': fromUid,
        'toUid': toUid,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(_firestore.collection('notifications').doc(), {
        'targetUid': toUid,
        'actorUid': fromUid,
        'actorUsername': (senderData['username'] ?? '').toString(),
        'actorDisplayName': (senderData['displayName'] ?? '').toString(),
        'actorPhotoUrl': senderData['photoUrl'],
        'type': 'system',
        'previewText':
            'invited you to join ${community['name'] ?? 'a community'}',
        'isRead': false,
        'createdAt': DateTime.now().toIso8601String(),
        'communityId': communityId,
      });
      await batch.commit();
      sent++;
    }
    return sent;
  }

  Future<void> updateSettings(
    String communityId,
    Map<String, dynamic> settings, {
    required String actorUid,
  }) async {
    await _requirePermission(
      communityId,
      actorUid,
      CommunityPermissions.manageSettings,
    );
    const allowedKeys = {
      'memberApproval',
      'allowMemberInvites',
      'allowMediaSharing',
      'allowPolls',
      'postApprovals',
      'allowLinks',
    };
    if (settings.keys.any((key) => !allowedKeys.contains(key))) {
      throw ArgumentError('Unknown community setting.');
    }
    final updates = <String, dynamic>{
      for (final entry in settings.entries)
        'settings.${entry.key}': entry.value,
      'settingsUpdatedAt': FieldValue.serverTimestamp(),
    };
    await _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .update(updates);
  }

  Stream<List<Map<String, dynamic>>> streamIncomingInvitations(String userUid) {
    return _firestore
        .collection('community_invitations')
        .where('toUid', isEqualTo: userUid)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snap) => snap.docs.map((d) => {'id': d.id, ...d.data()}).toList());
  }

  Future<void> respondToInvitation({
    required String invitationId,
    required String userUid,
    required bool accept,
  }) async {
    final inviteRef =
        _firestore.collection('community_invitations').doc(invitationId);
    await _firestore.runTransaction((tx) async {
      final inviteSnap = await tx.get(inviteRef);
      final data = inviteSnap.data();
      if (data == null || data['toUid'] != userUid) {
        throw StateError('Invitation not found.');
      }
      if (data['status'] != 'pending') return;
      final communityId = (data['communityId'] ?? '').toString();
      if (accept && communityId.isNotEmpty) {
        final communityRef = _firestore
            .collection(AppConstants.communitiesCollection)
            .doc(communityId);
        tx.update(communityRef, {
          'memberUids': FieldValue.arrayUnion([userUid]),
        });
      }
      tx.update(inviteRef, {
        'status': accept ? 'accepted' : 'declined',
        'resolvedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Stream<List<Map<String, dynamic>>> streamCommunityPosts(
    String communityId, {
    bool popular = false,
    bool mediaOnly = false,
    bool announcementsOnly = false,
  }) {
    return _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) {
      var list = snap.docs
          .map((d) => <String, dynamic>{'id': d.id, ...d.data()})
          .where((p) {
            final status = (p['status'] ?? 'approved').toString();
            return status == 'approved';
          })
          .toList();
      if (mediaOnly) {
        list = list
            .where((p) => (p['mediaUrl'] ?? '').toString().trim().isNotEmpty)
            .toList();
      }
      if (announcementsOnly) {
        list = list.where((p) => p['isAnnouncement'] == true).toList();
      }
      if (popular) {
        list.sort((a, b) =>
            ((b['likeCount'] as num?)?.toInt() ?? 0)
                .compareTo((a['likeCount'] as num?)?.toInt() ?? 0));
      }
      return list;
    });
  }

  Future<bool> createCommunityPost({
    required String communityId,
    required String authorUid,
    required String text,
    String? mediaUrl,
    bool isAnnouncement = false,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty && (mediaUrl == null || mediaUrl.trim().isEmpty)) {
      throw ArgumentError('Post cannot be empty.');
    }
    final communityDoc = await _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .get();
    final community = communityDoc.data();
    if (community == null) {
      throw StateError('Community not found.');
    }
    final members = List<String>.from(community['memberUids'] ?? []);
    final moderators = List<String>.from(community['moderatorUids'] ?? []);
    final isModerator =
        community['ownerUid'] == authorUid || moderators.contains(authorUid);
    if (!members.contains(authorUid) && !isModerator) {
      throw StateError('Join this community before posting.');
    }
    final settings = community['settings'] is Map
        ? Map<String, dynamic>.from(community['settings'] as Map)
        : const <String, dynamic>{};
    if (!isModerator && settings['allowMemberPosts'] == false) {
      throw StateError('Only moderators can post in this community.');
    }
    if (isAnnouncement && !isModerator) {
      final perms = _permissionsFromData(community, authorUid);
      if (!perms.contains(CommunityPermissions.postAnnouncements)) {
        throw StateError('You cannot post announcements in this community.');
      }
    }
    if (!isModerator &&
        mediaUrl != null &&
        mediaUrl.trim().isNotEmpty &&
        settings['allowMediaSharing'] == false) {
      throw StateError('Media sharing is disabled in this community.');
    }
    if (!isModerator &&
        settings['allowLinks'] == false &&
        RegExp(r'https?://', caseSensitive: false).hasMatch(trimmed)) {
      throw StateError('Links are disabled in this community.');
    }
    final requiresApproval = !isModerator && settings['postApprovals'] == true;
    final userDoc = await _firestore
        .collection(AppConstants.usersCollection)
        .doc(authorUid)
        .get();
    final user = userDoc.data() ?? const <String, dynamic>{};
    await _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .collection('posts')
        .add({
      'communityId': communityId,
      'authorUid': authorUid,
      'authorName': (user['displayName'] ?? user['username'] ?? 'Member').toString(),
      'authorUsername': (user['username'] ?? '').toString(),
      'authorPhotoUrl': user['photoUrl'],
      'text': trimmed,
      'mediaUrl': mediaUrl?.trim(),
      'isAnnouncement': isAnnouncement,
      'isPinned': false,
      'status': requiresApproval ? 'pending' : 'approved',
      'likedBy': <String>[],
      'likeCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return requiresApproval;
  }

  Future<void> toggleCommunityPostLike({
    required String communityId,
    required String postId,
    required String userUid,
  }) async {
    final ref = _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .collection('posts')
        .doc(postId);
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data();
      if (data == null) return;
      final likedBy = List<String>.from(data['likedBy'] ?? []);
      if (likedBy.contains(userUid)) {
        likedBy.remove(userUid);
      } else {
        likedBy.add(userUid);
      }
      tx.update(ref, {
        'likedBy': likedBy,
        'likeCount': likedBy.length,
      });
    });
  }

  Future<void> togglePinCommunityPost({
    required String communityId,
    required String postId,
    required bool isPinned,
    required String actorUid,
  }) async {
    await _requirePermission(
      communityId,
      actorUid,
      CommunityPermissions.pinPosts,
    );
    await _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .collection('posts')
        .doc(postId)
        .update({
      'isPinned': isPinned,
      'pinnedAt': isPinned ? FieldValue.serverTimestamp() : FieldValue.delete(),
    });
  }

  Future<void> deleteCommunityPost({
    required String communityId,
    required String postId,
    required String actorUid,
  }) async {
    final postRef = _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .collection('posts')
        .doc(postId);
    final post = await postRef.get();
    final authorUid = (post.data()?['authorUid'] ?? '').toString();
    // Authors may remove their own post; deleting others needs the permission.
    if (authorUid != actorUid) {
      await _requirePermission(
        communityId,
        actorUid,
        CommunityPermissions.deletePosts,
      );
    }
    await postRef.delete();
  }

  Stream<List<Map<String, dynamic>>> streamPinnedCommunityPosts(
    String communityId,
  ) {
    if (communityId.isEmpty) return Stream.value(const []);
    return _firestore
        .collection(AppConstants.communitiesCollection)
        .doc(communityId)
        .collection('posts')
        .where('isPinned', isEqualTo: true)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => <String, dynamic>{'id': d.id, ...d.data()})
          .toList();
      list.sort((a, b) {
        final aTs = a['pinnedAt'] ?? a['createdAt'];
        final bTs = b['pinnedAt'] ?? b['createdAt'];
        if (aTs is Timestamp && bTs is Timestamp) {
          return bTs.compareTo(aTs);
        }
        return 0;
      });
      return list;
    });
  }

  Stream<List<Map<String, dynamic>>> streamAllPinnedCommunityPostsForUser(
    String userUid,
  ) {
    if (userUid.isEmpty) return Stream.value(const []);
    return _firestore
        .collection(AppConstants.communitiesCollection)
        .where('memberUids', arrayContains: userUid)
        .snapshots()
        .asyncMap((communitiesSnap) async {
      final all = <Map<String, dynamic>>[];
      for (final cDoc in communitiesSnap.docs) {
        final cName = (cDoc.data()['name'] ?? 'Community').toString();
        final postsSnap = await cDoc.reference
            .collection('posts')
            .where('isPinned', isEqualTo: true)
            .get();
        for (final pDoc in postsSnap.docs) {
          all.add({
            'id': pDoc.id,
            'communityName': cName,
            ...pDoc.data(),
          });
        }
      }
      all.sort((a, b) {
        final aTs = a['pinnedAt'] ?? a['createdAt'];
        final bTs = b['pinnedAt'] ?? b['createdAt'];
        if (aTs is Timestamp && bTs is Timestamp) {
          return bTs.compareTo(aTs);
        }
        return 0;
      });
      return all;
    });
  }
}
