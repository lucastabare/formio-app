/// Error de dominio con mensaje listo para mostrar.
class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.fields = const {}});
  final String message;

  /// Errores de validación por campo (`passwordActual`, `passwordNueva`).
  final Map<String, String> fields;

  @override
  String toString() => message;
}

/// Mensaje cuando un admin o profe desactivó al usuario.
const kMensajeDesactivado = 'Tu usuario está desactivado. Hablá con tu profe.';

abstract interface class AuthRepository {
  /// Inicia sesión y persiste los tokens. Devuelve true si la contraseña es
  /// temporal y hay que cambiarla antes de entrar. Lanza [AuthFailure].
  Future<bool> login({required String email, required String password});

  /// `POST /api/auth/cambiar-password`: guarda los tokens nuevos (ya sin la
  /// marca de contraseña temporal). Lanza [AuthFailure].
  Future<void> changePassword({required String current, required String next});

  /// Cierra sesión en el servidor (best-effort) y borra los tokens locales.
  Future<void> logout();

  /// true si hay tokens guardados.
  Future<bool> hasSession();

  /// true si la sesión guardada todavía tiene la contraseña temporal.
  Future<bool> mustChangePassword();

  /// Marca la sesión guardada como "debe cambiar la contraseña" (la API
  /// respondió 403 `DEBE_CAMBIAR_PASSWORD`).
  Future<void> markPasswordChangeRequired();
}
