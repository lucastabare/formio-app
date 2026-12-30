import 'package:dio/dio.dart';

import '../config/env.dart';
import '../storage/token_storage.dart';
import '../utils/json.dart';
import 'auth_interceptor.dart';

BaseOptions formioBaseOptions() => BaseOptions(
      baseUrl: Env.baseUrl,
      connectTimeout: const Duration(seconds: 15),
      // La IA puede tardar hasta 60 s del lado de la API.
      receiveTimeout: const Duration(seconds: 75),
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
    );

/// Cliente sin Bearer, para login/refresh/logout. Solo lleva la API key.
Dio createPublicDio() {
  final dio = Dio(formioBaseOptions());
  dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
    o.headers['X-Api-Key'] = Env.apiKey;
    o.extra[kSkipAuth] = true;
    h.next(o);
  }));
  return dio;
}

/// `POST /api/auth/refresh` → tokens nuevos (rota el refresh).
/// null si el servidor lo rechazó (401: REFRESH_INVALIDO / REFRESH_REUTILIZADO).
/// Lanza [UserDeactivatedException] si el usuario fue desactivado.
Future<AuthTokens?> refreshTokens(Dio publicDio, String refreshToken) async {
  try {
    final res = await publicDio.post<dynamic>('/api/auth/refresh', data: {'refreshToken': refreshToken});
    return parseAuthTokens(res.data);
  } on DioException catch (e) {
    if (errorCodeOf(e) == kUsuarioDesactivado) throw const UserDeactivatedException();
    final status = e.response?.statusCode;
    if (status == 401 || status == 400 || status == 403) return null;
    rethrow;
  }
}

/// Lee `{ accessToken, refreshToken, ... }` del envelope de login/refresh.
AuthTokens? parseAuthTokens(dynamic body) {
  final data = body is Map && body.containsKey('data') ? body['data'] : body;
  final j = asJson(data);
  final access = asString(j['accessToken']);
  final refresh = asString(j['refreshToken']);
  if (access == null || refresh == null) return null;
  return AuthTokens(accessToken: access, refreshToken: refresh, mustChangePassword: j['debeCambiarPassword'] == true);
}

/// Cliente autenticado: X-Api-Key + Bearer, con refresh automático.
Dio createAuthedDio({
  required TokenStorage storage,
  void Function()? onSessionExpired,
  void Function()? onDeactivated,
  void Function()? onPasswordChangeRequired,
}) {
  final publicDio = createPublicDio();
  final dio = Dio(formioBaseOptions());
  dio.interceptors.add(AuthInterceptor(
    apiKey: Env.apiKey,
    storage: storage,
    refresher: (rt) => refreshTokens(publicDio, rt),
    retryClient: Dio(formioBaseOptions()),
    onSessionExpired: onSessionExpired,
    onDeactivated: onDeactivated,
    onPasswordChangeRequired: onPasswordChangeRequired,
  ));
  return dio;
}
