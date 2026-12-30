import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formio/core/widgets/numeric_keypad.dart';
import 'package:formio/features/dashboard/domain/dashboard.dart';
import 'package:formio/features/dashboard/presentation/dashboard_providers.dart';
import 'package:formio/features/dashboard/presentation/home_screen.dart';
import 'package:formio/features/weight/domain/weight.dart';
import 'package:formio/features/weight/presentation/weight_entry_sheet.dart';
import 'package:formio/features/weight/presentation/weight_providers.dart';
import 'package:formio/features/weight/presentation/weight_screen.dart';

import '../../helpers/pump.dart';

class FakeWeightRepository implements WeightRepository {
  final added = <double>[];
  final deleted = <String>[];
  final updated = <({String id, double kg, DateTime? fechaHora, String? nota})>[];
  WeightOverview data = WeightOverview(
    pesos: [Pesaje(id: 'p1', fechaHora: DateTime(2026, 12, 13, 8), pesoKg: 105.2)],
    diario: [
      PesoDiario(fecha: DateTime(2026, 12, 12), pesoKg: 105.6, mediaMovil7: 105.8),
      PesoDiario(fecha: DateTime(2026, 12, 13), pesoKg: 105.2, mediaMovil7: 105.6),
    ],
    pesoActualKg: 105.2,
    pesoObjetivoKg: 85,
    tendenciaSemanalKg: -0.6,
    kgBajados: 4.8,
  );

  @override
  Future<WeightOverview> overview({DateTime? desde, DateTime? hasta}) async => data;

  /// `desde` de cada pedido de progreso (null = desde el peso inicial).
  final progressRequests = <DateTime?>[];

  @override
  Future<ProgresoPeso> progress({DateTime? desde, DateTime? hasta}) async {
    progressRequests.add(desde);
    return ProgresoPeso.fromJson({
      'desde': '2026-11-01',
      'hasta': '2026-12-13',
      'serie': [
        {'fecha': '2026-11-01', 'pesoKg': 110, 'mediaMovil7': 110},
        {'fecha': '2026-11-02', 'pesoKg': null, 'mediaMovil7': 110},
        {'fecha': '2026-12-13', 'pesoKg': 105.2, 'mediaMovil7': 105.6},
      ],
      'pesoInicialKg': 110,
      'fechaPesoInicial': '2026-11-01',
      'origenPesoInicial': 'primerPesaje',
      'pesoActualKg': 105.2,
      'pesoObjetivoKg': 85,
      'kgBajados': 4.8,
      'kgParaObjetivo': 20.2,
      'progresoObjetivoPct': 19.2,
      'ritmoSemanalKg': -0.6,
      'fechaEstimadaObjetivo': '2027-08-20',
    });
  }
  @override
  Future<Pesaje> add({required double pesoKg, DateTime? fechaHora, String? nota}) async {
    added.add(pesoKg);
    return Pesaje(id: 'n', fechaHora: fechaHora ?? DateTime.now(), pesoKg: pesoKg);
  }

  @override
  Future<Pesaje> update(String id, {required double pesoKg, DateTime? fechaHora, String? nota}) async {
    updated.add((id: id, kg: pesoKg, fechaHora: fechaHora, nota: nota));
    return Pesaje(id: id, fechaHora: fechaHora ?? DateTime.now(), pesoKg: pesoKg, nota: nota);
  }

  @override
  Future<void> delete(String id) async => deleted.add(id);
  @override
  Future<List<Medicion>> measurements({DateTime? desde, DateTime? hasta}) async => [];
  @override
  Future<Medicion> addMeasurement({DateTime? fecha, required Map<Medida, double> valores, String? nota}) async =>
      Medicion(id: 'm', fecha: DateTime.now());
  @override
  Future<void> deleteMeasurement(String id) async {}
}

Dashboard sampleDashboard() => Dashboard.fromJson({
      'hoy': {
        'fecha': '2026-12-14',
        'pesoKg': 104.8,
        'pesoCargadoHoy': true,
        'kcalConsumidas': 1200,
        'kcalObjetivo': 2210,
        'proteinaG': 80,
        'proteinaObjetivoG': 136,
        'rutina': {'tipoDia': 'fuerza', 'codigo': 'A', 'nombre': 'Cuerpo completo A', 'completada': false},
        'racha': {'actual': 4, 'mejor': 6},
        'notificacionesNoLeidas': 2,
        'kcalQuemadas': {'cinta': 95.4, 'gym': 0, 'total': 95.4},
        'cinta': {
          'tieneCinta': true,
          'esDiaDaily': true,
          'horaDaily': '09:30:00',
          'objetivo': {
            'nivel': 2,
            'minutos': 20,
            'velocidadMinKmh': 3.2,
            'velocidadMaxKmh': 3.2,
            'inclinacionMinPct': 1,
            'inclinacionMaxPct': 1,
            'kcalEstimadas': 104.5,
          },
          'minutosHechos': 0,
          'kcal': 0,
          'cumplido': false,
        },
      },
      'progreso': {'kgBajados': 5.2, 'kgParaObjetivo': 19.8, 'progresoObjetivoPct': 20.8, 'tendenciaSemanalKg': -0.6},
      'tendencia30Dias': [
        {'fecha': '2026-12-07', 'pesoKg': 105.9, 'mediaMovil7': 106.1, 'kcal': 2100},
        {'fecha': '2026-12-12', 'pesoKg': 105.6, 'mediaMovil7': 105.8, 'kcal': 2300},
        {'fecha': '2026-12-13', 'pesoKg': 105.2, 'mediaMovil7': 105.6, 'kcal': 1900},
        {'fecha': '2026-12-14', 'pesoKg': 104.8, 'mediaMovil7': 105.4, 'kcal': 1200},
      ],
    });

void main() {
  group('KeypadValue', () {
    test('arma decimales con coma y limita dígitos', () {
      var v = const KeypadValue();
      for (final k in ['1', '0', '4', ',', '6', '5', '9']) {
        v = v.press(k);
      }
      expect(v.text, '104,65');
      expect(v.value, 104.65);
      v = v.press('⌫').press('⌫').press('⌫');
      expect(v.text, '104');
      expect(v.press('1').text, '104'); // máximo 3 enteros
      expect(const KeypadValue().press(',').text, '0,');
      expect(const KeypadValue('0').press('7').text, '7');
    });

    test('fromDouble usa coma', () {
      expect(KeypadValue.fromDouble(104.8).text, '104,8');
      expect(KeypadValue.fromDouble(null).value, isNull);
    });
  });

  group('Dashboard', () {
    test('diferencias vs ayer y vs semana', () {
      final d = sampleDashboard();
      expect(d.deltaVsAyer, closeTo(-0.4, 1e-9));
      expect(d.deltaVsSemana, closeTo(-1.1, 1e-9));
      expect(d.rutina.codigo, 'A');
      expect(d.rachaActual, 4);
    });

    test('sin peso no hay diferencias', () {
      final d = Dashboard.fromJson({'hoy': {'fecha': '2026-12-14', 'rutina': {'tipoDia': 'descanso'}}});
      expect(d.deltaVsAyer, isNull);
      expect(d.rutina.esDescanso, isTrue);
    });
  });

  test('WeightOverview ordena pesos desc y diario asc', () {
    final o = WeightOverview.fromJson({
      'pesos': [
        {'id': 'a', 'fechaHora': '2026-12-10T08:00:00', 'pesoKg': 106},
        {'id': 'b', 'fechaHora': '2026-12-12T08:00:00', 'pesoKg': 105},
      ],
      'diario': [
        {'fecha': '2026-12-12', 'pesoKg': 105, 'mediaMovil7': 105.5},
        {'fecha': '2026-12-10', 'pesoKg': 106, 'mediaMovil7': null},
      ],
    });
    expect(o.pesos.first.id, 'b');
    expect(o.diario.first.fecha, DateTime(2026, 12, 10));
    expect(o.diario.first.mediaMovil7, isNull);
  });

  testWidgets('Inicio muestra peso, kcal, rutina con Empezar y racha', (tester) async {
    await pumpScreen(tester, const HomeScreen(), overrides: [
      dashboardProvider.overrideWith((ref) async => sampleDashboard()),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('104,8 kg', findRichText: true), findsOneWidget);
    expect(find.text('1.200'), findsOneWidget);
    expect(find.text('−0,4'), findsOneWidget); // vs ayer
    expect(find.text('Cuerpo completo A'), findsOneWidget);
    expect(find.byKey(const Key('home.startRoutine')), findsOneWidget);
    expect(find.text('Mejor 6', findRichText: true), findsOneWidget);
    expect(find.byKey(const Key('home.register')), findsOneWidget);
    // Cinta en la daily: objetivo de hoy y "Empezar".
    expect(find.byKey(const Key('home.treadmill')), findsOneWidget);
    expect(find.text('09:30'), findsOneWidget);
    expect(find.text('3,2 km/h', findRichText: true), findsOneWidget);
    expect(find.byKey(const Key('home.treadmillStart')), findsOneWidget);
  });

  test('ProgresoPeso: serie con días sin pesaje y peso inicial', () {
    final p = ProgresoPeso.fromJson({
      'serie': [
        {'fecha': '2026-12-02', 'pesoKg': null, 'mediaMovil7': 105},
        {'fecha': '2026-12-01', 'pesoKg': 105, 'mediaMovil7': 105},
      ],
      'pesoInicialKg': 112,
      'fechaPesoInicial': '2026-09-01',
      'origenPesoInicial': 'manual',
      'ritmoSemanalKg': -0.7,
    });
    expect(p.serie.first.fecha, DateTime(2026, 12, 1));
    expect(p.serie.last.pesoKg, isNull);
    expect(p.fechaPesoInicial, DateTime(2026, 9, 1));
    expect(p.ritmoSemanalKg, -0.7);
  });

  testWidgets('Peso: card de progreso y filtros 1M / 3M / Todo', (tester) async {
    final repo = FakeWeightRepository();
    await pumpScreen(tester, const WeightScreen(), overrides: [weightRepositoryProvider.overrideWithValue(repo)]);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('weight.progress')), findsOneWidget);
    expect(find.text('110,0 kg', findRichText: true), findsOneWidget); // inicial
    expect(find.text('85,0 kg', findRichText: true), findsOneWidget); // objetivo
    expect(find.text('19 % del objetivo'), findsOneWidget);
    expect(find.text('−0,6 kg/sem', findRichText: true), findsOneWidget);
    expect(find.byKey(const Key('weight.chart')), findsOneWidget);

    // 3M por defecto; "Todo" pide sin `desde` (arranca en el peso inicial).
    expect(repo.progressRequests.single, isNotNull);
    await tester.tap(find.text('Todo'));
    await tester.pumpAndSettle();
    expect(repo.progressRequests.last, isNull);
    await tester.tap(find.text('1M'));
    await tester.pumpAndSettle();
    final d = repo.progressRequests.last!;
    expect(DateTime.now().difference(d).inDays, 29);
  });

  testWidgets('pantalla Peso: carga rápida con el teclado guarda el valor', (tester) async {
    final repo = FakeWeightRepository();
    await pumpScreen(tester, const WeightScreen(), overrides: [
      weightRepositoryProvider.overrideWithValue(repo),
    ]);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('weight.progress')), findsOneWidget);

    await tester.tap(find.byKey(const Key('weight.quickAdd')));
    await tester.pumpAndSettle();
    expect(find.byType(WeightEntrySheet), findsOneWidget);

    for (final k in ['1', '0', '4', ',', '6']) {
      await tester.tap(find.byKey(Key('keypad.$k')));
    }
    await tester.pump();
    await tester.tap(find.byKey(const Key('weight.save')));
    await tester.pumpAndSettle();

    expect(repo.added, [104.6]);
    expect(find.byType(WeightEntrySheet), findsNothing);
  });

  testWidgets('peso fuera de rango muestra error y no guarda', (tester) async {
    final repo = FakeWeightRepository();
    await pumpScreen(tester, const WeightEntrySheet(), overrides: [
      weightRepositoryProvider.overrideWithValue(repo),
    ]);
    await tester.tap(find.byKey(const Key('keypad.2')));
    await tester.tap(find.byKey(const Key('keypad.5')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('weight.save')));
    await tester.pump();
    expect(find.text('El peso debe estar entre 30 y 300 kg.'), findsOneWidget);
    expect(repo.added, isEmpty);
  });

  testWidgets('editar un pesaje usa PUT y conserva id, fecha y nota', (tester) async {
    final repo = FakeWeightRepository();
    final original = Pesaje(id: 'p1', fechaHora: DateTime(2026, 12, 13, 8), pesoKg: 105.2, nota: 'en ayunas');
    await pumpScreen(tester, WeightEntrySheet(editing: original), overrides: [
      weightRepositoryProvider.overrideWithValue(repo),
    ]);
    expect(find.text('Editar peso'), findsOneWidget);
    await tester.tap(find.byKey(const Key('keypad.⌫')));
    await tester.tap(find.byKey(const Key('keypad.8')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('weight.save')));
    await tester.pumpAndSettle();

    expect(repo.updated.single, (id: 'p1', kg: 105.8, fechaHora: DateTime(2026, 12, 13, 8), nota: 'en ayunas'));
    expect(repo.added, isEmpty);
    expect(repo.deleted, isEmpty);
  });
}
