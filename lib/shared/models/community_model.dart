/// A custom community role (beyond the built-in owner / moderator / member
/// tiers). Stored inside the community document's `customRoles` array.
///
/// [permissions] holds stable permission keys (see [CommunityPermissions]);
/// label + icon rendering is a UI concern, so this model stays pure Dart.
class CommunityRole {
  final String id;
  final String name;
  final List<String> permissions;
  final List<String> memberUids;
  final int color;

  const CommunityRole({
    required this.id,
    required this.name,
    this.permissions = const [],
    this.memberUids = const [],
    this.color = 0xFF6425ED,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'permissions': permissions,
        'memberUids': memberUids,
        'color': color,
      };

  factory CommunityRole.fromMap(Map<String, dynamic> map, {String? id}) {
    return CommunityRole(
      id: (map['id'] ?? id ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      permissions: List<String>.from(map['permissions'] ?? const []),
      memberUids: List<String>.from(map['memberUids'] ?? const []),
      color: map['color'] is int ? map['color'] as int : 0xFF6425ED,
    );
  }
}

/// Known custom-role permission keys with human labels. Icons live in the UI.
class CommunityPermissions {
  const CommunityPermissions._();

  static const manageMembers = 'manageMembers';
  static const approveRequests = 'approveRequests';
  static const deletePosts = 'deletePosts';
  static const pinPosts = 'pinPosts';
  static const postAnnouncements = 'postAnnouncements';
  static const manageSettings = 'manageSettings';

  /// Ordered catalog of assignable permissions.
  static const List<(String key, String label)> catalog = [
    (manageMembers, 'Manage members'),
    (approveRequests, 'Approve join requests'),
    (deletePosts, 'Delete posts'),
    (pinPosts, 'Pin posts'),
    (postAnnouncements, 'Post announcements'),
    (manageSettings, 'Manage settings'),
  ];

  static String label(String key) => catalog
      .firstWhere(
        (entry) => entry.$1 == key,
        orElse: () => (key, key),
      )
      .$2;

  /// All permission keys (owner gets these).
  static List<String> get allKeys =>
      [for (final entry in catalog) entry.$1];
}

/// Flattens custom roles into `{permissionKey: [uid, ...]}` so Firestore rules
/// (which cannot iterate a list of maps) can check `uid in rolePermUids.<key>`.
Map<String, List<String>> buildRolePermissionIndex(List<CommunityRole> roles) {
  final index = <String, Set<String>>{};
  for (final role in roles) {
    for (final permission in role.permissions) {
      index.putIfAbsent(permission, () => <String>{}).addAll(role.memberUids);
    }
  }
  return {for (final e in index.entries) e.key: e.value.toList()};
}

class CommunityModel {
  final String id;
  final String name;
  final String description;
  final String? bannerUrl;
  final String ownerUid;
  final List<String> moderatorUids;
  final List<String> memberUids;
  final List<String> topics;
  final bool isPrivate;
  final DateTime createdAt;
  final List<CommunityRole> customRoles;

  CommunityModel({
    required this.id,
    required this.name,
    required this.description,
    this.bannerUrl,
    required this.ownerUid,
    required this.moderatorUids,
    required this.memberUids,
    required this.topics,
    this.isPrivate = false,
    required this.createdAt,
    this.customRoles = const [],
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'bannerUrl': bannerUrl,
      'ownerUid': ownerUid,
      'moderatorUids': moderatorUids,
      'memberUids': memberUids,
      'topics': topics,
      'isPrivate': isPrivate,
      'createdAt': createdAt.toIso8601String(),
      'customRoles': customRoles.map((r) => r.toMap()).toList(),
    };
  }

  factory CommunityModel.fromMap(Map<String, dynamic> map, String docId) {
    final rawRoles = map['customRoles'];
    return CommunityModel(
      id: docId,
      name: map['name'] ?? '',
      description: map['description'] ?? '',
      bannerUrl: map['bannerUrl'],
      ownerUid: map['ownerUid'] ?? '',
      moderatorUids: List<String>.from(map['moderatorUids'] ?? []),
      memberUids: List<String>.from(map['memberUids'] ?? []),
      topics: List<String>.from(map['topics'] ?? []),
      isPrivate: map['isPrivate'] ?? false,
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt']) ?? DateTime.now()
          : DateTime.now(),
      customRoles: rawRoles is List
          ? rawRoles
              .whereType<Map>()
              .map((e) =>
                  CommunityRole.fromMap(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }

  /// Owner or built-in moderator (full control, before custom roles).
  bool isOwnerOrModerator(String uid) =>
      uid.isNotEmpty && (ownerUid == uid || moderatorUids.contains(uid));

  /// Whether [uid] effectively holds [permission]: owner / moderator get every
  /// permission, custom-role members get the union of their assigned roles.
  /// Mirrors `CommunityRepository._permissionsFromData` so UI gating and the
  /// repository/rules enforcement stay in lockstep.
  bool hasPermission(String uid, String permission) {
    if (uid.isEmpty) return false;
    if (ownerUid == uid) return true;
    if (moderatorUids.contains(uid)) return true;
    for (final role in customRoles) {
      if (role.memberUids.contains(uid) &&
          role.permissions.contains(permission)) {
        return true;
      }
    }
    return false;
  }
}
