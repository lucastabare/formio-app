import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/invalidation.dart';
import '../../../core/providers.dart';
import '../data/gym_repository_impl.dart';
import '../domain/gym.dart';

final gymRepositoryProvider = Provider<GymRepository>((ref) => GymRepositoryImpl(ref.watch(apiClientProvider)));

final todayRoutineProvider = FutureProvider<RutinaDelDia>((ref) => ref.watch(gymRepositoryProvider).routineOfDay());

/// Lunes a domingo de la semana actual, cada día con su rutina (una sola llamada).
final weekPlanProvider = FutureProvider<PlanSemanal>((ref) => ref.watch(gymRepositoryProvider).weekPlan());

final planProvider = FutureProvider<Plan?>((ref) => ref.watch(gymRepositoryProvider).plan());

final streakProvider = FutureProvider<Racha>((ref) => ref.watch(gymRepositoryProvider).streak());

final sessionsHistoryProvider = FutureProvider<List<Sesion>>((ref) => ref.watch(gymRepositoryProvider).sessions(
      desde: DateTime.now().subtract(const Duration(days: 180)),
      hasta: DateTime.now(),
    ));

final sessionDetailProvider =
    FutureProvider.autoDispose.family<Sesion, String>((ref, id) => ref.watch(gymRepositoryProvider).session(id));

final exerciseProvider =
    FutureProvider.family<Ejercicio, String>((ref, id) => ref.watch(gymRepositoryProvider).exercise(id));

final exerciseHistoryProvider = FutureProvider.autoDispose
    .family<List<HistorialSesion>, String>((ref, id) => ref.watch(gymRepositoryProvider).exerciseHistory(id));

/// Series, reps e imágenes de cada ejercicio del plan, por id de catálogo.
/// `GET /api/plan` no las trae: salen del plan semanal y de la rutina de hoy
/// (`EjercicioDelDiaDto`), que ya están cargados en la pantalla Gym.
final planPrescriptionsProvider = Provider<Map<String, EjercicioPrescrito>>((ref) {
  final dias = [
    ?ref.watch(todayRoutineProvider).value,
    ...?ref.watch(weekPlanProvider).value?.dias,
  ];
  return {
    for (final d in dias.reversed)
      for (final e in d.ejercicios)
        if (e.ejercicioId != null) e.ejercicioId!: e,
  };
});

/// Las imágenes de ejercicios son URLs públicas absolutas (`https://…/media/…`).
/// Una ruta relativa (no debería llegar) se resuelve contra la API.
String imageUrl(String path) => path.startsWith('http') ? path : '${Env.baseUrl}$path';

class GymActions {
  GymActions(this.ref);
  final Ref ref;
  GymRepository get _repo => ref.read(gymRepositoryProvider);

  Future<Plan> generatePlan() async {
    final p = await _repo.generatePlan();
    Invalidate.workout(ref);
    ref.invalidate(planProvider);
    return p;
  }
}

final gymActionsProvider = Provider<GymActions>(GymActions.new);
