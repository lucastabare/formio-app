import 'dart:async';

import 'package:dio/dio.dart';

import '../storage/token_storage.dart';

/// Renueva tokens a partir del refresh token. Devuelve null si el servidor
/// rechazó el refresh (sesión vencida); lanza ante errores transitorios
/// (sin red, 5xx), que no cierran la sesión.
typedef TokenRefresher = Future<AuthTokens?> Function(String refreshToken);

/// Marca en `RequestOptions.extra` para pedidos que no llevan Bearer
/// (login, refresh).
const kSkipAuth = 'formio.skipAuth';
const _kRetried = 'formio.retried';

/// Manda `X-Api-Key` en todos los pedidos y `Authorization: Bearer` en los
/// autenticados. Ante un 401 renueva el token una sola vez (los 401
/// concurrentes esperan el mismo refresh) y reintenta el pedido.
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    required this.apiKey,
    required this.storage,
    required this.refresher,
    required this.retryClient,
    this.onSessionExpired,
  });

  final String apiKey;
  final TokenStorage storage;
  final TokenRefresher refresher;

  /// Cliente usado para reintentar (sin este interceptor en cola, para no
  /// bloquearse a sí mismo).
  final Dio retryClient;
  final void Function()? onSessionExpired;

  Future<AuthTokens?>? _refreshing;

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    options.headers['X-Api-Key'] = apiKey;
    if (options.extra[kSkipAuth] != true) {
      final tokens = await storage.read();
      if (tokens != null) {
        options.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final req = err.requestOptions;
    final is401 = err.response?.statusCode == 401;
    if (!is401 || req.extra[kSkipAuth] == true || req.extra[_kRetried] == true || _isApiKeyError(err)) {
      return handler.next(err);
    }

    // Releer del almacenamiento: el worker de segundo plano (otro isolate)
    // pudo haber rotado los tokens. Reusar un refresh rotado revoca la sesión.
    storage.invalidateCache();
    final current = await storage.read();
    if (current == null) {
      onSessionExpired?.call();
      return handler.next(err);
    }

    // Si otro pedido ya renovó el token mientras este viajaba, reintentar directo.
    final sentBearer = req.headers['Authorization'];
    AuthTokens? fresh;
    if (sentBearer != null && sentBearer != 'Bearer ${current.accessToken}') {
      fresh = current;
    } else {
      try {
        fresh = await _refreshOnce(current.refreshToken);
      } catch (_) {
        return handler.next(err); // transitorio: mantener la sesión
      }
    }

    if (fresh == null) {
      await storage.clear();
      onSessionExpired?.call();
      return handler.next(err);
    }

    try {
      final retry = req.copyWith(
        headers: {...req.headers, 'Authorization': 'Bearer ${fresh.accessToken}', 'X-Api-Key': apiKey},
        extra: {...req.extra, _kRetried: true},
      );
      final response = await retryClient.fetch<dynamic>(retry);
      handler.resolve(response);
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  static bool _isApiKeyError(DioException err) {
    final body = err.response?.data;
    return body is Map && body['error'] is Map && (body['error'] as Map)['code'] == 'API_KEY_INVALIDA';
  }

  Future<AuthTokens?> _refreshOnce(String refreshToken) {
    return _refreshing ??= () async {
      try {
        final tokens = await refresher(refreshToken);
        if (tokens != null) await storage.save(tokens);
        return tokens;
      } finally {
        _refreshing = null;
      }
    }();
  }
}
