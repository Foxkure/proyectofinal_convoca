import 'package:firebase_auth/firebase_auth.dart';

/// Error de dominio con un mensaje listo para mostrar al usuario.
class AppException implements Exception {
  const AppException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Convierte cualquier error (Firebase u otro) en un mensaje en español.
String friendlyError(Object error) {
  if (error is AppException) return error.message;
  if (error is FirebaseAuthException) return _authMessage(error.code);
  if (error is FirebaseException) return _firestoreMessage(error.code);
  return 'Ocurrió un error inesperado. Inténtalo de nuevo.';
}

String _authMessage(String code) {
  switch (code) {
    case 'invalid-email':
      return 'El correo electrónico no es válido.';
    case 'user-disabled':
      return 'Esta cuenta ha sido deshabilitada.';
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
    case 'INVALID_LOGIN_CREDENTIALS':
      return 'Correo o contraseña incorrectos.';
    case 'email-already-in-use':
      return 'Ya existe una cuenta con este correo.';
    case 'weak-password':
      return 'La contraseña es demasiado débil (mínimo 6 caracteres).';
    case 'too-many-requests':
      return 'Demasiados intentos. Espera un momento e inténtalo de nuevo.';
    case 'network-request-failed':
      return 'Sin conexión a internet. Revisa tu red.';
    case 'operation-not-allowed':
      return 'El inicio de sesión con correo no está habilitado en Firebase.';
    case 'requires-recent-login':
      return 'Vuelve a iniciar sesión para continuar.';
    default:
      return 'Error de autenticación ($code).';
  }
}

String _firestoreMessage(String code) {
  switch (code) {
    case 'permission-denied':
      return 'No tienes permiso para realizar esta acción.';
    case 'unavailable':
      return 'Servicio no disponible. Revisa tu conexión.';
    case 'not-found':
      return 'El elemento no existe.';
    case 'already-exists':
      return 'El elemento ya existe.';
    default:
      return 'Error del servidor ($code).';
  }
}
