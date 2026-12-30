import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Par de tokens de sesión, más si la contraseña todavía es la temporal
/// (`debeCambiarPassword` del login/refresh: mientras sea true la API solo
/// acepta `POST /api/auth/cambiar-password`).
class AuthTokens {
  const AuthTokens({required this.accessToken, required this.refreshToken, this.mustChangePassword = false});
  final String accessToken;
  final String refreshToken;
  final bool mustChangePassword;

  AuthTokens copyWith({bool? mustChangePassword}) => AuthTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
        mustChangePassword: mustChangePassword ?? this.mustChangePassword,
      );
}

/// Persistencia de tokens en el Keystore de Android (flutter_secure_storage).
/// Se lee también desde el isolate de WorkManager, por eso no depende de
/// Riverpod.
class TokenStorage {
  TokenStorage([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _kAccess = 'formio.access_token';
  static const _kRefresh = 'formio.refresh_token';
  static const _kMustChange = 'formio.debe_cambiar_password';

  AuthTokens? _cache;

  Future<AuthTokens?> read() async {
    if (_cache != null) return _cache;
    final access = await _storage.read(key: _kAccess);
    final refresh = await _storage.read(key: _kRefresh);
    if (access == null || refresh == null) return null;
    final mustChange = await _storage.read(key: _kMustChange) == 'true';
    return _cache = AuthTokens(accessToken: access, refreshToken: refresh, mustChangePassword: mustChange);
  }

  Future<void> save(AuthTokens tokens) async {
    _cache = tokens;
    await _storage.write(key: _kAccess, value: tokens.accessToken);
    await _storage.write(key: _kRefresh, value: tokens.refreshToken);
    if (tokens.mustChangePassword) {
      await _storage.write(key: _kMustChange, value: 'true');
    } else {
      await _storage.delete(key: _kMustChange);
    }
  }

  Future<void> clear() async {
    _cache = null;
    await _storage.delete(key: _kAccess);
    await _storage.delete(key: _kRefresh);
    await _storage.delete(key: _kMustChange);
  }

  /// Descarta la caché en memoria (p. ej. si otro isolate renovó los tokens).
  void invalidateCache() => _cache = null;
}
