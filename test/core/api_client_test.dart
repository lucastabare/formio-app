import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formio/core/network/api_client.dart';
import 'package:formio/core/network/dio_factory.dart';
import 'package:formio/core/utils/json.dart';

void main() {
  group('envelope', () {
    test('unwrap devuelve data', () {
      expect(ApiClient.unwrap({'success': true, 'data': {'x': 1}, 'error': null, 'traceId': 't'}), {'x': 1});
    });

    test('unwrap con success=false lanza ApiException', () {
      expect(
        () => ApiClient.unwrap({'success': false, 'data': null, 'error': {'code': 'CONFLICTO', 'message': 'no'}}),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'CONFLICTO')),
      );
    });

    test('fromDio lee code, message y details de validación', () {
      final req = RequestOptions(path: '/api/pesos');
      final e = DioException(
        requestOptions: req,
        response: Response(requestOptions: req, statusCode: 400, data: {
          'success': false,
          'error': {
            'code': 'VALIDACION',
            'message': 'Datos inválidos',
            'details': [
              {'campo': 'pesoKg', 'mensaje': 'El peso debe estar entre 30 y 300 kg'},
            ],
          },
        }),
      );
      final ex = ApiException.fromDio(e);
      expect(ex.code, 'VALIDACION');
      expect(ex.statusCode, 400);
      expect(ex.userMessage, 'El peso debe estar entre 30 y 300 kg');
    });

    test('sin respuesta → SIN_CONEXION', () {
      final ex = ApiException.fromDio(DioException(requestOptions: RequestOptions(path: '/x')));
      expect(ex.isNetwork, isTrue);
    });
  });

  test('parseAuthTokens lee el data del login', () {
    final t = parseAuthTokens({
      'success': true,
      'data': {
        'accessToken': 'aaa',
        'accessTokenExpira': '2026-12-14T21:00:00Z',
        'refreshToken': 'rrr',
        'refreshTokenExpira': '2027-01-13T20:00:00Z',
      },
    });
    expect(t?.accessToken, 'aaa');
    expect(t?.refreshToken, 'rrr');
    expect(t?.mustChangePassword, isFalse);
    expect(parseAuthTokens({'success': true, 'data': null}), isNull);
    final temporal = parseAuthTokens({'accessToken': 'a', 'refreshToken': 'r', 'debeCambiarPassword': true});
    expect(temporal?.mustChangePassword, isTrue);
  });

  group('json', () {
    test('números tolerantes', () {
      expect(asDouble(105), 105.0);
      expect(asDouble('104,6'), 104.6);
      expect(asInt(3.6), 4);
      expect(asDouble(null), isNull);
    });

    test('fechas de la API', () {
      expect(apiDate(DateTime(2026, 3, 7)), '2026-03-07');
      expect(apiDateTime(DateTime(2026, 3, 7, 8, 5, 9)), '2026-03-07T08:05:09');
      expect(asDate('2026-12-14'), DateTime(2026, 12, 14));
      expect(asDateTime('2026-12-14T08:30:00'), DateTime(2026, 12, 14, 8, 30));
    });
  });
}
