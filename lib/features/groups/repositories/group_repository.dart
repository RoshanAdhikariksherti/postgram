import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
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
  }) async {
    final groupDoc = _firestore.collection(AppConstants.groupsCollection).doc();

    final members = List<String>.from(initialMemberUids);
    if (!members.contains(ownerUid)) members.add(ownerUid);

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
    );

    await groupDoc.set(group.toMap());
    if (groupPhoto != null) {
      final result = await MediaStorageService()
          .uploadImageFile(
        groupPhoto,
        folder: 'groups/${groupDoc.id}',
        fileName: 'profile.jpg',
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
    String? category,
    String? privacy,
    String? visibility,
  }) async {
    final data = <String, dynamic>{};
    if (name != null) data['name'] = name;
    if (description != null) data['description'] = description;
    if (category != null) data['category'] = category;
    if (privacy != null) data['privacy'] = privacy;
    if (visibility != null) data['visibility'] = visibility;
    if (data.isEmpty) return;
    await _firestore
        .collection(AppConstants.groupsCollection)
        .doc(groupId)
        .update(data);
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
