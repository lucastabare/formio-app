import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formio/core/network/auth_interceptor.dart';
import 'package:formio/core/storage/token_storage.dart';
import 'package:mocktail/mocktail.dart';

class _MemoryStorage extends Mock implements TokenStorage {
  AuthTokens? tokens;
  @override
  Future<AuthTokens?> read() async => tokens;
  @override
  Future<void> save(AuthTokens t) async => tokens = t;
  @override
  Future<void> clear() async => tokens = null;
  @override
  void invalidateCache() {}
}

/// Adapter falso: responde 401 si el Bearer no es el vigente.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.validToken);
  String validToken;
  bool badApiKey = false;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    final ok = !badApiKey && options.headers['Authorization'] == 'Bearer $validToken';
    final body = ok
        ? {'success': true, 'data': {'ok': true}}
        : {'success': false, 'error': {'code': badApiKey ? 'API_KEY_INVALIDA' : 'TOKEN_EXPIRADO', 'message': 'x'}};
    return ResponseBody.fromString(
      jsonEncode(body),
      ok ? 200 : 401,
      headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _MemoryStorage storage;
  late _FakeAdapter adapter;
  late Dio dio;
  late int refreshCalls;
  late bool expired;

  Dio build({AuthTokens? Function(String rt)? refresh, bool refreshThrows = false}) {
    final retry = Dio()..httpClientAdapter = adapter;
    final d = Dio()..httpClientAdapter = adapter;
    d.interceptors.add(AuthInterceptor(
      apiKey: 'k-123',
      storage: storage,
      retryClient: retry,
      onSessionExpired: () => expired = true,
      refresher: (rt) async {
        refreshCalls++;
        if (refreshThrows) throw Exception('sin red');
        return refresh?.call(rt);
      },
    ));
    return d;
  }

  setUp(() {
    storage = _MemoryStorage()..tokens = const AuthTokens(accessToken: 'a1', refreshToken: 'r1');
    adapter = _FakeAdapter('a1');
    refreshCalls = 0;
    expired = false;
  });

  test('manda X-Api-Key y Bearer', () async {
    dio = build();
    final res = await dio.get<dynamic>('http://x/api/algo');
    expect(res.statusCode, 200);
    expect(adapter.requests.single.headers['X-Api-Key'], 'k-123');
    expect(adapter.requests.single.headers['Authorization'], 'Bearer a1');
  });

  test('skipAuth no manda Bearer pero sí la API key', () async {
    dio = build();
    await expectLater(
      dio.get<dynamic>('http://x/api/login', options: Options(extra: {kSkipAuth: true})),
      throwsA(isA<DioException>()),
    );
    expect(adapter.requests.single.headers.containsKey('Authorization'), isFalse);
    expect(adapter.requests.single.headers['X-Api-Key'], 'k-123');
    expect(refreshCalls, 0);
  });

  test('ante 401 renueva una vez y reintenta (también con pedidos concurrentes)', () async {
    adapter.validToken = 'a2';
    dio = build(refresh: (rt) {
      expect(rt, 'r1');
      return const AuthTokens(accessToken: 'a2', refreshToken: 'r2');
    });
    final results = await Future.wait([
      dio.get<dynamic>('http://x/api/1'),
      dio.get<dynamic>('http://x/api/2'),
      dio.get<dynamic>('http://x/api/3'),
    ]);
    expect(results.every((r) => r.statusCode == 200), isTrue);
    expect(refreshCalls, 1);
    expect(storage.tokens!.refreshToken, 'r2');
    expect(expired, isFalse);
  });

  test('401 por API key inválida no intenta refresh', () async {
    adapter.badApiKey = true;
    dio = build(refresh: (_) => const AuthTokens(accessToken: 'z', refreshToken: 'z'));
    await expectLater(dio.get<dynamic>('http://x/api/1'), throwsA(isA<DioException>()));
    expect(refreshCalls, 0);
    expect(storage.tokens, isNotNull);
  });

  test('refresh sin red no cierra la sesión', () async {
    adapter.validToken = 'nunca';
    dio = build(refreshThrows: true);
    await expectLater(dio.get<dynamic>('http://x/api/1'), throwsA(isA<DioException>()));
    expect(storage.tokens, isNotNull);
    expect(expired, isFalse);
  });

  test('si el refresh falla, limpia tokens y avisa sesión vencida', () async {
    adapter.validToken = 'nunca';
    dio = build(refresh: (_) => null);
    await expectLater(dio.get<dynamic>('http://x/api/1'), throwsA(isA<DioException>()));
    expect(storage.tokens, isNull);
    expect(expired, isTrue);
  });
}
