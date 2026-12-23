import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:postgram/shared/models/group_model.dart';
import 'package:uuid/uuid.dart';

final groupRepositoryProvider = Provider<GroupRepository>((ref) {
  return GroupRepository(FirebaseFirestore.instance);
});

class GroupRepository {
  final FirebaseFirestore _firestore;

  GroupRepository(this._firestore);

  Future<void> createGroup({
    required String name,
    required String description,
    required String ownerUid,
    required List<String> initialMemberUids,
    File? groupPhoto,
    String privacy = 'Public',
    String category = 'General',
    bool memberApproval = false,
  }) async {
    final groupDoc = _firestore.collection(AppConstants.groupsCollection).doc();

    final members = List<String>.from(initialMemberUids);
    if (!members.contains(ownerUid)) members.add(ownerUid);

    // Private groups become invite-only (rules read `joinPolicy`), so the
    // "Private" toggle actually restricts self-join instead of being cosmetic.
    final joinPolicy = privacy == 'Private' ? 'closed' : 'open';

    final inviteCode = const Uuid().v4().substring(0, 8);
    final group = GroupModel(
      id: groupDoc.id,
      name: name,
      description: description,
      photoUrl: null,
      ownerUid: ownerUid,
      adminUids: [ownerUid],
      memberUids: members,
      inviteLink: 'https://postgram.app/join/group/$inviteCode',
      createdAt: DateTime.now(),
      privacy: privacy,
      category: category,
      joinPolicy: joinPolicy,
      memberApproval: memberApproval,
    );

    await groupDoc.set(group.toMap());
    if (groupPhoto != null) {
      final result = await const MediaStorageService()
          .uploadImageFile(
        groupPhoto,
        folder: 'groups/${groupDoc.id}',
        fileName: 'profile.jpg',
        maxBytes: MediaSizeLimits.avatarMaxImageBytes,
      );
      await groupDoc.update({'photoUrl': result.url});
    }
  }

  Future<void> addMember({
    required String groupId,
    required String userUid,
    required String currentUid,
  }) async {
    final groupRef =
        _firestore.collection(AppConstants.groupsCollection).doc(groupId);
    await groupRef.update({
      'memberUids': FieldValue.arrayUnion([userUid]),
    });
  }

  Future<void> removeMember({
    required String groupId,
    required String userUid,
    required String currentUid,
  }) async {
    final groupRef =
        _firestore.collection(AppConstants.groupsCollection).doc(groupId);
    await groupRef.update({
      'memberUids': FieldValue.arrayRemove([userUid]),
      'adminUids': FieldValue.arrayRemove([userUid]),
    });
  }

  Future<void> leaveGroup({
    required String groupId,
    required String userUid,
  }) async {
    await removeMember(groupId: groupId, userUid: userUid, currentUid: userUid);
  }

  Future<void> promoteToAdmin({
    required String groupId,
    required String userUid,
  }) async {
    await _firestore
        .collection(AppConstants.groupsCollection)
        .doc(groupId)
        .update({
      'adminUids': FieldValue.arrayUnion([userUid]),
    });
  }

  Future<void> demoteAdmin({
    required String groupId,
    required String userUid,
  }) async {
    await _firestore
        .collection(AppConstants.groupsCollection)
        .doc(groupId)
        .update({
      'adminUids': FieldValue.arrayRemove([userUid]),
    });
  }

  Stream<List<GroupModel>> streamUserGroups(String userUid) {
    return _firestore
        .collection(AppConstants.groupsCollection)
        .where('memberUids', arrayContains: userUid)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => GroupModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  // ===========================================================================
  // GROUP DETAIL
  // ===========================================================================

  /// Live group document.
  Stream<GroupModel?> streamGroup(String groupId) {
    return _firestore
        .collection(AppConstants.groupsCollection)
        .doc(groupId)
        .snapshots()
        .map((doc) =>
            doc.exists ? GroupModel.fromMap(doc.data()!, doc.id) : null);
  }

  /// One-shot group fetch.
  Future<GroupModel?> getGroup(String groupId) async {
    final doc = await _firestore
        .collection(AppConstants.groupsCollection)
        .doc(groupId)
        .get();
    if (!doc.exists) return null;
    return GroupModel.fromMap(doc.data()!, doc.id);
  }

  /// Update editable group information (settings screen).
  Future<void> updateGroupInfo({
    required String groupId,
    String? name,
    String? description,
    String? photoUrl,
    String? category,
    String? privacy,
    String? visibility,
    bool? notifyNewMembers,
  }) async {
    final data = <String, dynamic>{};
    if (name != null) data['name'] = name;
    if (description != null) data['description'] = description;
    if (photoUrl != null) data['photoUrl'] = photoUrl;
    if (category != null) data['category'] = category;
    if (privacy != null) {
      data['privacy'] = privacy;
      // Keep the rules-enforced join policy in sync with the privacy toggle.
      data['joinPolicy'] = privacy == 'Private' ? 'closed' : 'open';
    }
    if (visibility != null) data['visibility'] = visibility;
    if (notifyNewMembers != null) data['notifyNewMembers'] = notifyNewMembers;
    if (data.isEmpty) return;
    await _firestore
        .collection(AppConstants.groupsCollection)
        .doc(groupId)
        .update(data);
  }

  /// Upload and update the group photo in Cloudinary.
  Future<String> updateGroupPhoto({
    required String groupId,
    required File photo,
  }) async {
    final result = await const MediaStorageService().uploadImageFile(
      photo,
      folder: 'groups/$groupId',
      fileName: 'profile_${DateTime.now().millisecondsSinceEpoch}.jpg',
      maxBytes: MediaSizeLimits.avatarMaxImageBytes,
    );
    await updateGroupInfo(groupId: groupId, photoUrl: result.url);
    return result.url;
  }

  /// Persist group permissions map to Firestore.
  Future<void> updateGroupPermissions({
    required String groupId,
    required Map<String, dynamic> permissions,
  }) async {
    await _firestore
        .collection(AppConstants.groupsCollection)
        .doc(groupId)
        .update({'permissions': permissions});
  }

  /// Generate and persist a new invite link, invalidating the old one.
  Future<String> regenerateInviteLink(String groupId) async {
    final inviteCode = const Uuid().v4().substring(0, 8);
    final newLink = 'https://postgram.app/join/group/$inviteCode';
    await _firestore
        .collection(AppConstants.groupsCollection)
        .doc(groupId)
        .update({'inviteLink': newLink});
    return newLink;
  }

  /// Revoke the current invite link so it can no longer be used.
  Future<void> revokeInviteLink(String groupId) async {
    await _firestore
        .collection(AppConstants.groupsCollection)
        .doc(groupId)
        .update({'inviteLink': ''});
  }

  /// Delete a group entirely (danger zone).
  Future<void> deleteGroup(String groupId) async {
    await _firestore
        .collection(AppConstants.groupsCollection)
        .doc(groupId)
        .delete();
  }

  // ===========================================================================
  // INVITATIONS
  // ===========================================================================

  /// Send a join invitation to a user.
  Future<void> sendInvitation({
    required String groupId,
    required String groupName,
    required String fromUid,
    required String toUid,
  }) async {
    await _firestore.collection('group_invitations').add({
      'groupId': groupId,
      'groupName': groupName,
      'fromUid': fromUid,
      'toUid': toUid,
      'status': 'pending',
      'createdAt': DateTime.now().toIso8601String(),
    });
  }

  /// Invite several users at once. Existing members are skipped so no
  /// duplicate invitations are created. Returns the number sent.
  Future<int> inviteMembers({
    required String groupId,
    required String groupName,
    required String fromUid,
    required List<String> toUids,
    required Set<String> existingMemberUids,
  }) async {
    final batch = _firestore.batch();
    var sent = 0;
    for (final uid in toUids) {
      if (uid.isEmpty || uid == fromUid || existingMemberUids.contains(uid)) {
        continue;
      }
      batch.set(_firestore.collection('group_invitations').doc(), {
        'groupId': groupId,
        'groupName': groupName,
        'fromUid': fromUid,
        'toUid': uid,
        'status': 'pending',
        'createdAt': DateTime.now().toIso8601String(),
      });
      sent++;
    }
    if (sent > 0) await batch.commit();
    return sent;
  }

  /// Invitations received by a user (pending).
  Stream<List<Map<String, dynamic>>> streamReceivedInvitations(String uid) {
    return _firestore
        .collection('group_invitations')
        .where('toUid', isEqualTo: uid)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map(
            (snap) => snap.docs.map((d) => {'id': d.id, ...d.data()}).toList());
  }

  /// Invitations sent by a user.
  Stream<List<Map<String, dynamic>>> streamSentInvitations(String uid) {
    return _firestore
        .collection('group_invitations')
        .where('fromUid', isEqualTo: uid)
        .snapshots()
        .map(
            (snap) => snap.docs.map((d) => {'id': d.id, ...d.data()}).toList());
  }

  /// Accept an invitation (joins the group).
  Future<void> acceptInvitation(Map<String, dynamic> invitation) async {
    final id = invitation['id'] as String;
    await _firestore.collection('group_invitations').doc(id).update({
      'status': 'accepted',
    });
    await addMember(
      groupId: invitation['groupId'] as String,
      userUid: invitation['toUid'] as String,
      currentUid: invitation['toUid'] as String,
    );
  }

  /// Decline an invitation.
  Future<void> declineInvitation(String invitationId) async {
    await _firestore
        .collection('group_invitations')
        .doc(invitationId)
        .update({'status': 'declined'});
  }

  // ===========================================================================
  // JOIN REQUESTS (memberApproval flow)
  // ===========================================================================

  /// File a request to join a group that requires admin approval. Idempotent —
  /// re-requesting overwrites the same pending document. The document id is
  /// `${groupId}_${requesterUid}` so each (group, user) pair has one request.
  Future<void> requestToJoin({
    required String groupId,
    required String groupName,
    required String requesterUid,
    required String requesterName,
  }) async {
    await _firestore
        .collection('group_join_requests')
        .doc('${groupId}_$requesterUid')
        .set({
      'groupId': groupId,
      'groupName': groupName,
      'requesterUid': requesterUid,
      'requesterName': requesterName,
      'status': 'pending',
      'createdAt': DateTime.now().toIso8601String(),
    });
  }

  /// Pending join requests for a group (admin/owner review list).
  Stream<List<Map<String, dynamic>>> streamJoinRequests(String groupId) {
    return _firestore
        .collection('group_join_requests')
        .where('groupId', isEqualTo: groupId)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map(
            (snap) => snap.docs.map((d) => {'id': d.id, ...d.data()}).toList());
  }

  /// Join requests filed by the current user (any status).
  Stream<List<Map<String, dynamic>>> streamMyJoinRequests(String uid) {
    return _firestore
        .collection('group_join_requests')
        .where('requesterUid', isEqualTo: uid)
        .snapshots()
        .map(
            (snap) => snap.docs.map((d) => {'id': d.id, ...d.data()}).toList());
  }

  /// Whether the user already has a pending request for this group.
  Future<bool> hasPendingJoinRequest(String groupId, String uid) async {
    final snap = await _firestore
        .collection('group_join_requests')
        .where('groupId', isEqualTo: groupId)
        .where('requesterUid', isEqualTo: uid)
        .where('status', isEqualTo: 'pending')
        .limit(1)
        .get();
    return snap.docs.isNotEmpty;
  }

  /// Approve or reject a join request. Approving also adds the requester as a
  /// member (admin update path). The request doc id is `${groupId}_${uid}`.
  Future<void> resolveJoinRequest({
    required String groupId,
    required String requesterUid,
    required bool approve,
  }) async {
    await _firestore
        .collection('group_join_requests')
        .doc('${groupId}_$requesterUid')
        .update({'status': approve ? 'approved' : 'rejected'});
    if (approve) {
      await addMember(
        groupId: groupId,
        userUid: requesterUid,
        currentUid: requesterUid,
      );
    }
  }

  // ===========================================================================
  // PINNED MESSAGES
  // ===========================================================================

  /// Pinned messages of a group.
  Stream<List<Map<String, dynamic>>> streamPinnedMessages(String groupId) {
    return _firestore
        .collection(AppConstants.groupsCollection)
        .doc(groupId)
        .collection('pinned_messages')
        .orderBy('pinnedAt', descending: true)
        .snapshots()
        .map(
            (snap) => snap.docs.map((d) => {'id': d.id, ...d.data()}).toList());
  }

  /// Pin a message.
  Future<void> pinMessage({
    required String groupId,
    required String messageId,
    required String senderName,
    required String text,
  }) async {
    await _firestore
        .collection(AppConstants.groupsCollection)
        .doc(groupId)
        .collection('pinned_messages')
        .doc(messageId)
        .set({
      'senderName': senderName,
      'text': text,
      'pinnedAt': DateTime.now().toIso8601String(),
    });
  }

  /// Unpin a message.
  Future<void> unpinMessage(String groupId, String messageId) async {
    await _firestore
        .collection(AppConstants.groupsCollection)
        .doc(groupId)
        .collection('pinned_messages')
        .doc(messageId)
        .delete();
  }

  // ===========================================================================
  // MEMBERSHIP HELPERS
  // ===========================================================================

  /// Member uids stream for member lists.
  Stream<List<String>> streamMemberUids(String groupId) {
    return _firestore
        .collection(AppConstants.groupsCollection)
        .doc(groupId)
        .snapshots()
        .map((doc) {
      final data = doc.data() ?? {};
      return List<String>.from(data['memberUids'] ?? []);
    });
  }
}
