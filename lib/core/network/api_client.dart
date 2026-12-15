import 'package:dio/dio.dart';

/// Error de la API con el `error.code` del envelope (`VALIDACION`,
/// `IA_NO_DISPONIBLE`, `SESION_EN_CURSO`, …) y un mensaje para mostrar.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.details = const [],
  });

  final String code;
  final String message;
  final int? statusCode;

  /// `[{ campo, mensaje }]` de los errores de validación.
  final List<({String campo, String mensaje})> details;

  bool get isNetwork => code == 'SIN_CONEXION';
  bool get isAiUnavailable => code == 'IA_NO_DISPONIBLE';

  /// Mensaje para el usuario, con los detalles de validación si los hay.
  String get userMessage => details.isEmpty ? message : details.map((d) => d.mensaje).join('\n');

  @override
  String toString() => 'ApiException($code, $statusCode): $message';

  factory ApiException.fromDio(DioException e) {
    final res = e.response;
    final body = res?.data;
    if (body is Map && body['error'] is Map) {
      final err = body['error'] as Map;
      final details = <({String campo, String mensaje})>[];
      if (err['details'] is List) {
        for (final d in err['details'] as List) {
          if (d is Map) details.add((campo: '${d['campo'] ?? ''}', mensaje: '${d['mensaje'] ?? ''}'));
        }
      }
      return ApiException(
        code: '${err['code'] ?? 'ERROR'}',
        message: '${err['message'] ?? _defaultMessage(res?.statusCode)}',
        statusCode: res?.statusCode,
        details: details,
      );
    }
    if (res == null) {
      return const ApiException(code: 'SIN_CONEXION', message: 'Sin conexión con el servidor.');
    }
    return ApiException(
      code: 'HTTP_${res.statusCode}',
      message: _defaultMessage(res.statusCode),
      statusCode: res.statusCode,
    );
  }

  static String _defaultMessage(int? status) => switch (status) {
        400 => 'Datos inválidos.',
        401 => 'Sesión vencida. Volvé a ingresar.',
        403 => 'No permitido.',
        404 => 'No encontrado.',
        409 => 'Conflicto con el estado actual.',
        429 => 'Demasiados intentos. Esperá un minuto.',
        503 => 'Servicio no disponible por ahora.',
        _ => 'Algo salió mal. Probá de nuevo.',
      };
}

/// Envoltorio fino sobre Dio que desarma el envelope
/// `{ success, data, error, traceId }` y convierte errores en [ApiException].
class ApiClient {
  ApiClient(this.dio);
  final Dio dio;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => dio.get<dynamic>(path, queryParameters: _clean(query)));

  Future<dynamic> post(String path, {Object? body, Map<String, dynamic>? query, Options? options}) =>
      _send(() => dio.post<dynamic>(path, data: body, queryParameters: _clean(query), options: options));

  Future<dynamic> put(String path, {Object? body}) => _send(() => dio.put<dynamic>(path, data: body));

  Future<dynamic> delete(String path) => _send(() => dio.delete<dynamic>(path));

  Future<dynamic> _send(Future<Response<dynamic>> Function() call) async {
    try {
      final res = await call();
      return unwrap(res.data);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  /// Devuelve `data` del envelope; si la respuesta no es un envelope la
  /// devuelve tal cual.
  static dynamic unwrap(dynamic body) {
    if (body is Map && body.containsKey('success')) {
      if (body['success'] == true) return body['data'];
      final err = body['error'];
      throw ApiException(
        code: err is Map ? '${err['code'] ?? 'ERROR'}' : 'ERROR',
        message: err is Map ? '${err['message'] ?? 'Error'}' : 'Error',
      );
    }
    return body;
  }

  static Map<String, dynamic>? _clean(Map<String, dynamic>? q) {
    if (q == null) return null;
    return {
      for (final e in q.entries)
        if (e.value != null && '${e.value}'.isNotEmpty) e.key: e.value,
    };
  }
}
