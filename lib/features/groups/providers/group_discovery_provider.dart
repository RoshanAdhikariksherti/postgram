import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/shared/models/group_model.dart';
import 'package:postgram/shared/models/post_model.dart';

/// Discovery feed: all groups ordered by recency (Popular/Trending/Recommended
/// tabs can refine this later). Kept out of [GroupRepository] (owned by another
/// agent) so we don't clobber shared work — fold into the repository later.
final discoverGroupsProvider = StreamProvider<List<GroupModel>>((ref) {
  return FirebaseFirestore.instance
      .collection(AppConstants.groupsCollection)
      .orderBy('createdAt', descending: true)
      .limit(60)
      .snapshots()
      .map((snap) => snap.docs
          .map((doc) => GroupModel.fromMap(doc.data(), doc.id))
          .toList());
});

/// Posts authored inside a specific group (the group feed).
final groupPostsProvider =
    StreamProvider.family<List<PostModel>, String>((ref, groupId) {
  return FirebaseFirestore.instance
      .collection(AppConstants.postsCollection)
      .where('groupId', isEqualTo: groupId)
      .orderBy('createdAt', descending: true)
      .limit(60)
      .snapshots()
      .map((snap) => snap.docs
          .map((doc) => PostModel.fromMap(doc.data(), doc.id))
          .toList());
});
