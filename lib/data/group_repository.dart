import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/errors.dart';
import '../models/group.dart';
import 'auth_repository.dart';
import 'firebase_providers.dart';

class GroupRepository {
  GroupRepository(this._db);

  final FirebaseFirestore _db;

  // Sin caracteres ambiguos (0/O, 1/I/L).
  static const _codeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  final _random = Random.secure();

  CollectionReference<Map<String, dynamic>> get _groups =>
      _db.collection('groups');
  CollectionReference<Map<String, dynamic>> get _codes =>
      _db.collection('inviteCodes');

  /// Grupos donde el usuario es miembro, en tiempo real.
  Stream<List<Group>> watchMyGroups(String uid) {
    return _groups.where('memberIds', arrayContains: uid).snapshots().map((
      snap,
    ) {
      final groups = snap.docs.map(Group.fromDoc).toList();
      groups.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      return groups;
    });
  }

  Stream<Group?> watchGroup(String groupId) => _groups
      .doc(groupId)
      .snapshots()
      .map((snap) => snap.exists ? Group.fromDoc(snap) : null);

  String _newCode() => List.generate(
    6,
    (_) => _codeAlphabet[_random.nextInt(_codeAlphabet.length)],
  ).join();

  /// Crea un grupo con el usuario como administrador y reserva un código de
  /// invitación único en `inviteCodes/{code}` (escritura atómica en batch).
  Future<String> createGroup({
    required String uid,
    required String name,
    required String description,
  }) async {
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = _newCode();
      final codeRef = _codes.doc(code);
      if ((await codeRef.get()).exists) continue;

      final groupRef = _groups.doc();
      final batch = _db.batch()
        ..set(groupRef, {
          'name': name.trim(),
          'description': description.trim(),
          'inviteCode': code,
          'createdBy': uid,
          'createdAt': FieldValue.serverTimestamp(),
          'members': {uid: GroupRole.admin},
          'memberIds': [uid],
        })
        ..set(codeRef, {'groupId': groupRef.id});
      await batch.commit();
      return groupRef.id;
    }
    throw const AppException(
      'No se pudo generar un código único. Inténtalo de nuevo.',
    );
  }

  /// Se une a un grupo a partir de su código de invitación.
  /// Devuelve el id del grupo.
  Future<String> joinByCode({required String uid, required String code}) async {
    final codeSnap = await _codes.doc(code.trim().toUpperCase()).get();
    final groupId = codeSnap.data()?['groupId'] as String?;
    if (!codeSnap.exists || groupId == null) {
      throw const AppException('El código de invitación no existe.');
    }

    final groupRef = _groups.doc(groupId);

    // Solo los miembros pueden leer el grupo: si la lectura funciona y ya
    // aparecemos en él, no hay nada que hacer.
    try {
      final snap = await groupRef.get();
      if (snap.exists && Group.fromDoc(snap).isMember(uid)) {
        throw const AppException('Ya eres miembro de este grupo.');
      }
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied') rethrow;
    }

    // Las reglas solo permiten agregarse a uno mismo con rol "member".
    await groupRef.update({
      'members.$uid': GroupRole.member,
      'memberIds': FieldValue.arrayUnion([uid]),
    });
    return groupId;
  }
}

final groupRepositoryProvider = Provider<GroupRepository>(
  (ref) => GroupRepository(ref.watch(firestoreProvider)),
);

final myGroupsProvider = StreamProvider.autoDispose<List<Group>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(groupRepositoryProvider).watchMyGroups(uid);
});

final groupProvider = StreamProvider.autoDispose.family<Group?, String>(
  (ref, groupId) => ref.watch(groupRepositoryProvider).watchGroup(groupId),
);
