import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formio/core/network/api_client.dart';
import 'package:formio/core/router/routes.dart';
import 'package:formio/features/account/domain/account.dart';
import 'package:formio/features/account/presentation/account_providers.dart';
import 'package:formio/features/notifications/domain/reminders.dart';
import 'package:formio/features/treadmill/domain/treadmill.dart';
import 'package:formio/features/treadmill/domain/treadmill_run.dart';
import 'package:formio/features/treadmill/presentation/treadmill_history_tab.dart';
import 'package:formio/features/treadmill/presentation/treadmill_providers.dart';
import 'package:formio/features/treadmill/presentation/treadmill_session_screen.dart';

import '../../helpers/pump.dart';

const objetivoJson = {
  'nivel': 2,
  'minutos': 20,
  'velocidadMinKmh': 3.2,
  'velocidadMaxKmh': 3.2,
  'inclinacionMinPct': 1,
  'inclinacionMaxPct': 1,
  'kcalEstimadas': 97.9,
};

Map<String, dynamic> sesionJson(String id, String inicio, {double minutos = 20, double kcal = 97.9}) => {
      'id': id,
      'fecha': inicio.substring(0, 10),
      'fechaHoraInicio': inicio,
      'minutos': minutos,
      'velocidadKmh': 3.2,
      'inclinacionPct': 1,
      'pesoKgUsado': 100,
      'kcalEstimadas': kcal,
    };

class FakeTreadmillRepository implements TreadmillRepository {
  final saved = <NuevaSesionCinta>[];
  ApiException? failWith;

  @override
  Future<CintaHoy> today() async => CintaHoy.fromJson({
        'fecha': '2026-12-15',
        'tieneCinta': true,
        'esDiaDaily': true,
        'horaDaily': '09:30:00',
        'objetivo': objetivoJson,
        'semana': {'numero': 2, 'inicio': '2026-12-14', 'diasCompletos': 1, 'diasParaAvanzar': 3},
        'hecho': {'sesiones': [], 'minutos': 0, 'kcal': 0, 'cumplido': false},
      });

  @override
  Future<SesionCinta> save(NuevaSesionCinta s) async {
    if (failWith != null) throw failWith!;
    saved.add(s);
    return SesionCinta.fromJson(sesionJson('n', '2026-12-15T09:30:00', minutos: s.minutos.toDouble(), kcal: 5.1));
  }

  @override
  Future<HistorialCinta> history({DateTime? desde, DateTime? hasta}) async => HistorialCinta.fromJson({
        'sesiones': [
          sesionJson('a', '2026-12-08T09:31:00', minutos: 15, kcal: 70),
          sesionJson('b', '2026-12-15T09:29:00'),
        ],
        'semanas': [
          {'inicio': '2026-12-08', 'nivel': 1, 'diasCompletos': 3, 'completa': true, 'minutos': 45, 'kcal': 210},
          {'inicio': '2026-12-15', 'nivel': 2, 'diasCompletos': 1, 'completa': false, 'minutos': 20, 'kcal': 97.9},
        ],
        'totalMinutos': 65,
        'totalKcal': 307.9,
      });
}

class FakeScreenAwake implements ScreenAwake {
  final calls = <bool>[];
  @override
  Future<void> enable() async => calls.add(true);
  @override
  Future<void> disable() async => calls.add(false);
}

Perfil perfilConPeso(double kg) => Perfil.fromJson({
      'calculados': {'pesoActualKg': kg},
    });

void main() {
  group('ACSM', () {
    test('kcal de caminata como en el docs', () {
      // v = 53,33 m/min, g = 0,01 → VO2 = 5,333 + 0,96 + 3,5 = 9,793 → 4,897 kcal/min a 100 kg.
      expect(acsmKcalPerMinute(velocidadKmh: 3.2, inclinacionPct: 1, pesoKg: 100), closeTo(4.8967, 1e-3));
      expect(acsmKcal(velocidadKmh: 3.2, inclinacionPct: 1, pesoKg: 100, minutos: 20), closeTo(97.93, 0.01));
    });

    test('mezclar tramos conserva las kcal que se vieron en vivo', () {
      const tramos = [
        TramoCinta(duracion: Duration(minutes: 10), velocidadKmh: 3.0, inclinacionPct: 0),
        TramoCinta(duracion: Duration(minutes: 10), velocidadKmh: 4.0, inclinacionPct: 3),
      ];
      final vivo = tramos.fold<double>(
          0, (a, t) => a + acsmKcal(velocidadKmh: t.velocidadKmh, inclinacionPct: t.inclinacionPct, pesoKg: 100, minutos: t.minutos));
      final mix = mezclarTramos(tramos);
      expect(mix.velocidadKmh, 3.5);
      final guardado = acsmKcal(velocidadKmh: mix.velocidadKmh, inclinacionPct: mix.inclinacionPct, pesoKg: 100, minutos: 20);
      expect(guardado, closeTo(vivo, 0.5));
    });
  });

  group('TreadmillRun', () {
    test('cronómetro con pausa, tramos y lo que se guarda', () {
      var t = DateTime(2026, 12, 15, 9, 30);
      final run = TreadmillRun(velocidadKmh: 3.2, inclinacionPct: 1, pesoKg: 100, now: () => t);
      expect(run.toNuevaSesion(), isNull);

      run.start();
      t = t.add(const Duration(minutes: 10));
      run.setVelocidad(3.6); // cierra un tramo de 10 min
      t = t.add(const Duration(minutes: 5));
      run.pause();
      t = t.add(const Duration(minutes: 30)); // pausado: no cuenta
      run.start();
      t = t.add(const Duration(minutes: 5));

      expect(run.elapsed, const Duration(minutes: 20));
      expect(run.tramos, hasLength(3));
      expect(run.kcal, closeTo(
          acsmKcal(velocidadKmh: 3.2, inclinacionPct: 1, pesoKg: 100, minutos: 10) +
              acsmKcal(velocidadKmh: 3.6, inclinacionPct: 1, pesoKg: 100, minutos: 10),
          1e-6));

      final s = run.toNuevaSesion()!;
      expect(s.minutos, 20);
      expect(s.fechaHoraInicio, DateTime(2026, 12, 15, 9, 30));
      expect(s.velocidadKmh, 3.4);
      expect(s.inclinacionPct, 1.0);
      expect(s.toJson()['fechaHoraInicio'], '2026-12-15T09:30:00');
    });

    test('velocidad e inclinación dentro de los límites de la API', () {
      final run = TreadmillRun(velocidadKmh: 4.4, inclinacionPct: 14.5, pesoKg: null);
      run.setVelocidad(5);
      run.setInclinacion(16);
      expect(run.velocidadKmh, 4.5);
      expect(run.inclinacionPct, 15);
      expect(run.kcal, isNull);
    });
  });

  test('las notificaciones de cinta abren la sesión', () {
    expect(routeForReminder('cinta'), Routes.treadmillSession);
    expect(routeForReminder('cintaSeguimiento'), Routes.treadmillSession);
  });

  testWidgets('sesión: empezar, cambiar velocidad, kcal en vivo, terminar y guardar', (tester) async {
    final repo = FakeTreadmillRepository();
    final awake = FakeScreenAwake();
    var t = DateTime(2026, 12, 15, 9, 30);
    await pumpScreen(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => TreadmillSessionScreen(clock: () => t)),
          ),
          child: const Text('abrir'),
        ),
      ),
      overrides: [
        treadmillRepositoryProvider.overrideWithValue(repo),
        screenAwakeProvider.overrideWithValue(awake),
        profileProvider.overrideWith((ref) async => perfilConPeso(100)),
      ],
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(awake.calls, [true]); // la pantalla no se apaga

    expect(find.text('00:00'), findsOneWidget);
    expect(find.text('3,2 km/h', findRichText: true), findsOneWidget); // arranca en el objetivo
    await tester.tap(find.byKey(const Key('treadmill.start')));
    await tester.pump();

    t = t.add(const Duration(minutes: 10));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('10:00'), findsOneWidget);
    expect(find.text('49 kcal', findRichText: true), findsOneWidget); // 4,897 × 10 ≈ 49

    await tester.tap(find.byKey(const Key('treadmill.speed.plus')));
    await tester.pump();
    expect(find.text('3,3 km/h', findRichText: true), findsOneWidget);
    t = t.add(const Duration(minutes: 10));
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.byKey(const Key('treadmill.finish')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('treadmill.confirm')));
    await tester.pumpAndSettle();
    expect(find.text('¡Sesión guardada!'), findsOneWidget);
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();

    final s = repo.saved.single;
    expect(s.minutos, 20);
    expect(s.velocidadKmh, 3.3); // 10 min a 3,2 y 10 a 3,3 → 3,25 → 3,3
    expect(s.fechaHoraInicio, DateTime(2026, 12, 15, 9, 30));
    expect(find.byType(TreadmillSessionScreen), findsNothing);
    expect(awake.calls, [true, false]);
  });

  testWidgets('sin peso cargado la API responde SIN_PESO y se avisa', (tester) async {
    final repo = FakeTreadmillRepository()
      ..failWith = const ApiException(code: 'SIN_PESO', message: 'Sin peso', statusCode: 409);
    var t = DateTime(2026, 12, 15, 9, 30);
    await pumpScreen(
      tester,
      TreadmillSessionScreen(clock: () => t),
      scaffold: false,
      overrides: [
        treadmillRepositoryProvider.overrideWithValue(repo),
        screenAwakeProvider.overrideWithValue(FakeScreenAwake()),
        profileProvider.overrideWith((ref) async => perfilConPeso(100)),
      ],
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('treadmill.start')));
    await tester.pump();
    t = t.add(const Duration(minutes: 3));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const Key('treadmill.finish')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('treadmill.confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Cargá tu peso primero: las kcal se calculan con él.'), findsOneWidget);
    // Pausa el ticker para que el test termine limpio.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Gym › Cinta: hoy, semanas y sesiones', (tester) async {
    await pumpScreen(tester, const TreadmillHistoryTab(), overrides: [
      treadmillRepositoryProvider.overrideWithValue(FakeTreadmillRepository()),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Semana 2 · 1/3 días'), findsOneWidget);
    expect(find.byKey(const Key('treadmill.tab.start')), findsOneWidget);
    expect(find.text('65 min', findRichText: true), findsOneWidget);
    expect(find.textContaining('Nivel 1 ·'), findsOneWidget);
    expect(find.text('70 kcal'), findsOneWidget);
  });
}
