/// Validadores de formularios reutilizables (devuelven null si es válido).
class Validators {
  Validators._();

  static final _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Ingresa tu correo electrónico';
    if (!_emailRegex.hasMatch(v)) return 'Correo electrónico no válido';
    return null;
  }

  static String? password(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Ingresa tu contraseña';
    if (v.length < 6) return 'La contraseña debe tener al menos 6 caracteres';
    return null;
  }

  static String? Function(String?) confirmPassword(String Function() original) {
    return (String? value) {
      if ((value ?? '').isEmpty) return 'Confirma tu contraseña';
      if (value != original()) return 'Las contraseñas no coinciden';
      return null;
    };
  }

  static String? name(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Ingresa tu nombre';
    if (v.length < 2) return 'El nombre es demasiado corto';
    if (v.length > 60) return 'Máximo 60 caracteres';
    return null;
  }

  static String? Function(String?) requiredText(
    String fieldName, {
    int max = 100,
  }) {
    return (String? value) {
      final v = value?.trim() ?? '';
      if (v.isEmpty) return '$fieldName es obligatorio';
      if (v.length > max) return 'Máximo $max caracteres';
      return null;
    };
  }

  static String? Function(String?) optionalText({int max = 500}) {
    return (String? value) {
      if ((value?.trim().length ?? 0) > max) return 'Máximo $max caracteres';
      return null;
    };
  }

  static String? inviteCode(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Ingresa el código de invitación';
    if (!RegExp(r'^[A-Za-z0-9]{6}$').hasMatch(v)) {
      return 'El código tiene 6 caracteres alfanuméricos';
    }
    return null;
  }
}
