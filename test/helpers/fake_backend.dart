import 'package:formio/core/providers.dart';
import 'package:formio/core/utils/json.dart';
import 'package:formio/features/account/domain/account.dart';
import 'package:formio/features/account/presentation/account_providers.dart';
import 'package:formio/features/coach/domain/coach.dart';
import 'package:formio/features/coach/presentation/coach_controller.dart';
import 'package:formio/features/dashboard/domain/dashboard.dart';
import 'package:formio/features/dashboard/presentation/dashboard_providers.dart';
import 'package:formio/features/gym/domain/gym.dart';
import 'package:formio/features/gym/presentation/gym_providers.dart';
import 'package:formio/features/meals/domain/meals.dart';
import 'package:formio/features/meals/presentation/meals_providers.dart';
import 'package:formio/features/notifications/domain/notificacion.dart';
import 'package:formio/features/notifications/presentation/notifications_providers.dart';
import 'package:formio/features/treadmill/domain/treadmill.dart';
import 'package:formio/features/treadmill/presentation/treadmill_providers.dart';
import 'package:formio/features/weight/domain/weight.dart';
import 'package:formio/features/weight/presentation/weight_providers.dart';

import '../features/auth/login_flow_test.dart' show FakeAuthRepository;
import 'fake_reminders.dart';
import 'fake_screen_awake.dart';

/// Backend en memoria para montar la app completa en los tests de layout y
/// goldens. Dos variantes:
/// - [FakeBackend.empty]: usuario nuevo, sin pesajes, comidas, plan ni nada.
/// - [FakeBackend.sample]: datos pensados para estresar el layout (nombres
///   largos, 30 días de series, números de 4–5 cifras, listas largas).
///
/// Las fechas son fijas (semana del lunes 14/12/2026) para que los goldens no
/// cambien con el día en que se corren.
class FakeBackend {
  FakeBackend._(this.empty);
  factory FakeBackend.empty() => FakeBackend._(true);
  factory FakeBackend.sample() => FakeBackend._(false);

  final bool empty;
  String get name => empty ? 'vacio' : 'datos';

  static final hoy = DateTime(2026, 12, 14);
  static DateTime dia(int offset) => hoy.add(Duration(days: offset));

  List get overrides => [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository(session: true)),
        dashboardRepositoryProvider.overrideWithValue(_Dashboard(empty)),
        weightRepositoryProvider.overrideWithValue(_Weight(empty)),
        mealsRepositoryProvider.overrideWithValue(_Meals(empty)),
        gymRepositoryProvider.overrideWithValue(_Gym(empty)),
        treadmillRepositoryProvider.overrideWithValue(_Treadmill(empty)),
        accountRepositoryProvider.overrideWithValue(_Account(empty)),
        coachRepositoryProvider.overrideWithValue(_Coach(empty)),
        notificationsRepositoryProvider.overrideWithValue(_Notifications(empty)),
        unreadCountProvider.overrideWith((ref) async => empty ? 0 : 12),
        treadmillReminderSchedulerProvider.overrideWithValue(FakeTreadmillReminderScheduler()),
        screenAwakeProvider.overrideWithValue(NoopScreenAwake()),
      ];
}

// --- Datos -------------------------------------------------------------------

/// 30 días de peso bajando con ruido y huecos, más kcal por día.
List<Map<String, dynamic>> _serie30() => [
      for (var i = -29; i <= 0; i++)
        {
          'fecha': apiDate(FakeBackend.dia(i)),
          'pesoKg': i % 4 == 1 ? null : 104.8 - i * 0.18 + (i.isEven ? 0.4 : -0.3),
          'mediaMovil7': 104.8 - i * 0.18,
          'kcal': i % 5 == 0 ? 0 : 1850 + (i * 37) % 700,
        },
    ];

Map<String, dynamic> _objetivoCinta = {
  'nivel': 4,
  'minutos': 30,
  'velocidadMinKmh': 3.5,
  'velocidadMaxKmh': 4.0,
  'inclinacionMinPct': 2,
  'inclinacionMaxPct': 3,
  'kcalEstimadas': 168.4,
};

const _imgs = ['https://formio.test/media/ej/1/0.jpg', 'https://formio.test/media/ej/1/1.jpg'];

Map<String, dynamic> _rutinaSample(DateTime fecha, {String codigo = 'A', String? sesionId}) => {
      'fecha': apiDate(fecha),
      'tienePlan': true,
      'tipoDia': 'fuerza',
      'semana': 12,
      'fase': 'progresion',
      'rutina': {'codigo': codigo, 'nombre': 'Cuerpo completo $codigo · tren inferior y empuje'},
      'plan': {
        'id': 'p1',
        'nombre': 'Recomposición inicial de bajo impacto para principiantes con poco tiempo',
        'origen': 'asignado',
        'semanaVigente': 12,
        'cantidadSemanas': 12,
        'terminado': true,
      },
      'ejercicios': [
        {
          'rutinaEjercicioId': 're1',
          'clave': 'prensa',
          'nombre': 'Prensa de piernas a 45° con pausa abajo',
          'ejercicioId': 'e1',
          'tipo': 'fuerza',
          'series': 4,
          'repsMin': 10,
          'repsMax': 12,
          'descansoSeg': 120,
          'pesoSugeridoKg': 142.5,
          'indicacion': 'Bajá en 3 segundos, pausa de 1 segundo y subí sin trabar las rodillas.',
          'imagenes': _imgs,
        },
        {
          'rutinaEjercicioId': 're2',
          'clave': 'press-banca-mancuernas',
          'nombre': 'Press de banca inclinado con mancuernas',
          'ejercicioId': 'e2',
          'tipo': 'fuerza',
          'series': 3,
          'repsMin': 8,
          'repsMax': 10,
          'descansoSeg': 90,
          'pesoSugeridoKg': 22.5,
          'imagenes': _imgs,
        },
        {
          'rutinaEjercicioId': 're3',
          'clave': 'remo',
          'nombre': 'Remo sentado en polea baja',
          'ejercicioId': 'e3',
          'tipo': 'fuerza',
          'series': 3,
          'repsMin': 12,
          'repsMax': 15,
          'descansoSeg': 75,
          'pesoSugeridoKg': 50,
          'imagenes': <String>[],
        },
        {'rutinaEjercicioId': 're4', 'clave': 'plancha', 'nombre': 'Plancha frontal', 'ejercicioId': 'e4', 'tipo': 'core', 'series': 3, 'duracionSeg': 45, 'descansoSeg': 45},
        {'rutinaEjercicioId': 're5', 'clave': 'caminata', 'nombre': 'Caminata inclinada en cinta', 'tipo': 'cardio', 'duracionMin': 20},
      ],
      'sesionId': ?sesionId,
    };

// --- Repositorios ------------------------------------------------------------

class _Dashboard implements DashboardRepository {
  _Dashboard(this.empty);
  final bool empty;

  @override
  Future<Dashboard> get() async => Dashboard.fromJson(empty
      ? {
          'hoy': {
            'fecha': apiDate(FakeBackend.hoy),
            'pesoCargadoHoy': false,
            'kcalConsumidas': 0,
            'kcalObjetivo': null,
            'proteinaG': 0,
            'rutina': {'tipoDia': 'descanso', 'completada': false},
            'racha': {'actual': 0, 'mejor': 0},
            'notificacionesNoLeidas': 0,
            'kcalQuemadas': {'cinta': 0, 'gym': 0, 'total': 0},
            'cinta': {'tieneCinta': true, 'esDiaDaily': false, 'minutosHechos': 0, 'kcal': 0, 'cumplido': false},
          },
          'progreso': <String, dynamic>{},
          'tendencia30Dias': <Map<String, dynamic>>[],
        }
      : {
          'hoy': {
            'fecha': apiDate(FakeBackend.hoy),
            'pesoKg': 104.8,
            'pesoCargadoHoy': true,
            'kcalConsumidas': 2385,
            'kcalObjetivo': 2210,
            'proteinaG': 118,
            'proteinaObjetivoG': 136,
            'rutina': {'tipoDia': 'fuerza', 'codigo': 'A', 'nombre': 'Cuerpo completo A · tren inferior y empuje', 'completada': false},
            'racha': {'actual': 124, 'mejor': 186},
            'notificacionesNoLeidas': 12,
            'kcalQuemadas': {'cinta': 168.4, 'gym': 310, 'total': 478.4},
            'cinta': {
              'tieneCinta': true,
              'esDiaDaily': true,
              'horaDaily': '09:30:00',
              'objetivo': _objetivoCinta,
              'minutosHechos': 18,
              'kcal': 101,
              'cumplido': false,
            },
          },
          'progreso': {
            'kgBajados': 15.6,
            'kgParaObjetivo': 19.8,
            'progresoObjetivoPct': 44.1,
            'tendenciaSemanalKg': -0.6,
            'pesoInicialKg': 120.4,
            'pesoActualKg': 104.8,
          },
          'tendencia30Dias': _serie30(),
        });
}

class _Weight implements WeightRepository {
  _Weight(this.empty);
  final bool empty;

  @override
  Future<WeightOverview> overview({DateTime? desde, DateTime? hasta}) async => empty
      ? const WeightOverview(pesos: [], diario: [])
      : WeightOverview(
          pesos: [
            for (var i = 0; i < 12; i++)
              Pesaje(
                id: 'p$i',
                fechaHora: FakeBackend.dia(-i).add(const Duration(hours: 7, minutes: 42)),
                pesoKg: 104.8 + i * 0.25,
                nota: i == 2 ? 'Después de un asado largo con la familia, retención de líquidos' : null,
              ),
          ],
          diario: [
            for (final s in _serie30())
              if (asDouble(s['pesoKg']) case final kg?)
                PesoDiario(fecha: asDate(s['fecha'])!, pesoKg: kg, mediaMovil7: asDouble(s['mediaMovil7'])),
          ],
          pesoActualKg: 104.8,
          pesoObjetivoKg: 85,
          tendenciaSemanalKg: -0.6,
          kgBajados: 15.6,
        );

  @override
  Future<ProgresoPeso> progress({DateTime? desde, DateTime? hasta}) async => ProgresoPeso.fromJson(empty
      ? {'desde': apiDate(FakeBackend.dia(-89)), 'hasta': apiDate(FakeBackend.hoy), 'serie': <Object>[]}
      : {
          'desde': apiDate(FakeBackend.dia(-29)),
          'hasta': apiDate(FakeBackend.hoy),
          'serie': _serie30(),
          'pesoInicialKg': 120.4,
          'fechaPesoInicial': '2026-05-02',
          'origenPesoInicial': 'manual',
          'pesoActualKg': 104.8,
          'pesoObjetivoKg': 85,
          'kgBajados': 15.6,
          'kgParaObjetivo': 19.8,
          'progresoObjetivoPct': 44.1,
          'ritmoSemanalKg': -0.6,
          'fechaEstimadaObjetivo': '2027-08-20',
        });

  @override
  Future<List<Medicion>> measurements({DateTime? desde, DateTime? hasta}) async => empty
      ? const []
      : [
          for (var i = 0; i < 5; i++)
            Medicion(
              id: 'm$i',
              fecha: FakeBackend.dia(-i * 14),
              cinturaCm: 112.5 + i * 1.5,
              cuelloCm: 43.5 + i * 0.2,
              caderaCm: 118.0 + i,
              pechoCm: 121.5,
              brazoCm: 38.5,
              musloCm: 66.5,
              porcentajeGrasa: 31.4 + i * 0.6,
            ),
        ];

  @override
  Future<Pesaje> add({required double pesoKg, DateTime? fechaHora, String? nota}) async =>
      Pesaje(id: 'n', fechaHora: fechaHora ?? FakeBackend.hoy, pesoKg: pesoKg);
  @override
  Future<Pesaje> update(String id, {required double pesoKg, DateTime? fechaHora, String? nota}) async =>
      Pesaje(id: id, fechaHora: fechaHora ?? FakeBackend.hoy, pesoKg: pesoKg);
  @override
  Future<void> delete(String id) async {}
  @override
  Future<Medicion> addMeasurement({DateTime? fecha, required Map<Medida, double> valores, String? nota}) async =>
      Medicion(id: 'm', fecha: fecha ?? FakeBackend.hoy);
  @override
  Future<void> deleteMeasurement(String id) async {}
}

class _Meals implements MealsRepository {
  _Meals(this.empty);
  final bool empty;

  @override
  Future<HistorialCalorias> caloriesHistory({DateTime? desde, DateTime? hasta}) async {
    final n = desde == null || hasta == null ? 30 : hasta.difference(desde).inDays + 1;
    return HistorialCalorias.fromJson({
      'desde': apiDate(FakeBackend.dia(1 - n)),
      'hasta': apiDate(FakeBackend.hoy),
      'dias': [
        for (var i = 1 - n; i <= 0; i++)
          {
            'fecha': apiDate(FakeBackend.dia(i)),
            'cantidadComidas': empty || i % 6 == 0 ? 0 : 4,
            'kcalConsumidas': empty || i % 6 == 0 ? 0 : 1800 + (i * 53) % 900,
            'kcalObjetivo': empty ? null : 2210,
            'kcalQuemadas': {'cinta': empty ? 0 : 120, 'gym': empty || i.isOdd ? 0 : 300, 'total': empty ? 0 : (i.isOdd ? 120 : 420)},
            'kcalNetas': empty ? 0 : 1700,
            'balanceKcal': empty || i % 6 == 0 ? null : -510 + (i * 53) % 900,
            'proteinaG': empty ? 0 : 120,
            'proteinaObjetivoG': 136,
          },
      ],
      'promedio': empty
          ? <String, dynamic>{}
          : {'kcalConsumidas': 2231.0, 'kcalObjetivo': 2210.0, 'kcalQuemadas': 270.0, 'kcalNetas': 1961.0, 'balanceKcal': -249.0},
      'diasConRegistro': empty ? 0 : n - n ~/ 6,
      'diasTotales': n,
    });
  }

  @override
  Future<List<Comida>> day(DateTime fecha) async => empty
      ? const []
      : [
          for (final (id, tipo, hora) in [('c1', 'desayuno', '07:55:00'), ('c2', 'almuerzo', '13:05:00'), ('c3', 'merienda', '17:30:00')])
            Comida.fromJson({
              'id': id,
              'fecha': apiDate(fecha),
              'tipo': tipo,
              'hora': hora,
              'kcalTotal': 1250,
              'nota': id == 'c2' ? 'Comí afuera, porciones estimadas a ojo por la IA' : null,
              'items': [
                {'id': '${id}i1', 'descripcion': 'Milanesa de ternera a la napolitana con jamón y queso', 'gramos': 320, 'kcal': 812, 'proteinaG': 52.4, 'carbohidratosG': 38.2, 'grasaG': 41.7, 'origen': 'ia'},
                {'id': '${id}i2', 'descripcion': 'Puré de papas', 'gramos': 250, 'kcal': 438, 'proteinaG': 6.1, 'carbohidratosG': 52.5, 'grasaG': 18.3},
              ],
            }),
        ];

  @override
  Future<ResumenDia> summary(DateTime fecha) async => ResumenDia.fromJson(empty
      ? {
          'fecha': apiDate(fecha),
          'consumido': {'kcal': 0, 'proteinaG': 0, 'carbohidratosG': 0, 'grasaG': 0},
          'objetivo': <String, dynamic>{},
          'cantidadComidas': 0,
        }
      : {
          'fecha': apiDate(fecha),
          'consumido': {'kcal': 3750, 'proteinaG': 175.5, 'carbohidratosG': 272.1, 'grasaG': 180},
          'objetivo': {'kcal': 2210, 'proteinaG': 136},
          'restanteKcal': -1540,
          'restanteProteinaG': -39.5,
          'cantidadComidas': 3,
        });

  @override
  Future<List<Alimento>> searchFoods(String query, {int limite = 30}) async => const [];
  @override
  Future<Comida> create({required DateTime fecha, required TipoComida tipo, String? hora, String? nota, required List<ItemDraft> items}) =>
      throw UnimplementedError();
  @override
  Future<Comida> addItem(String comidaId, ItemDraft item) => throw UnimplementedError();
  @override
  Future<Comida> removeItem(String comidaId, String itemId) => throw UnimplementedError();
  @override
  Future<void> delete(String comidaId) async {}
  @override
  Future<Estimacion> estimate(String texto) => throw UnimplementedError();
}

class _Gym implements GymRepository {
  _Gym(this.empty);
  final bool empty;
  Sesion? _current;

  Map<String, dynamic> _sinPlan(DateTime f) => {'fecha': apiDate(f), 'tienePlan': false, 'tipoDia': 'descanso', 'ejercicios': <Object>[]};

  @override
  Future<RutinaDelDia> routineOfDay([DateTime? fecha]) async => RutinaDelDia.fromJson(
      empty ? _sinPlan(FakeBackend.hoy) : _rutinaSample(FakeBackend.hoy, sesionId: _current?.id));

  @override
  Future<PlanSemanal> weekPlan([DateTime? fecha]) async => PlanSemanal.fromJson({
        'desde': apiDate(FakeBackend.hoy),
        'hasta': apiDate(FakeBackend.dia(6)),
        'tienePlan': !empty,
        'dias': [
          for (var i = 0; i < 7; i++)
            empty
                ? _sinPlan(FakeBackend.dia(i))
                : (i == 0 || i == 2 || i == 4)
                    ? _rutinaSample(FakeBackend.dia(i), codigo: i == 2 ? 'B' : 'A', sesionId: i == 0 ? 's-prev' : null)
                    : {'fecha': apiDate(FakeBackend.dia(i)), 'tienePlan': true, 'tipoDia': i == 5 ? 'cardio' : 'descanso', 'ejercicios': <Object>[]},
        ],
      });

  @override
  Future<Plan?> plan() async => empty
      ? null
      : Plan.fromJson({
          'id': 'plan1',
          'fechaInicio': '2026-09-21',
          'descripcion': 'Principiante, cuerpo completo',
          'rutinas': [
            for (final c in ['A', 'B'])
              {
                'codigo': c,
                'nombre': 'Cuerpo completo $c · tren inferior y empuje',
                'ejercicios': [
                  for (final e in _rutinaSample(FakeBackend.hoy)['ejercicios'] as List)
                    {'clave': e['clave'], 'nombre': e['nombre'], 'ejercicioId': e['ejercicioId'], 'tipo': e['tipo']},
                ],
              },
          ],
        });

  @override
  Future<Plan> generatePlan({DateTime? fechaInicio}) => throw UnimplementedError();

  @override
  Future<Sesion> startSession({DateTime? fecha}) async =>
      _current = Sesion(id: 's1', fecha: FakeBackend.hoy, estado: 'enCurso', inicio: FakeBackend.hoy.add(const Duration(hours: 19)));

  @override
  Future<Sesion> session(String id) async =>
      _current ?? Sesion(id: id, fecha: FakeBackend.hoy, estado: 'enCurso', inicio: FakeBackend.hoy.add(const Duration(hours: 19)));

  @override
  Future<Sesion> addSet(String sesionId, {required String rutinaEjercicioId, double? pesoKg, int? reps, int? duracionSeg}) async =>
      session(sesionId);
  @override
  Future<Sesion> finish(String sesionId, {String? nota}) async => session(sesionId);

  @override
  Future<List<Sesion>> sessions({DateTime? desde, DateTime? hasta}) async => empty
      ? const []
      : [
          for (var i = 0; i < 6; i++)
            Sesion(
              id: 'h$i',
              fecha: FakeBackend.dia(-i * 2 - 2),
              codigoRutina: i.isEven ? 'A' : 'B',
              semana: 12 - i ~/ 3,
              estado: 'completada',
              inicio: FakeBackend.dia(-i * 2 - 2).add(const Duration(hours: 19)),
              fin: FakeBackend.dia(-i * 2 - 2).add(const Duration(hours: 20, minutes: 12)),
              cantidadSeries: 17,
              volumenKg: 12450,
            ),
        ];

  @override
  Future<Ejercicio> exercise(String id) async => Ejercicio.fromJson({
        'id': id,
        'nombre': 'Prensa de piernas a 45° con pausa abajo',
        'grupoMuscular': empty ? null : 'Cuádriceps',
        'musculosSecundarios': empty ? <String>[] : ['Glúteos', 'Isquiotibiales', 'Aductores'],
        'equipamiento': empty ? null : 'Máquina',
        'nivel': 'principiante',
        'instrucciones': empty
            ? <String>[]
            : [
                'Sentate en la máquina con la espalda bien apoyada en el respaldo y los pies a la altura de los hombros.',
                'Destrabá el seguro y bajá la plataforma de forma controlada hasta que las rodillas formen 90°.',
                'Empujá con los talones hasta casi extender las piernas, sin trabar las rodillas.',
              ],
        'instruccionesTraducidas': true,
        'imagenes': empty || id == 'e3' ? <String>[] : _imgs,
      });

  @override
  Future<List<HistorialSesion>> exerciseHistory(String id) async => empty
      ? const []
      : [
          // Como la API: de la más vieja a la más nueva.
          for (var i = 7; i >= 0; i--)
            HistorialSesion(fecha: FakeBackend.dia(-i * 7), mejorPesoKg: 142.5 - i * 5, repsTotales: 44, volumenKg: 6270 - i * 200, series: 4),
        ];

  @override
  Future<Racha> streak() async => empty ? const Racha() : const Racha(actual: 124, mejor: 186);
}

class _Treadmill implements TreadmillRepository {
  _Treadmill(this.empty);
  final bool empty;

  Map<String, dynamic> _sesion(String id, DateTime f) => {
        'id': id,
        'fecha': apiDate(f),
        'fechaHoraInicio': '${apiDate(f)}T09:31:00',
        'minutos': 30,
        'velocidadKmh': 3.8,
        'inclinacionPct': 2.5,
        'pesoKgUsado': 104.8,
        'kcalEstimadas': 171.2,
        'nota': 'Daily larga, caminé toda la reunión de planificación',
      };

  @override
  Future<CintaHoy> today() async => CintaHoy.fromJson({
        'fecha': apiDate(FakeBackend.hoy),
        'tieneCinta': true,
        'esDiaDaily': !empty,
        'horaDaily': '09:30:00',
        'objetivo': _objetivoCinta,
        'semana': {'numero': empty ? 1 : 14, 'inicio': apiDate(FakeBackend.hoy), 'diasCompletos': empty ? 0 : 2, 'diasParaAvanzar': 3},
        'hecho': {'sesiones': <Object>[], 'minutos': empty ? 0 : 18, 'kcal': empty ? 0 : 101, 'cumplido': false},
      });

  @override
  Future<SesionCinta> save(NuevaSesionCinta s) async => SesionCinta.fromJson(_sesion('n', FakeBackend.hoy));

  @override
  Future<HistorialCinta> history({DateTime? desde, DateTime? hasta}) async => HistorialCinta.fromJson(empty
      ? {'sesiones': <Object>[], 'semanas': <Object>[], 'totalMinutos': 0, 'totalKcal': 0}
      : {
          'sesiones': [for (var i = 0; i < 10; i++) _sesion('t$i', FakeBackend.dia(-i))],
          'semanas': [
            for (var w = 0; w < 6; w++)
              {'inicio': apiDate(FakeBackend.dia(-w * 7)), 'nivel': 4 - w ~/ 2, 'diasCompletos': w == 0 ? 2 : 3, 'completa': w != 0, 'minutos': 1290, 'kcal': 7362.5},
          ],
          'totalMinutos': 12840,
          'totalKcal': 73210.5,
        });
}

class _Account implements AccountRepository {
  _Account(this.empty);
  final bool empty;

  @override
  Future<Perfil> profile() async => Perfil.fromJson(empty
      ? {'calculados': <String, dynamic>{}}
      : {
          'edad': 38,
          'sexo': 'masculino',
          'alturaCm': 178,
          'nivelActividad': 'moderado',
          'pesoObjetivoKg': 85,
          'ritmoObjetivoKgSemana': 0.5,
          'diasGym': ['lunes', 'miercoles', 'viernes', 'sabado'],
          'horaGym': '19:00:00',
          'diaCardio': 'domingo',
          'horaLimitePeso': '10:00',
          'horaDaily': '09:30:00',
          'diasDaily': ['lunes', 'martes', 'miercoles', 'jueves', 'viernes'],
          'tieneCinta': true,
          'pesoInicialKg': 120.4,
          'fechaPesoInicial': '2026-05-02',
          'calculados': {
            'pesoActualKg': 104.8,
            'pesoInicialKg': 120.4,
            'fechaPesoInicial': '2026-05-02',
            'origenPesoInicial': 'manual',
            'pesoMinimoKg': 104.6,
            'imc': 33.1,
            'categoriaImc': 'Obesidad grado I',
            'tmbKcal': 2010,
            'tdeeKcal': 3115,
            'kcalObjetivo': 2210,
            'proteinaObjetivoG': 136,
            'porcentajeGrasa': 31.4,
            'kgBajados': 15.6,
            'kgParaObjetivo': 19.8,
            'progresoObjetivoPct': 44.1,
          },
        });

  @override
  Future<Perfil> updateProfile(Perfil p) async => p;
  @override
  Future<Perfil> setInitialWeight({double? pesoKg, DateTime? fecha}) => profile();
  @override
  Future<List<AlimentoNoConsumido>> excludedFoods() async => empty
      ? const []
      : const [
          AlimentoNoConsumido(nombre: 'Palta'),
          AlimentoNoConsumido(nombre: 'Pescados y mariscos', excepciones: ['merluza', 'salmón rosado', 'atún al natural']),
          AlimentoNoConsumido(nombre: 'Berenjena'),
        ];
  @override
  Future<List<AlimentoNoConsumido>> updateExcludedFoods(List<AlimentoNoConsumido> items) async => items;
  @override
  Future<List<Logro>> achievements() async => empty
      ? const []
      : [
          for (var i = 0; i < 7; i++)
            Logro(
              id: 'l$i',
              tipo: i.isEven ? 'kgBajado' : 'nuevoMinimo',
              titulo: i.isEven ? '¡${15 - i} kg menos desde que empezaste!' : 'Nuevo mínimo: ${Fmt2.kg(104.6 + i)} kg',
              descripcion: 'Seguí así: cada semana cuenta, aunque la balanza no siempre lo muestre.',
              fecha: FakeBackend.dia(-i * 9),
            ),
        ];
}

/// Formato mínimo para armar textos de ejemplo sin depender de intl.
abstract final class Fmt2 {
  static String kg(double v) => v.toStringAsFixed(1).replaceAll('.', ',');
}

class _Coach implements CoachRepository {
  _Coach(this.empty);
  final bool empty;

  static const _receta = {
    'nombre': 'Pollo al horno con calabaza y batata asada con romero',
    'ingredientes': [
      {'nombre': 'pechuga de pollo sin piel', 'cantidad': '200 g'},
      {'nombre': 'calabaza en cubos', 'cantidad': '250 g'},
      {'nombre': 'batata', 'cantidad': '150 g'},
      {'nombre': 'aceite de oliva extra virgen', 'cantidad': '1 cucharada'},
    ],
    'pasos': [
      'Precalentá el horno a 200 °C.',
      'Cortá la calabaza y la batata en cubos parejos para que se cocinen al mismo tiempo.',
      'Horneá todo 35 minutos dando vuelta a la mitad.',
    ],
    'kcalAprox': 620,
    'proteinaAprox': 52.5,
  };

  @override
  Future<List<Conversacion>> conversations() async => empty
      ? const []
      : [Conversacion(id: 'cv1', titulo: 'Cena alta en proteína', fechaUltimoMensaje: FakeBackend.hoy)];

  @override
  Future<(Conversacion, List<MensajeCoach>)> conversation(String id) async => (
        Conversacion(id: id, titulo: 'Cena alta en proteína'),
        [
          MensajeCoach(id: 'u1', rol: 'usuario', texto: '¿Qué ceno hoy? Me quedan unas 900 kcal y quiero algo con mucha proteína.', fechaHora: FakeBackend.hoy),
          MensajeCoach.fromJson({
            'id': 'm1',
            'rol': 'coach',
            'texto': 'Te quedan unas 900 kcal y vas 40 g abajo de proteína. Te propongo esto, que además se prepara rápido:',
            'fechaHora': '${apiDate(FakeBackend.hoy)}T20:31:00',
            'receta': _receta,
          }),
        ],
      );

  @override
  Future<RespuestaCoach> send(String texto, {String? conversacionId}) async => RespuestaCoach.fromJson({
        'conversacionId': 'cv1',
        'mensajeId': 'm2',
        'respuesta': 'Dale.',
        'fechaHora': '${apiDate(FakeBackend.hoy)}T20:32:00',
      });
}

class _Notifications implements NotificationsRepository {
  _Notifications(this.empty);
  final bool empty;

  @override
  Future<NotificacionesPage> list({bool soloNoLeidas = false, int pagina = 1, int tamanio = 30}) async => empty
      ? const NotificacionesPage(items: [], total: 0)
      : NotificacionesPage(items: [
          for (final (i, tipo) in ['logro', 'peso', 'gym', 'comidas', 'cinta', 'sistema'].indexed)
            Notificacion(
              id: 'n$i',
              tipo: tipo,
              titulo: i == 0 ? '¡Nuevo mínimo histórico: 104,6 kg después de 7 meses!' : 'Recordatorio de $tipo',
              mensaje: 'No te olvides de registrar lo de hoy antes de las 22 h para no cortar la racha de 124 días.',
              fechaHora: FakeBackend.hoy.add(Duration(hours: 9 - i)),
              leida: i > 2,
            ),
        ], total: 6);

  @override
  Future<int> unreadCount() async => empty ? 0 : 12;
  @override
  Future<void> markRead(String id) async {}
  @override
  Future<int> markAllRead() async => 0;
}
