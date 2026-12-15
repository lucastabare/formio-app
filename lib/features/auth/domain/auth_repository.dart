/// Error de dominio con mensaje listo para mostrar.
class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract interface class AuthRepository {
  /// Inicia sesión y persiste los tokens. Lanza [AuthFailure].
  Future<void> login({required String email, required String password});

  /// Cierra sesión en el servidor (best-effort) y borra los tokens locales.
  Future<void> logout();

  /// true si hay tokens guardados.
  Future<bool> hasSession();
}
