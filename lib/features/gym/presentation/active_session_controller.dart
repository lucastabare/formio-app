import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/invalidation.dart';
import '../domain/gym.dart';
import 'gym_providers.dart';

class ActiveSessionState {
  const ActiveSessionState({required this.rutina, this.sesion});
  final RutinaDelDia rutina;
  final Sesion? sesion;

  bool get started => sesion != null;
  bool get finished => sesion?.completada ?? false;

  /// Índice del primer ejercicio con series pendientes.
  int get firstPending {
    final s = sesion;
    if (s == null) return 0;
    for (var i = 0; i < rutina.ejercicios.length; i++) {
      final e = rutina.ejercicios[i];
      final target = e.esCardio ? 1 : (e.series == 0 ? 1 : e.series);
      if (s.seriesDe(e.rutinaEjercicioId).length < target) return i;
    }
    return rutina.ejercicios.isEmpty ? 0 : rutina.ejercicios.length - 1;
  }

  ActiveSessionState withSesion(Sesion s) => ActiveSessionState(rutina: rutina, sesion: s);
}

/// Rutina del día + sesión en curso (si la hay).
class ActiveSessionController extends AsyncNotifier<ActiveSessionState> {
  GymRepository get _repo => ref.read(gymRepositoryProvider);

  @override
  Future<ActiveSessionState> build() async {
    final rutina = await ref.read(gymRepositoryProvider).routineOfDay();
    Sesion? sesion;
    if (rutina.sesionId != null) sesion = await _repo.session(rutina.sesionId!);
    return ActiveSessionState(rutina: rutina, sesion: sesion);
  }

  Future<void> start() async {
    final current = state.requireValue;
    if (current.started) return;
    final s = await _repo.startSession();
    state = AsyncData(current.withSesion(s));
    Invalidate.workout(ref);
  }

  Future<void> addSet(EjercicioPrescrito e, {double? pesoKg, int? reps, int? duracionSeg}) async {
    final current = state.requireValue;
    final s = await _repo.addSet(
      current.sesion!.id,
      rutinaEjercicioId: e.rutinaEjercicioId,
      pesoKg: pesoKg,
      reps: reps,
      duracionSeg: duracionSeg,
    );
    state = AsyncData(current.withSesion(s));
  }

  Future<Sesion> finish({String? nota}) async {
    final current = state.requireValue;
    final s = await _repo.finish(current.sesion!.id, nota: nota);
    state = AsyncData(current.withSesion(s));
    Invalidate.workout(ref);
    return s;
  }
}

final activeSessionProvider =
    AsyncNotifierProvider.autoDispose<ActiveSessionController, ActiveSessionState>(ActiveSessionController.new);
