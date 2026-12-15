import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/invalidation.dart';
import '../data/weight_repository_impl.dart';
import '../domain/weight.dart';

final weightRepositoryProvider = Provider<WeightRepository>((ref) => WeightRepositoryImpl(ref.watch(apiClientProvider)));

/// Filtro del gráfico de descenso. "Todo" arranca en el peso inicial (default
/// de `/api/pesos/progreso`); el historial de pesajes pide hasta 10 años.
enum WeightRange {
  m1('1M', 30),
  m3('3M', 90),
  all('Todo', null);

  const WeightRange(this.label, this.days);
  final String label;
  final int? days;

  /// Días del historial de pesajes (`GET /api/pesos`).
  int get historyDays => days ?? 3650;
}

class WeightRangeNotifier extends Notifier<WeightRange> {
  @override
  WeightRange build() => WeightRange.m3;
  void set(WeightRange r) => state = r;
}

final weightRangeProvider = NotifierProvider<WeightRangeNotifier, WeightRange>(WeightRangeNotifier.new);

final weightOverviewProvider = FutureProvider<WeightOverview>((ref) {
  final range = ref.watch(weightRangeProvider);
  final now = DateTime.now();
  return ref
      .watch(weightRepositoryProvider)
      .overview(desde: now.subtract(Duration(days: range.historyDays - 1)), hasta: now);
});

/// Progreso del descenso para la card y el gráfico (`GET /api/pesos/progreso`).
final weightProgressProvider = FutureProvider<ProgresoPeso>((ref) {
  final range = ref.watch(weightRangeProvider);
  final now = DateTime.now();
  final days = range.days;
  return ref
      .watch(weightRepositoryProvider)
      .progress(desde: days == null ? null : now.subtract(Duration(days: days - 1)), hasta: now);
});

final measurementsProvider = FutureProvider<List<Medicion>>((ref) => ref.watch(weightRepositoryProvider).measurements(
      desde: DateTime.now().subtract(const Duration(days: 730)),
      hasta: DateTime.now(),
    ));

/// Acciones de peso/medidas: escriben y refrescan lo que depende de ellas
/// (inicio, perfil con calculados, logros, notificaciones).
class WeightActions {
  WeightActions(this.ref);
  final Ref ref;

  WeightRepository get _repo => ref.read(weightRepositoryProvider);

  Future<void> add(double kg, {DateTime? fechaHora, String? nota}) async {
    await _repo.add(pesoKg: kg, fechaHora: fechaHora, nota: nota);
    _afterWeight();
  }

  /// Edita el pesaje en el lugar (`PUT /api/pesos/{id}`): conserva el id y, si
  /// no se cambió, la fecha y hora.
  Future<void> edit(Pesaje original, double kg, {DateTime? fechaHora, String? nota}) async {
    await _repo.update(original.id, pesoKg: kg, fechaHora: fechaHora, nota: nota);
    _afterWeight();
  }

  Future<void> delete(String id) async {
    await _repo.delete(id);
    _afterWeight();
  }

  Future<void> addMeasurement(Map<Medida, double> valores, {DateTime? fecha, String? nota}) async {
    await _repo.addMeasurement(valores: valores, fecha: fecha, nota: nota);
    Invalidate.measurements(ref);
  }

  Future<void> deleteMeasurement(String id) async {
    await _repo.deleteMeasurement(id);
    Invalidate.measurements(ref);
  }

  void _afterWeight() => Invalidate.weight(ref);
}

final weightActionsProvider = Provider<WeightActions>(WeightActions.new);
