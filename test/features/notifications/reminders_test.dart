import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formio/app.dart';
import 'package:formio/core/network/api_client.dart';
import 'package:formio/core/providers.dart';
import 'package:formio/core/router/app_router.dart';
import 'package:formio/core/router/routes.dart';
import 'package:formio/features/notifications/data/reminder_sync.dart';
import 'package:formio/features/notifications/domain/notificacion.dart';
import 'package:formio/features/notifications/domain/reminders.dart';
import 'package:formio/features/notifications/presentation/notifications_providers.dart';
import 'package:formio/features/notifications/presentation/notifications_screen.dart';
import 'package:formio/features/account/domain/account.dart';
import 'package:formio/features/account/presentation/account_providers.dart';
import 'package:formio/features/treadmill/presentation/treadmill_providers.dart';

import '../../helpers/fake_reminders.dart';

import '../auth/login_flow_test.dart' show FakeAuthRepository;

class _Adapter implements HttpClientAdapter {
  _Adapter({this.extra = const []});
  final List<Map<String, Object?>> extra;
  final posts = <String>[];
  bool failEntregado = false;

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    Object? data;
    var status = 200;
    if (o.method == 'GET' && o.path.endsWith('/api/recordatorios/pendientes')) {
      data = [
        {'id': 'r-peso', 'tipo': 'peso', 'titulo': 'Peso', 'mensaje': 'No cargaste el peso de hoy', 'fechaHoraProgramada': '2026-12-14T10:00:00'},
        {'id': 'r-gym', 'tipo': 'gym', 'titulo': 'Gym', 'mensaje': 'Hoy tocaba gym'},
        ...extra,
      ];
    } else if (o.method == 'POST' && o.path.contains('/entregado')) {
      posts.add(o.path);
      if (failEntregado) status = 500;
    }
    return ResponseBody.fromString(
      jsonEncode({'success': status == 200, 'data': data, 'error': status == 200 ? null : {'code': 'ERROR_INTERNO', 'message': 'x'}}),
      status,
      headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
    );
  }

  @override
  void close({bool force = false}) {}
}

class _Notifier implements LocalNotifier {
  final shown = <({int id, String title, String body, String payload})>[];
  @override
  Future<void> show({required int id, required String title, required String body, required String payload}) async =>
      shown.add((id: id, title: title, body: body, payload: payload));
}

class _Store implements ShownRemindersStore {
  final ids = <String>{};
  @override
  Future<void> add(String id) async => ids.add(id);
  @override
  Future<Set<String>> read() async => {...ids};
}

class _FakeNotificationsRepo implements NotificationsRepository {
  @override
  Future<NotificacionesPage> list({bool soloNoLeidas = false, int pagina = 1, int tamanio = 30}) async =>
      NotificacionesPage(items: [
        Notificacion(id: 'n1', tipo: 'logro', titulo: '¡1 kg menos!', mensaje: 'Seguí así', fechaHora: DateTime.now(), leida: false),
      ], total: 1);
  @override
  Future<int> markAllRead() async => 1;
  @override
  Future<void> markRead(String id) async {}
  @override
  Future<int> unreadCount() async => 1;
}

void main() {
  test('sync muestra los pendientes, los marca entregados y no repite', () async {
    final adapter = _Adapter();
    final api = ApiClient(Dio(BaseOptions(baseUrl: 'http://x'))..httpClientAdapter = adapter);
    final notifier = _Notifier();
    final store = _Store();
    final sync = ReminderSync(api: api, notifier: notifier, shown: store);

    expect(await sync.run(), 2);
    expect(notifier.shown.map((n) => n.payload), [Routes.weight, Routes.gym]);
    expect(notifier.shown.first.body, 'No cargaste el peso de hoy');
    expect(adapter.posts, ['/api/recordatorios/r-peso/entregado', '/api/recordatorios/r-gym/entregado']);

    // Si la API los vuelve a dar (p. ej. falló el entregado), no se duplican.
    adapter.failEntregado = true;
    expect(await sync.run(), 0);
    expect(notifier.shown, hasLength(2));
  });

  test('el aviso "cinta" no sale por polling (lo programa la app); "cintaSeguimiento" sí', () async {
    final adapter = _Adapter(extra: [
      {'id': 'r-cinta', 'tipo': 'cinta', 'titulo': 'Cinta', 'mensaje': 'En 5 minutos arranca la daily'},
      {'id': 'r-seg', 'tipo': 'cintaSeguimiento', 'titulo': 'Cinta', 'mensaje': '¿Caminaste en la daily?'},
    ]);
    final api = ApiClient(Dio(BaseOptions(baseUrl: 'http://x'))..httpClientAdapter = adapter);
    final notifier = _Notifier();
    final sync = ReminderSync(api: api, notifier: notifier, shown: _Store());

    expect(await sync.run(), 3);
    expect(notifier.shown.map((n) => n.title), ['Peso', 'Gym', 'Cinta']);
    expect(notifier.shown.last.body, '¿Caminaste en la daily?');
    expect(notifier.shown.last.payload, Routes.treadmillSession);
    // Igual se marca entregado para que la API no lo vuelva a dar.
    expect(adapter.posts, contains('/api/recordatorios/r-cinta/entregado'));
    expect(routeForReminder('cinta'), Routes.treadmillSession);
  });

  test('ids de notificación estables y positivos; ruta por tipo', () {
    expect(notificationIdFor('abc'), notificationIdFor('abc'));
    expect(notificationIdFor('abc'), isNot(notificationIdFor('abd')));
    expect(notificationIdFor('8f9e2c1a-0000-4000-8000-000000000000'), greaterThanOrEqualTo(0));
    expect(routeForReminder('comidas'), Routes.meals);
    expect(routeForReminder('otro'), Routes.notifications);
  });

  testWidgets('abrir desde una notificación lleva a su pantalla tras restaurar la sesión', (tester) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(FakeAuthRepository(session: true)),
      notificationsRepositoryProvider.overrideWithValue(_FakeNotificationsRepo()),
      unreadCountProvider.overrideWith((ref) async => 1),
      profileProvider.overrideWith((ref) async => const Perfil(tieneCinta: false)),
      treadmillReminderSchedulerProvider.overrideWithValue(FakeTreadmillReminderScheduler()),
    ]);
    addTearDown(container.dispose);
    container.read(pendingDeepLinkProvider.notifier).set(Routes.notifications);

    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const FormioApp()));
    await tester.pumpAndSettle();

    expect(find.byType(NotificationsScreen), findsOneWidget);
    expect(find.text('¡1 kg menos!'), findsOneWidget);
    expect(container.read(pendingDeepLinkProvider), isNull);
  });
}
