import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formio/core/network/api_client.dart';
import 'package:formio/core/storage/token_storage.dart';
import 'package:formio/features/auth/data/auth_repository_impl.dart';
import 'package:formio/features/auth/domain/auth_repository.dart';
import 'package:mocktail/mocktail.dart';

class _MemoryStorage extends Mock implements TokenStorage {
  AuthTokens? tokens;
  @override
  Future<AuthTokens?> read() async => tokens;
  @override
  Future<void> save(AuthTokens t) async => tokens = t;
  @override
  Future<void> clear() async => tokens = null;
}

/// Responde según la ruta con un envelope fijo.
class _Adapter implements HttpClientAdapter {
  _Adapter(this.responses);
  final Map<String, (int, Map<String, dynamic>)> responses;
  final bodies = <String, dynamic>{};

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    bodies[options.path] = options.data;
    final (status, body) = responses[options.path]!;
    return ResponseBody.fromString(jsonEncode(body), status, headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> tokens(String access, {bool temporal = false}) => {
      'success': true,
      'data': {'accessToken': access, 'refreshToken': 'r-$access', 'debeCambiarPassword': temporal, 'roles': ['alumno']},
    };

void main() {
  late _MemoryStorage storage;

  AuthRepositoryImpl repo(_Adapter adapter) {
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))..httpClientAdapter = adapter;
    return AuthRepositoryImpl(publicDio: dio, api: ApiClient(dio), storage: storage);
  }

  setUp(() => storage = _MemoryStorage());

  test('login con temporal: guarda los tokens marcados y avisa que hay que cambiarla', () async {
    final r = repo(_Adapter({'/api/auth/login': (200, tokens('a1', temporal: true))}));
    expect(await r.login(email: 'a@formio.app', password: 'Temp0ral1234'), isTrue);
    expect(storage.tokens!.mustChangePassword, isTrue);
    expect(await r.mustChangePassword(), isTrue);
  });

  test('cambiar la contraseña manda actual y nueva, y guarda los tokens nuevos sin la marca', () async {
    storage.tokens = const AuthTokens(accessToken: 'a1', refreshToken: 'r1', mustChangePassword: true);
    final adapter = _Adapter({'/api/auth/cambiar-password': (200, tokens('a2'))});
    await repo(adapter).changePassword(current: 'Temp0ral1234', next: 'nueva12345');

    expect(adapter.bodies['/api/auth/cambiar-password'], {'passwordActual': 'Temp0ral1234', 'passwordNueva': 'nueva12345'});
    expect(storage.tokens!.accessToken, 'a2');
    expect(storage.tokens!.mustChangePassword, isFalse);
  });

  test('cambiar la contraseña: los errores de validación vuelven por campo', () async {
    storage.tokens = const AuthTokens(accessToken: 'a1', refreshToken: 'r1', mustChangePassword: true);
    final r = repo(_Adapter({
      '/api/auth/cambiar-password': (
        400,
        {
          'success': false,
          'error': {
            'code': 'VALIDACION',
            'message': 'Datos inválidos',
            'details': [
              {'campo': 'PasswordNueva', 'mensaje': 'La contraseña nueva tiene que ser distinta de la actual.'},
            ],
          },
        }
      ),
    }));
    await expectLater(
      r.changePassword(current: 'x', next: 'x'),
      throwsA(isA<AuthFailure>().having((f) => f.fields['passwordNueva'], 'passwordNueva', 'La contraseña nueva tiene que ser distinta de la actual.')),
    );
    expect(storage.tokens!.accessToken, 'a1');
  });

  test('un 403 DEBE_CAMBIAR_PASSWORD marca la sesión guardada', () async {
    storage.tokens = const AuthTokens(accessToken: 'a1', refreshToken: 'r1');
    final r = repo(_Adapter({}));
    await r.markPasswordChangeRequired();
    expect(storage.tokens!.mustChangePassword, isTrue);
    expect(storage.tokens!.accessToken, 'a1');
  });

  test('el login de un desactivado da el mensaje claro', () async {
    final r = repo(_Adapter({
      '/api/auth/login': (401, {'success': false, 'error': {'code': 'USUARIO_DESACTIVADO', 'message': 'x'}}),
    }));
    await expectLater(r.login(email: 'a@formio.app', password: 'x'), throwsA(isA<AuthFailure>().having((f) => f.message, 'message', kMensajeDesactivado)));
  });
}
