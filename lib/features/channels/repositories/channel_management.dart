import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/channels/models/channel_models.dart';
import 'package:postgram/shared/models/channel_model.dart';

/// Membership, moderation and settings operations for a channel.
///
/// All data lives under `channels/{channelId}` plus its sub-collections:
/// `members`, `bans`, `reports`, `scheduled_posts`, `invites` and
/// `invitations`. The owning [ChannelRepository] calls these helpers so
/// screens have one entry point.
class ChannelManagement {
  ChannelManagement(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _channelsRef =>
      _firestore.collection(AppConstants.channelsCollection);

  DocumentReference<Map<String, dynamic>> _channelRef(String channelId) =>
      _channelsRef.doc(channelId);

  CollectionReference<Map<String, dynamic>> _sub(
    String channelId,
    String name,
  ) =>
      _channelRef(channelId).collection(name);

  // ---------------------------------------------------------------- members

  /// Live member list, highest role first.
  Stream<List<ChannelMember>> streamMembers(String channelId) {
    if (channelId.isEmpty) return Stream.value(const []);
    return _sub(channelId, 'members')
        .orderBy('roleRank', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(ChannelMember.fromDoc).toList());
  }

  Stream<ChannelMember?> streamMember(String channelId, String uid) {
    if (channelId.isEmpty || uid.isEmpty) return Stream.value(null);
    return _sub(channelId, 'members').doc(uid).snapshots().map((doc) =>
        doc.exists ? ChannelMember.fromDoc(doc) : null);
  }

  Future<ChannelMember?> getMember(String channelId, String uid) async {
    if (channelId.isEmpty || uid.isEmpty) return null;
    final doc = await _sub(channelId, 'members').doc(uid).get();
    return doc.exists ? ChannelMember.fromDoc(doc) : null;
  }

  // ------------------------------------------------------------------ roles

  Future<void> setMemberRole({
    required String channelId,
    required String uid,
    required ChannelRole role,
  }) async {
    if (role == ChannelRole.owner) {
      throw StateError('Use transferOwnership to change the channel owner.');
    }
    final channel = await _channelRef(channelId).get();
    final data = channel.data() ?? <String, dynamic>{};
    if (data['ownerUid'] == uid) {
      throw StateError('The channel owner keeps the owner role.');
    }
    final admins = List<String>.from(data['adminUids'] as List? ?? const []);
    final nextAdmins = role == ChannelRole.admin
        ? ({...admins, uid}).toList()
        : admins.where((value) => value != uid).toList();
    final batch = _firestore.batch();
    batch.update(_channelRef(channelId), {
      'adminUids': nextAdmins,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(
      _sub(channelId, 'members').doc(uid),
      {'role': role.id, 'roleRank': role.rank},
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  /// Makes [uid] the channel owner and demotes the previous owner to admin.
  Future<void> transferOwnership({
    required String channelId,
    required String uid,
  }) async {
    final channel = await _channelRef(channelId).get();
    final data = channel.data() ?? <String, dynamic>{};
    final previousOwner = data['ownerUid'] as String? ?? '';
    if (previousOwner == uid) return;
    final admins = List<String>.from(data['adminUids'] as List? ?? const []);
    final batch = _firestore.batch();
    batch.update(_channelRef(channelId), {
      'ownerUid': uid,
      'adminUids': ({...admins, uid, previousOwner}).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(
      _sub(channelId, 'members').doc(uid),
      {'role': ChannelRole.owner.id, 'roleRank': ChannelRole.owner.rank},
      SetOptions(merge: true),
    );
    if (previousOwner.isNotEmpty) {
      batch.set(
        _sub(channelId, 'members').doc(previousOwner),
        {'role': ChannelRole.admin.id, 'roleRank': ChannelRole.admin.rank},
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  // ------------------------------------------------------------- membership

  /// Adds [uid] to the channel and stores their profile on the member doc.
  Future<void> addMember({
    required String channelId,
    required String uid,
    String displayName = '',
    String username = '',
    String? photoUrl,
    ChannelRole role = ChannelRole.member,
    String? invitedBy,
  }) async {
    final channel = await _channelRef(channelId).get();
    if (!channel.exists) throw StateError('Channel not found.');
    final data = channel.data() ?? <String, dynamic>{};
    final ownerUid = data['ownerUid'] as String? ?? '';
    final subscribed = List<String>.from(
        data['subscriberUids'] as List? ?? [ownerUid]);
    final batch = _firestore.batch();
    if (!subscribed.contains(uid)) {
      final next = [...subscribed.where((value) => value.isNotEmpty), uid];
      batch.update(_channelRef(channelId), {
        'subscriberUids': next,
        'subscribersCount': next.length,
      });
    }
    batch.set(
      _sub(channelId, 'members').doc(uid),
      {
        ...ChannelMember(
          uid: uid,
          displayName: displayName,
          username: username,
          photoUrl: photoUrl,
          role: role,
          joinedAt: DateTime.now(),
          invitedBy: invitedBy,
        ).toMap(),
        'roleRank': role.rank,
      },
    );
    await batch.commit();
  }

  /// Removes a member (kick) and drops the profile document.
  Future<void> removeMember({
    required String channelId,
    required String uid,
  }) async {
    final channel = await _channelRef(channelId).get();
    final data = channel.data() ?? <String, dynamic>{};
    if (data['ownerUid'] == uid) {
      throw StateError('The owner cannot be removed from their channel.');
    }
    final subscribed = List<String>.from(data['subscriberUids'] as List? ??
        [data['ownerUid'] as String? ?? '']);
    final next = subscribed.where((value) => value != uid).toList();
    final admins = List<String>.from(data['adminUids'] as List? ?? const [])
        .where((value) => value != uid)
        .toList();
    final batch = _firestore.batch();
    batch.update(_channelRef(channelId), {
      'subscriberUids': next,
      'subscribersCount': next.length,
      'adminUids': admins,
    });
    batch.delete(_sub(channelId, 'members').doc(uid));
    await batch.commit();
  }

  // ------------------------------------------------------------------- mute

  Future<void> muteMember({
    required String channelId,
    required String uid,
    Duration? duration,
    String? reason,
  }) async {
    await _sub(channelId, 'members').doc(uid).set({
      'mutedUntil': duration == null
          ? null
          : Timestamp.fromDate(DateTime.now().add(duration)),
      'mutedReason': reason,
      'mutedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> unmuteMember({
    required String channelId,
    required String uid,
  }) async {
    await _sub(channelId, 'members').doc(uid).set({
      'mutedUntil': null,
      'mutedReason': null,
    }, SetOptions(merge: true));
  }

  Stream<List<ChannelMember>> streamMutedMembers(String channelId) {
    return streamMembers(channelId)
        .map((members) => members.where((m) => m.isMuted).toList());
  }

  // ------------------------------------------------------------------- bans

  Stream<List<ChannelBan>> streamBans(String channelId) {
    if (channelId.isEmpty) return Stream.value(const []);
    return _sub(channelId, 'bans')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(ChannelBan.fromDoc).toList());
  }

  Future<void> banMember({
    required String channelId,
    required String uid,
    required String bannedBy,
    String displayName = '',
    String username = '',
    String? reason,
    Duration? duration,
  }) async {
    final channel = await _channelRef(channelId).get();
    final data = channel.data() ?? <String, dynamic>{};
    if (data['ownerUid'] == uid) {
      throw StateError('The channel owner cannot be banned.');
    }
    final subscribed = List<String>.from(data['subscriberUids'] as List? ??
        [data['ownerUid'] as String? ?? '']);
    final next = subscribed.where((value) => value != uid).toList();
    final batch = _firestore.batch();
    batch.update(_channelRef(channelId), {
      'subscriberUids': next,
      'subscribersCount': next.length,
    });
    batch.set(
      _sub(channelId, 'bans').doc(uid),
      ChannelBan(
        uid: uid,
        displayName: displayName,
        username: username,
        reason: reason,
        bannedBy: bannedBy,
        permanent: duration == null,
        expiresAt: duration == null ? null : DateTime.now().add(duration),
      ).toMap(),
    );
    batch.delete(_sub(channelId, 'members').doc(uid));
    await batch.commit();
  }

  Future<void> unbanMember({
    required String channelId,
    required String uid,
  }) async {
    await _sub(channelId, 'bans').doc(uid).delete();
  }

  Future<bool> isBanned(String channelId, String uid) async {
    if (channelId.isEmpty || uid.isEmpty) return false;
    final doc = await _sub(channelId, 'bans').doc(uid).get();
    if (!doc.exists) return false;
    return ChannelBan.fromDoc(doc).isActive;
  }

  // ---------------------------------------------------------------- reports

  Stream<List<ChannelReport>> streamReports(
    String channelId, {
    bool pendingOnly = true,
  }) {
    if (channelId.isEmpty) return Stream.value(const []);
    final query = pendingOnly
        ? _sub(channelId, 'reports').where('status', isEqualTo: 'pending')
        : _sub(channelId, 'reports');
    return query
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((snap) => snap.docs.map(ChannelReport.fromDoc).toList());
  }

  /// Files a report against a post.
  Future<void> reportPost({
    required String channelId,
    required String postId,
    required String reporterUid,
    required String targetContent,
    String targetAuthor = '',
    String reason = 'other',
    String details = '',
  }) async {
    final priority = switch (reason) {
      'harassment' || 'violence' || 'illegal' => 'high',
      'spam' || 'misinformation' => 'medium',
      _ => 'low',
    };
    await _sub(channelId, 'reports').add(
      ChannelReport(
        id: '',
        targetId: postId,
        reporterUid: reporterUid,
        targetContent: targetContent,
        targetAuthor: targetAuthor,
        reason: reason,
        details: details,
        priority: priority,
      ).toMap(),
    );
  }

  /// Approve, remove or escalate a report. Removing also deletes the post.
  Future<void> resolveReport({
    required String channelId,
    required String reportId,
    required String action,
    required String moderatorUid,
    String? targetId,
  }) async {
    final status = switch (action) {
      'approved' => 'approved',
      'removed' => 'removed',
      'escalated' => 'escalated',
      _ => action,
    };
    final batch = _firestore.batch();
    batch.update(_sub(channelId, 'reports').doc(reportId), {
      'status': status,
      'reviewedBy': moderatorUid,
      'reviewedAt': FieldValue.serverTimestamp(),
    });
    if (status == 'removed' && (targetId ?? '').isNotEmpty) {
      batch.delete(_sub(channelId, 'posts').doc(targetId));
    }
    await batch.commit();
  }

  // ---------------------------------------------------- pinned & scheduled

  /// Pinned posts, newest pin first.
  Stream<List<ChannelPostDoc>> streamPinnedPosts(String channelId) {
    if (channelId.isEmpty) return Stream.value(const []);
    return _sub(channelId, 'posts')
        .where('isPinned', isEqualTo: true)
        .orderBy('pinnedAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) => snap.docs.map(ChannelPostDoc.fromDoc).toList());
  }

  /// Recent channel posts (pin picker and quick actions).
  Stream<List<ChannelPostDoc>> streamRecentPosts(
    String channelId, {
    int limit = 30,
  }) {
    if (channelId.isEmpty) return Stream.value(const []);
    return _sub(channelId, 'posts')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(ChannelPostDoc.fromDoc).toList());
  }

  Future<void> setPostPinned({
    required String channelId,
    required String postId,
    required bool pinned,
  }) async {
    await _sub(channelId, 'posts').doc(postId).set({
      'isPinned': pinned,
      'pinnedAt': pinned ? FieldValue.serverTimestamp() : null,
    }, SetOptions(merge: true));
  }

  /// Channel posts scheduled for later.
  Stream<List<ChannelScheduledPost>> streamScheduledPosts(String channelId) {
    if (channelId.isEmpty) return Stream.value(const []);
    return _sub(channelId, 'scheduled_posts')
        .orderBy('scheduledFor')
        .snapshots()
        .map((snap) =>
            snap.docs.map(ChannelScheduledPost.fromDoc).toList());
  }

  Future<String> schedulePost({
    required String channelId,
    required String content,
    required DateTime scheduledFor,
    required String createdBy,
    String? mediaUrl,
  }) async {
    final doc = await _sub(channelId, 'scheduled_posts').add({
      'content': content,
      if (mediaUrl != null) 'mediaUrl': mediaUrl,
      'scheduledFor': Timestamp.fromDate(scheduledFor),
      'createdBy': createdBy,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  Future<void> rescheduleChannelPost({
    required String channelId,
    required String postId,
    required DateTime scheduledFor,
  }) async {
    await _sub(channelId, 'scheduled_posts').doc(postId).update({
      'scheduledFor': Timestamp.fromDate(scheduledFor),
    });
  }

  Future<void> deleteScheduledChannelPost({
    required String channelId,
    required String postId,
  }) async {
    await _sub(channelId, 'scheduled_posts').doc(postId).delete();
  }

  /// Publishes a scheduled post immediately and removes it from the queue.
  Future<void> publishScheduledChannelPost({
    required String channelId,
    required String postId,
    required String publisherUid,
  }) async {
    final doc = await _sub(channelId, 'scheduled_posts').doc(postId).get();
    final data = doc.data();
    if (data == null) return;
    final batch = _firestore.batch();
    batch.set(_sub(channelId, 'posts').doc(), {
      'content': (data['content'] as String?) ?? '',
      'mediaUrl': data['mediaUrl'],
      'publisherUid': publisherUid,
      'viewsCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.delete(doc.reference);
    await batch.commit();
  }

  // --------------------------------------------------------------- settings

  /// Per-role permission matrix, stored as `permissions.{role}` on the
  /// channel document.
  Future<void> updateRolePermissions({
    required String channelId,
    required String role,
    required Map<String, bool> permissions,
  }) async {
    await _channelRef(channelId).set({
      'permissions': {role: permissions},
    }, SetOptions(merge: true));
  }

  Future<void> updateNotificationLevel({
    required String channelId,
    required String uid,
    required ChannelNotificationLevel level,
  }) async {
    await _sub(channelId, 'members').doc(uid).set({
      'notifications': level.id,
    }, SetOptions(merge: true));
  }

  Future<void> updateChannelRules({
    required String channelId,
    required List<String> rules,
  }) async {
    await _channelRef(channelId).update({
      'rules': rules,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> acknowledgeRules({
    required String channelId,
    required String uid,
  }) async {
    await _sub(channelId, 'members').doc(uid).set({
      'rulesAcknowledgedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ---------------------------------------------------------------- invites

  Stream<List<ChannelInvite>> streamInvites(String channelId) {
    if (channelId.isEmpty) return Stream.value(const []);
    return _sub(channelId, 'invites')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(ChannelInvite.fromDoc).toList());
  }

  Future<ChannelInvite> createInvite({
    required String channelId,
    required String createdBy,
    String permission = 'allow',
    int maxUses = 100,
    Duration expiresIn = const Duration(days: 7),
  }) async {
    final code = _inviteCode();
    final invite = ChannelInvite(
      code: code,
      permission: permission,
      maxUses: maxUses,
      uses: 0,
      createdBy: createdBy,
      createdAt: DateTime.now(),
      expiresAt: DateTime.now().add(expiresIn),
      active: true,
    );
    await _sub(channelId, 'invites')
        .doc(code)
        .set(invite.toMap());
    return invite;
  }

  Future<void> revokeInvite({
    required String channelId,
    required String code,
  }) async {
    await _sub(channelId, 'invites').doc(code).update({'active': false});
  }

  Stream<List<ChannelInvitation>> streamInvitations(String channelId) {
    if (channelId.isEmpty) return Stream.value(const []);
    return _sub(channelId, 'invitations')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((snap) => snap.docs.map(ChannelInvitation.fromDoc).toList());
  }

  Future<void> sendInvitations({
    required String channelId,
    required String invitedBy,
    required List<ChannelMember> members,
  }) async {
    final batch = _firestore.batch();
    for (final member in members) {
      batch.set(
        _sub(channelId, 'invitations').doc(member.uid),
        ChannelInvitation(
          uid: member.uid,
          displayName: member.displayName,
          username: member.username,
          invitedBy: invitedBy,
          status: 'pending',
        ).toMap(),
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  // -------------------------------------------------------------- analytics

  /// Aggregated numbers for the analytics screen. Recent posts are read once
  /// and reduced in memory so no extra composite indexes are required.
  Future<ChannelAnalytics> loadAnalytics(
    String channelId, {
    Duration window = const Duration(days: 7),
    int limit = 200,
  }) async {
    final channel = await _channelRef(channelId).get();
    final data = channel.data() ?? <String, dynamic>{};
    final subscribers = (data['subscribersCount'] as num?)?.toInt() ?? 0;
    final model = ChannelModel.fromMap(data, channelId);
    final since = DateTime.now().subtract(window);
    QuerySnapshot<Map<String, dynamic>> posts;
    try {
      posts = await _sub(channelId, 'posts')
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();
    } catch (_) {
      posts = await _sub(channelId, 'posts').limit(limit).get();
    }
    var views = 0;
    var likes = 0;
    var comments = 0;
    var recent = 0;
    final top = <ChannelAnalyticsPost>[];
    for (final doc in posts.docs) {
      final post = doc.data();
      final postViews = (post['viewsCount'] as num?)?.toInt() ?? 0;
      final postLikes = (post['likesCount'] as num?)?.toInt() ?? 0;
      final postComments = (post['commentsCount'] as num?)?.toInt() ?? 0;
      final raw = post['createdAt'];
      final created = raw is Timestamp
          ? raw.toDate()
          : (raw is String ? DateTime.tryParse(raw) : null);
      views += postViews;
      likes += postLikes;
      comments += postComments;
      if (created != null && created.isAfter(since)) recent++;
      final content = (post['content'] as String? ?? '').trim();
      final title = content.isEmpty ? 'Media post' : content.split('\n').first;
      top.add(ChannelAnalyticsPost(
        id: doc.id,
        title: title,
        likes: postLikes,
        views: postViews,
        comments: postComments,
        createdAt: created,
      ));
    }
    top.sort((a, b) => b.likes.compareTo(a.likes));
    final engagement =
        views == 0 ? 0.0 : ((likes + comments) / views) * 100;
    return ChannelAnalytics(
      channel: model,
      subscribers: subscribers,
      postsRead: posts.docs.length,
      postsInWindow: recent,
      views: views,
      likes: likes,
      comments: comments,
      engagementRate: engagement,
      window: window,
      topPosts: top.take(3).toList(),
      averageViews: posts.docs.isEmpty ? 0 : views ~/ posts.docs.length,
    );
  }

  // ---------------------------------------------------------------- channel

  /// Creates the owner-role member document for channels that were created
  /// before the members sub-collection existed.
  Future<void> ensureOwnerMember({
    required String channelId,
    required String ownerUid,
    String displayName = '',
    String username = '',
    String? photoUrl,
  }) async {
    if (channelId.isEmpty || ownerUid.isEmpty) return;
    final ref = _sub(channelId, 'members').doc(ownerUid);
    final doc = await ref.get();
    if (doc.exists && doc.data()?['role'] == ChannelRole.owner.id) return;
    var resolvedName = displayName;
    var resolvedHandle = username;
    var resolvedPhoto = photoUrl;
    if (resolvedName.isEmpty || resolvedHandle.isEmpty) {
      final profile = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(ownerUid)
          .get();
      final data = profile.data() ?? <String, dynamic>{};
      if (resolvedName.isEmpty) {
        resolvedName = (data['displayName'] as String?) ?? '';
      }
      if (resolvedHandle.isEmpty) {
        resolvedHandle = (data['username'] as String?) ?? '';
      }
      resolvedPhoto ??= data['photoUrl'] as String?;
    }
    await ref.set(
      {
        ...ChannelMember(
          uid: ownerUid,
          displayName: resolvedName,
          username: resolvedHandle,
          photoUrl: resolvedPhoto,
          role: ChannelRole.owner,
          joinedAt: DateTime.now(),
        ).toMap(),
        'roleRank': ChannelRole.owner.rank,
      },
      SetOptions(merge: true),
    );
  }

  /// Permanently deletes a channel, its posts and every membership doc.
  Future<void> deleteChannel(String channelId) async {
    for (final sub in const [
      'posts',
      'members',
      'bans',
      'reports',
      'scheduled_posts',
      'invites',
      'invitations',
    ]) {
      await _deleteCollection(_sub(channelId, sub));
    }
    await _channelRef(channelId).delete();
  }

  Future<void> _deleteCollection(
    CollectionReference<Map<String, dynamic>> collection,
  ) async {
    while (true) {
      final snapshot = await collection.limit(200).get();
      if (snapshot.docs.isEmpty) return;
      final batch = _firestore.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      if (snapshot.docs.length < 200) return;
    }
  }

  String _inviteCode() {
    const alphabet = 'abcdefghjkmnpqrstuvwxyz23456789';
    final random = math.Random.secure();
    return List.generate(
      10,
      (_) => alphabet[random.nextInt(alphabet.length)],
    ).join();
  }
}

/// A channel post document as used by the pinned-post and analytics views.
class ChannelPostDoc {
  const ChannelPostDoc({
    required this.id,
    required this.content,
    this.mediaUrl,
    this.publisherUid = '',
    this.viewsCount = 0,
    this.likesCount = 0,
    this.commentsCount = 0,
    this.isPinned = false,
    this.createdAt,
  });

  final String id;
  final String content;
  final String? mediaUrl;
  final String publisherUid;
  final int viewsCount;
  final int likesCount;
  final int commentsCount;
  final bool isPinned;
  final DateTime? createdAt;

  factory ChannelPostDoc.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return ChannelPostDoc(
      id: doc.id,
      content: (data['content'] as String?) ?? '',
      mediaUrl: (data['mediaUrl'] as String?)?.isNotEmpty == true
          ? data['mediaUrl'] as String
          : null,
      publisherUid: (data['publisherUid'] as String?) ?? '',
      viewsCount: (data['viewsCount'] as num?)?.toInt() ?? 0,
      likesCount: (data['likesCount'] as num?)?.toInt() ?? 0,
      commentsCount: (data['commentsCount'] as num?)?.toInt() ?? 0,
      isPinned: data['isPinned'] == true,
      createdAt: data['createdAt'] is Timestamp
          ? (data['createdAt'] as Timestamp).toDate()
          : (data['createdAt'] is String
              ? DateTime.tryParse(data['createdAt'] as String)
              : null),
    );
  }
}

/// A scheduled channel post.
class ChannelScheduledPost {
  const ChannelScheduledPost({
    required this.id,
    required this.content,
    this.mediaUrl,
    this.scheduledFor,
    this.createdBy = '',
  });

  final String id;
  final String content;
  final String? mediaUrl;
  final DateTime? scheduledFor;
  final String createdBy;

  factory ChannelScheduledPost.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final raw = data['scheduledFor'];
    return ChannelScheduledPost(
      id: doc.id,
      content: (data['content'] as String?) ?? '',
      mediaUrl: data['mediaUrl'] as String?,
      scheduledFor: raw is Timestamp
          ? raw.toDate()
          : (raw is String ? DateTime.tryParse(raw) : null),
      createdBy: (data['createdBy'] as String?) ?? '',
    );
  }
}

/// An invitation link (`channels/{id}/invites/{code}`).
class ChannelInvite {
  const ChannelInvite({
    required this.code,
    this.permission = 'allow',
    this.maxUses = 100,
    this.uses = 0,
    this.createdBy = '',
    this.createdAt,
    this.expiresAt,
    this.active = true,
  });

  final String code;
  final String permission;
  final int maxUses;
  final int uses;
  final String createdBy;
  final DateTime? createdAt;
  final DateTime? expiresAt;
  final bool active;

  bool get isUsable =>
      active &&
      uses < maxUses &&
      (expiresAt == null || expiresAt!.isAfter(DateTime.now()));

  String get link => 'https://postgram.app/channel/join/$code';

  Map<String, dynamic> toMap() => {
        'code': code,
        'permission': permission,
        'maxUses': maxUses,
        'uses': uses,
        'createdBy': createdBy,
        'createdAt': FieldValue.serverTimestamp(),
        'expiresAt':
            expiresAt == null ? null : Timestamp.fromDate(expiresAt!),
        'active': active,
      };

  factory ChannelInvite.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    DateTime? parse(dynamic raw) => raw is Timestamp
        ? raw.toDate()
        : (raw is String ? DateTime.tryParse(raw) : null);
    return ChannelInvite(
      code: (data['code'] as String?) ?? doc.id,
      permission: (data['permission'] as String?) ?? 'allow',
      maxUses: (data['maxUses'] as num?)?.toInt() ?? 100,
      uses: (data['uses'] as num?)?.toInt() ?? 0,
      createdBy: (data['createdBy'] as String?) ?? '',
      createdAt: parse(data['createdAt']),
      expiresAt: parse(data['expiresAt']),
      active: data['active'] != false,
    );
  }
}

/// A pending invitation (`channels/{id}/invitations/{uid}`).
class ChannelInvitation {
  const ChannelInvitation({
    required this.uid,
    this.displayName = '',
    this.username = '',
    this.invitedBy = '',
    this.status = 'pending',
  });

  final String uid;
  final String displayName;
  final String username;
  final String invitedBy;
  final String status;

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'displayName': displayName,
        'username': username,
        'invitedBy': invitedBy,
        'status': status,
        'createdAt': FieldValue.serverTimestamp(),
      };

  factory ChannelInvitation.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return ChannelInvitation(
      uid: (data['uid'] as String?) ?? doc.id,
      displayName: (data['displayName'] as String?) ?? '',
      username: (data['username'] as String?) ?? '',
      invitedBy: (data['invitedBy'] as String?) ?? '',
      status: (data['status'] as String?) ?? 'pending',
    );
  }
}

class ChannelAnalyticsPost {
  const ChannelAnalyticsPost({
    required this.id,
    required this.title,
    required this.likes,
    required this.views,
    required this.comments,
    this.createdAt,
  });

  final String id;
  final String title;
  final int likes;
  final int views;
  final int comments;
  final DateTime? createdAt;
}

class ChannelAnalytics {
  const ChannelAnalytics({
    required this.channel,
    required this.subscribers,
    required this.postsRead,
    required this.postsInWindow,
    required this.views,
    required this.likes,
    required this.comments,
    required this.engagementRate,
    required this.window,
    required this.topPosts,
    required this.averageViews,
  });

  final ChannelModel channel;
  final int subscribers;
  final int postsRead;
  final int postsInWindow;
  final int views;
  final int likes;
  final int comments;
  final double engagementRate;
  final Duration window;
  final List<ChannelAnalyticsPost> topPosts;
  final int averageViews;

  bool get isEmpty => postsRead == 0;

  int get postsPerDay {
    final days = math.max(1, window.inDays);
    return (postsInWindow / days).ceil();
  }
}
