import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/invalidation.dart';
import '../data/weight_repository_impl.dart';
import '../domain/weight.dart';

final weightRepositoryProvider = Provider<WeightRepository>((ref) => WeightRepositoryImpl(ref.watch(apiClientProvider)));

/// Rango del gráfico de peso, en días.
class WeightRange extends Notifier<int> {
  @override
  int build() => 90;
  void set(int days) => state = days;
}

final weightRangeProvider = NotifierProvider<WeightRange, int>(WeightRange.new);

final weightOverviewProvider = FutureProvider<WeightOverview>((ref) {
  final days = ref.watch(weightRangeProvider);
  final now = DateTime.now();
  return ref.watch(weightRepositoryProvider).overview(desde: now.subtract(Duration(days: days - 1)), hasta: now);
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

  /// La API no tiene PUT de pesajes: editar = borrar y volver a cargar con la
  /// misma fecha y hora.
  Future<void> edit(Pesaje original, double kg, {DateTime? fechaHora, String? nota}) async {
    await _repo.delete(original.id);
    await _repo.add(pesoKg: kg, fechaHora: fechaHora ?? original.fechaHora, nota: nota);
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
