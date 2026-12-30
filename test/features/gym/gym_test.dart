import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formio/core/theme/formio_symbols.dart';
import 'package:formio/core/utils/json.dart';
import 'package:formio/features/gym/domain/gym.dart';
import 'package:formio/features/gym/presentation/active_session_controller.dart';
import 'package:formio/features/gym/presentation/gym_providers.dart';
import 'package:formio/features/gym/presentation/gym_screen.dart';
import 'package:formio/features/gym/presentation/session_screen.dart';

import '../../helpers/pump.dart';

const planAsignado = {
  'id': 'p1',
  'nombre': 'Inicial bajo impacto',
  'origen': 'asignado',
  'semanaVigente': 3,
  'cantidadSemanas': 8,
  'terminado': false,
};

Map<String, dynamic> rutinaJson({String? sesionId, Map<String, dynamic>? plan}) => {
      'fecha': apiDate(DateTime.now()),
      'tipoDia': 'fuerza',
      'semana': 3,
      'fase': 'progresion',
      'rutina': {'codigo': 'A', 'nombre': 'Cuerpo completo A'},
      'ejercicios': [
        {
          'rutinaEjercicioId': 're1',
          'clave': 'prensa-piernas',
          'nombre': 'Prensa de piernas',
          'tipo': 'fuerza',
          'series': 3,
          'repsMin': 10,
          'repsMax': 12,
          'descansoSeg': 90,
          'pesoSugeridoKg': 60,
          'indicacion': 'Bajá controlado.',
        },
        {'rutinaEjercicioId': 're2', 'clave': 'plancha', 'nombre': 'Plancha', 'tipo': 'core', 'series': 3, 'duracionSeg': 30},
        {'rutinaEjercicioId': 're3', 'clave': 'caminata', 'nombre': 'Caminata inclinada', 'tipo': 'cardio', 'duracionMin': 15},
      ],
      'sesionId': ?sesionId,
      'plan': ?plan,
    };

class FakeGymRepository implements GymRepository {
  FakeGymRepository({this.withPlan = false, this.planVigente});
  final bool withPlan;
  final Map<String, dynamic>? planVigente;
  Sesion? current;
  final sets = <({String re, double? peso, int? reps, int? dur})>[];
  bool finished = false;

  @override
  Future<RutinaDelDia> routineOfDay([DateTime? fecha]) async {
    routineCalls++;
    return RutinaDelDia.fromJson(rutinaJson(sesionId: current?.id, plan: planVigente));
  }

  int weekPlanCalls = 0;
  int routineCalls = 0;

  @override
  Future<PlanSemanal> weekPlan([DateTime? fecha]) async {
    weekPlanCalls++;
    final monday = dateOnly(DateTime.now()).subtract(Duration(days: DateTime.now().weekday - 1));
    return PlanSemanal.fromJson({
      'desde': apiDate(monday),
      'hasta': apiDate(monday.add(const Duration(days: 6))),
      'tienePlan': withPlan,
      'dias': [
        for (var i = 0; i < 7; i++)
          i.isEven
              ? {...rutinaJson(), 'fecha': apiDate(monday.add(Duration(days: i)))}
              : {'fecha': apiDate(monday.add(Duration(days: i))), 'tipoDia': 'descanso', 'ejercicios': []},
      ],
    });
  }

  @override
  Future<Sesion> startSession({DateTime? fecha}) async => current = Sesion(
        id: 's1',
        fecha: dateOnly(DateTime.now()),
        estado: 'enCurso',
        inicio: DateTime.now(),
      );

  @override
  Future<Sesion> addSet(String sesionId,
      {required String rutinaEjercicioId, double? pesoKg, int? reps, int? duracionSeg}) async {
    sets.add((re: rutinaEjercicioId, peso: pesoKg, reps: reps, dur: duracionSeg));
    final n = sets.where((s) => s.re == rutinaEjercicioId).length;
    return current = Sesion(
      id: sesionId,
      fecha: current!.fecha,
      estado: 'enCurso',
      inicio: current!.inicio,
      series: [
        ...current!.series,
        Serie(id: 'x$n', rutinaEjercicioId: rutinaEjercicioId, numeroSerie: n, pesoKg: pesoKg, reps: reps, duracionSeg: duracionSeg),
      ],
    );
  }

  @override
  Future<Sesion> finish(String sesionId, {String? nota}) async {
    finished = true;
    return current = Sesion(
      id: sesionId,
      fecha: current!.fecha,
      estado: 'completada',
      inicio: current!.inicio,
      fin: DateTime.now(),
      series: current!.series,
    );
  }

  @override
  Future<Sesion> session(String id) async => current!;
  @override
  Future<Plan?> plan() async => withPlan
      ? Plan.fromJson({
          'id': 'p',
          'fechaInicio': '2026-11-30',
          'rutinas': [
            {
              'codigo': 'A',
              'nombre': 'Cuerpo completo A',
              'ejercicios': [
                {'clave': 'prensa', 'nombre': 'Prensa de piernas', 'ejercicioId': 'e1', 'tipo': 'fuerza'},
              ],
            },
          ],
        })
      : null;
  @override
  Future<Plan> generatePlan({DateTime? fechaInicio}) async => throw UnimplementedError();
  @override
  Future<List<Sesion>> sessions({DateTime? desde, DateTime? hasta}) async => [];
  @override
  Future<Ejercicio> exercise(String id) async => throw UnimplementedError();
  @override
  Future<List<HistorialSesion>> exerciseHistory(String id) async => [];
  @override
  Future<Racha> streak() async => const Racha(actual: 2, mejor: 5);
}

void main() {
  group('dominio', () {
    test('rutina del día y prescripciones', () {
      final r = RutinaDelDia.fromJson(rutinaJson());
      expect(r.titulo, 'Cuerpo completo A');
      expect(r.sigla, 'A');
      expect(r.faseLabel, 'Progresión');
      expect(r.ejercicios[0].prescripcion, '3 × 10–12');
      expect(r.ejercicios[1].prescripcion, '3 × 30 s');
      expect(r.ejercicios[2].prescripcion, '15 min');
      expect(r.plan, isNull);
    });

    test('plan vigente de rutina-del-dia: "Semana X de N"', () {
      final asignado = RutinaDelDia.fromJson(rutinaJson(plan: planAsignado)).plan!;
      expect(asignado.nombre, 'Inicial bajo impacto');
      expect(asignado.semanaLabel, 'Semana 3 de 8');
      final generado = PlanVigente.fromJson({'nombre': 'Plan automático', 'origen': 'generado', 'semanaVigente': 12, 'cantidadSemanas': null})!;
      expect(generado.semanaLabel, 'Semana 12');
      final terminado = PlanVigente.fromJson({...planAsignado, 'semanaVigente': 10, 'terminado': true})!;
      expect(terminado.semanaLabel, 'Semana 8 de 8');
      expect(terminado.terminado, isTrue);
      expect(PlanVigente.fromJson(null), isNull);
    });

    test('Ejercicio: instrucciones en español (lista o texto) e imágenes públicas', () {
      const base = 'https://formio.canchayasoft.com/media/free-exercise-db/Leg_Press';
      final a = Ejercicio.fromJson({
        'id': 'e1',
        'nombre': 'Leg Press',
        'nombreEs': 'Prensa',
        'instrucciones': ['Sit down'],
        'instruccionesEs': 'Sentate.\nEmpujá.',
        'imagenes': ['$base/0.jpg', '$base/1.jpg'],
      });
      expect(a.nombre, 'Prensa');
      expect(a.instrucciones, ['Sentate.', 'Empujá.']);
      expect(a.imagenes, ['$base/0.jpg', '$base/1.jpg']);
      expect(imageUrl('$base/0.jpg'), '$base/0.jpg');
      final b = Ejercicio.fromJson({'id': 'e2', 'nombre': 'Plank', 'instrucciones': ['Hold']});
      expect(b.instrucciones, ['Hold']);
      expect(b.imagenes, isEmpty);
    });

    test('primer ejercicio pendiente', () {
      final r = RutinaDelDia.fromJson(rutinaJson());
      final s = Sesion(id: 's', fecha: DateTime.now(), estado: 'enCurso', series: [
        for (var i = 1; i <= 3; i++) Serie(id: '$i', rutinaEjercicioId: 're1', numeroSerie: i, pesoKg: 60, reps: 12),
      ]);
      expect(ActiveSessionState(rutina: r, sesion: s).firstPending, 1);
      expect(s.volumen, 2160);
    });

    test('PlanSemanal: 7 días ordenados de lunes a domingo', () {
      final w = PlanSemanal.fromJson({
        'desde': '2026-12-14',
        'hasta': '2026-12-20',
        'tienePlan': true,
        'dias': [
          for (var d = 20; d >= 14; d--) {'fecha': '2026-12-$d', 'tipoDia': d == 14 ? 'fuerza' : 'descanso', 'ejercicios': []},
        ],
      });
      expect(w.dias, hasLength(7));
      expect(w.dias.first.fecha, DateTime(2026, 12, 14));
      expect(w.dias.first.tipoDia, 'fuerza');
      expect(w.desde, DateTime(2026, 12, 14));
      expect(w.tienePlan, isTrue);
    });

    test('claveLegible', () => expect(claveLegible('prensa-piernas'), 'Prensa piernas'));
  });

  testWidgets('sesión: comenzar, registrar serie con descanso y finalizar', (tester) async {
    final repo = FakeGymRepository();
    await pumpScreen(
      tester,
      const SessionScreen(),
      scaffold: false,
      overrides: [gymRepositoryProvider.overrideWithValue(repo)],
    );
    await tester.pumpAndSettle();

    expect(find.text('Prensa de piernas'), findsOneWidget);
    expect(find.text('Bajá controlado.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('session.start')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Peso sugerido 60 → +2,5 = 62,5; reps arrancan en el máximo (12).
    final plus = find.descendant(of: find.byKey(const Key('session.peso')), matching: find.byIcon(Sym.add));
    await tester.tap(plus);
    await tester.pump();
    await tester.tap(find.byKey(const Key('session.addSet')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(repo.sets.single, (re: 're1', peso: 62.5, reps: 12, dur: null));
    expect(find.byKey(const Key('session.rest')), findsOneWidget);
    expect(find.text('Registrar serie 2'), findsOneWidget);
    await tester.tap(find.text('Saltar'));
    await tester.pump();
    expect(find.byKey(const Key('session.rest')), findsNothing);

    await tester.tap(find.byKey(const Key('session.finish')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(FilledButton, 'Finalizar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(repo.finished, isTrue);
    expect(find.text('¡Sesión completada!'), findsOneWidget);
    await tester.tap(find.text('Listo'));
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('pestaña Gym: hoy, racha, plan semanal y rutinas', (tester) async {
    final repo = FakeGymRepository(withPlan: true);
    await pumpScreen(tester, const GymScreen(), overrides: [
      gymRepositoryProvider.overrideWithValue(repo),
    ]);
    await tester.pumpAndSettle();
    // La semana sale de una sola llamada a plan-semanal; rutina-del-dia solo para hoy.
    expect(repo.weekPlanCalls, 1);
    expect(repo.routineCalls, 1);
    expect(find.byKey(const Key('gym.start')), findsOneWidget);
    expect(find.text('Plan semanal'), findsOneWidget);
    expect(find.text('A'), findsWidgets);
    expect(find.text('Mejor 5'), findsOneWidget);
  });

  testWidgets('con plan asignado muestra su nombre y la semana', (tester) async {
    await pumpScreen(tester, const GymScreen(), overrides: [
      gymRepositoryProvider.overrideWithValue(FakeGymRepository(withPlan: true, planVigente: {...planAsignado, 'terminado': true})),
    ]);
    await tester.pumpAndSettle();
    final header = find.byKey(const Key('gym.planHeader'));
    expect(find.descendant(of: header, matching: find.text('Inicial bajo impacto')), findsOneWidget);
    expect(find.descendant(of: header, matching: find.text('Semana 3 de 8')), findsOneWidget);
    expect(find.descendant(of: header, matching: find.text('Terminado')), findsOneWidget);
    // La semana ya está arriba: la card de hoy muestra solo la fase.
    expect(find.text('Progresión'), findsOneWidget);
    expect(find.textContaining('Semana 3 ·'), findsNothing);
  });

  testWidgets('sin plan ofrece generarlo', (tester) async {
    await pumpScreen(tester, const GymScreen(), overrides: [
      gymRepositoryProvider.overrideWithValue(FakeGymRepository()),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Generar plan'), findsOneWidget);
  });
}
