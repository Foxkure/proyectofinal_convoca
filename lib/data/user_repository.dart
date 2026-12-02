import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_user.dart';
import 'auth_repository.dart';
import 'firebase_providers.dart';

class UserRepository {
  UserRepository(this._db, this._auth);

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection('users').doc(uid);

  Stream<AppUser?> watchUser(String uid) => _doc(
    uid,
  ).snapshots().map((snap) => snap.exists ? AppUser.fromDoc(snap) : null);

  Future<void> updateName(String uid, String name) async {
    final user = _auth.currentUser;
    // set+merge por si el documento no existía (p. ej. cuentas antiguas).
    await _doc(uid).set({
      'name': name.trim(),
      'email': user?.email ?? '',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await user?.updateDisplayName(name.trim());
  }
}

final userRepositoryProvider = Provider<UserRepository>(
  (ref) => UserRepository(
    ref.watch(firestoreProvider),
    ref.watch(firebaseAuthProvider),
  ),
);

/// Perfil del usuario con sesión, en tiempo real.
final currentUserProfileProvider = StreamProvider<AppUser?>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(null);
  return ref.watch(userRepositoryProvider).watchUser(uid);
});

/// Nombre a mostrar para el usuario actual (perfil > displayName > email).
final currentDisplayNameProvider = Provider<String>((ref) {
  final profileName = ref.watch(currentUserProfileProvider).value?.name;
  if (profileName != null && profileName.isNotEmpty) return profileName;
  final user = ref.watch(authStateProvider).value;
  final display = user?.displayName;
  if (display != null && display.isNotEmpty) return display;
  return user?.email ?? 'Usuario';
});
