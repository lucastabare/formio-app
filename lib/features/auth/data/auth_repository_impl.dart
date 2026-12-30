import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/dio_factory.dart';
import '../../../core/storage/token_storage.dart';
import '../domain/auth_repository.dart';

/// Auth contra `/api/auth/login`, `/cambiar-password`, `/refresh` y `/logout`.
class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({required this.publicDio, required this.api, required this.storage});

  /// Sin Bearer: login.
  final Dio publicDio;

  /// Con Bearer: cambiar contraseña y logout (el contrato lo exige en todo
  /// salvo login/refresh).
  final ApiClient api;
  final TokenStorage storage;

  @override
  Future<bool> login({required String email, required String password}) async {
    try {
      final res = await publicDio.post<dynamic>('/api/auth/login', data: {'email': email, 'password': password});
      final tokens = parseAuthTokens(res.data);
      if (tokens == null) throw const AuthFailure('Respuesta inválida del servidor.');
      await storage.save(tokens);
      return tokens.mustChangePassword;
    } on DioException catch (e) {
      final err = ApiException.fromDio(e);
      throw AuthFailure(switch (err.code) {
        'CREDENCIALES_INVALIDAS' => 'Email o contraseña incorrectos.',
        'USUARIO_DESACTIVADO' => kMensajeDesactivado,
        'DEMASIADOS_INTENTOS' => 'Demasiados intentos. Esperá un minuto.',
        'API_KEY_INVALIDA' => 'La app no está autorizada (API key).',
        _ when e.response?.statusCode == 429 => 'Demasiados intentos. Esperá un minuto.',
        _ => err.message,
      });
    }
  }

  @override
  Future<void> changePassword({required String current, required String next}) async {
    try {
      final data = await api.post('/api/auth/cambiar-password', body: {'passwordActual': current, 'passwordNueva': next});
      final tokens = parseAuthTokens(data);
      if (tokens == null) throw const AuthFailure('Respuesta inválida del servidor.');
      await storage.save(tokens.copyWith(mustChangePassword: false));
    } on ApiException catch (e) {
      final fields = <String, String>{
        for (final d in e.details)
          if (d.campo.isNotEmpty) d.campo[0].toLowerCase() + d.campo.substring(1): d.mensaje,
      };
      throw AuthFailure(
        switch (e.code) {
          'CREDENCIALES_INVALIDAS' => 'La contraseña actual no es correcta.',
          _ when e.isNetwork => 'Sin conexión con el servidor.',
          _ => fields.isEmpty ? e.message : 'Revisá los datos.',
        },
        fields: e.code == 'CREDENCIALES_INVALIDAS' ? {'passwordActual': 'La contraseña actual no es correcta.'} : fields,
      );
    }
  }

  @override
  Future<void> logout() async {
    final tokens = await storage.read();
    if (tokens != null) {
      try {
        await api.post('/api/auth/logout', body: {'refreshToken': tokens.refreshToken});
      } catch (_) {
        // best-effort: igual se cierra la sesión local
      }
    }
    await storage.clear();
  }

  @override
  Future<bool> hasSession() async => (await storage.read()) != null;

  @override
  Future<bool> mustChangePassword() async => (await storage.read())?.mustChangePassword ?? false;

  @override
  Future<void> markPasswordChangeRequired() async {
    final tokens = await storage.read();
    if (tokens != null && !tokens.mustChangePassword) await storage.save(tokens.copyWith(mustChangePassword: true));
  }
}
