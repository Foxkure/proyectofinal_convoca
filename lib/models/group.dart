import 'package:cloud_firestore/cloud_firestore.dart';

/// Roles posibles dentro de un grupo.
class GroupRole {
  GroupRole._();
  static const admin = 'admin';
  static const member = 'member';
}

/// Documento `groups/{groupId}`.
///
/// `members` es un mapa `uid -> rol` (fuente de verdad de los roles).
/// `memberIds` duplica las llaves de `members` para poder consultar
/// "mis grupos" con `arrayContains` (las reglas exigen que estén sincronizados).
class Group {
  const Group({
    required this.id,
    required this.name,
    required this.description,
    required this.inviteCode,
    required this.createdBy,
    required this.members,
  });

  final String id;
  final String name;
  final String description;
  final String inviteCode;
  final String createdBy;
  final Map<String, String> members;

  bool isMember(String? uid) => uid != null && members.containsKey(uid);
  bool isAdmin(String? uid) => uid != null && members[uid] == GroupRole.admin;
  int get memberCount => members.length;

  factory Group.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    final rawMembers = (data['members'] as Map<String, dynamic>?) ?? const {};
    return Group(
      id: doc.id,
      name: (data['name'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      inviteCode: (data['inviteCode'] as String?) ?? '',
      createdBy: (data['createdBy'] as String?) ?? '',
      members: rawMembers.map((k, v) => MapEntry(k, v.toString())),
    );
  }
}
