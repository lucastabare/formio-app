import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';
import '../domain/gym.dart';

class GymRepositoryImpl implements GymRepository {
  GymRepositoryImpl(this.api);
  final ApiClient api;

  @override
  Future<RutinaDelDia> routineOfDay([DateTime? fecha]) async => RutinaDelDia.fromJson(asJson(await api.get(
        '/api/plan/rutina-del-dia',
        query: {'fecha': fecha == null ? null : apiDate(fecha)},
      )));

  @override
  Future<PlanSemanal> weekPlan([DateTime? fecha]) async => PlanSemanal.fromJson(asJson(await api.get(
        '/api/gym/plan-semanal',
        query: {'fecha': fecha == null ? null : apiDate(fecha)},
      )));

  @override
  Future<Plan?> plan() async {
    try {
      return Plan.fromJson(asJson(await api.get('/api/plan')));
    } on ApiException catch (e) {
      if (e.statusCode == 404 || e.code == 'PLAN_NO_ENCONTRADO') return null;
      rethrow;
    }
  }

  @override
  Future<Plan> generatePlan({DateTime? fechaInicio}) async => Plan.fromJson(asJson(await api.post(
        '/api/plan/generar',
        body: {if (fechaInicio != null) 'fechaInicio': apiDate(fechaInicio)},
      )));

  @override
  Future<Sesion> startSession({DateTime? fecha}) async =>
      Sesion.fromJson(asJson(await api.post('/api/entrenamientos', body: {if (fecha != null) 'fecha': apiDate(fecha)})));

  @override
  Future<Sesion> session(String id) async => Sesion.fromJson(asJson(await api.get('/api/entrenamientos/$id')));

  @override
  Future<Sesion> addSet(String sesionId,
          {required String rutinaEjercicioId, double? pesoKg, int? reps, int? duracionSeg}) async =>
      Sesion.fromJson(asJson(await api.post('/api/entrenamientos/$sesionId/series', body: {
        'rutinaEjercicioId': rutinaEjercicioId,
        'pesoKg': ?pesoKg,
        'reps': ?reps,
        'duracionSeg': ?duracionSeg,
      })));

  @override
  Future<Sesion> finish(String sesionId, {String? nota}) async => Sesion.fromJson(asJson(await api.post(
        '/api/entrenamientos/$sesionId/finalizar',
        body: {if (nota != null && nota.isNotEmpty) 'nota': nota},
      )));

  @override
  Future<List<Sesion>> sessions({DateTime? desde, DateTime? hasta}) async {
    final data = await api.get('/api/entrenamientos', query: {
      'desde': desde == null ? null : apiDate(desde),
      'hasta': hasta == null ? null : apiDate(hasta),
    });
    return asJsonList(data).map(Sesion.fromJson).toList()..sort((a, b) => b.fecha.compareTo(a.fecha));
  }

  @override
  Future<Ejercicio> exercise(String id) async => Ejercicio.fromJson(asJson(await api.get('/api/ejercicios/$id')));

  @override
  Future<List<HistorialSesion>> exerciseHistory(String id) async {
    final data = asJson(await api.get('/api/ejercicios/$id/historial'));
    return asJsonList(data['sesiones']).map(HistorialSesion.fromJson).toList()
      ..sort((a, b) => a.fecha.compareTo(b.fecha));
  }

  @override
  Future<Racha> streak() async => Racha.fromJson(asJson(await api.get('/api/entrenamientos/racha')));
}
