import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/invalidation.dart';
import '../../../core/providers.dart';
import '../../../core/utils/json.dart';
import '../data/meals_repository_impl.dart';
import '../domain/meals.dart';

final mealsRepositoryProvider = Provider<MealsRepository>((ref) => MealsRepositoryImpl(ref.watch(apiClientProvider)));

/// Día que se está viendo en Comidas.
class SelectedMealDate extends Notifier<DateTime> {
  @override
  DateTime build() => dateOnly(DateTime.now());

  void set(DateTime d) {
    final day = dateOnly(d);
    final today = dateOnly(DateTime.now());
    state = day.isAfter(today) ? today : day;
  }

  void shift(int days) => set(state.add(Duration(days: days)));
}

final selectedMealDateProvider = NotifierProvider<SelectedMealDate, DateTime>(SelectedMealDate.new);

final dayMealsProvider =
    FutureProvider.family<List<Comida>, DateTime>((ref, fecha) => ref.watch(mealsRepositoryProvider).day(fecha));

final daySummaryProvider =
    FutureProvider.family<ResumenDia, DateTime>((ref, fecha) => ref.watch(mealsRepositoryProvider).summary(fecha));

/// Filtro del historial de calorías.
enum CaloriesRange {
  d7('7D', 7),
  d30('30D', 30);

  const CaloriesRange(this.label, this.days);
  final String label;
  final int days;
}

class CaloriesRangeNotifier extends Notifier<CaloriesRange> {
  @override
  CaloriesRange build() => CaloriesRange.d7;
  void set(CaloriesRange r) => state = r;
}

final caloriesRangeProvider = NotifierProvider<CaloriesRangeNotifier, CaloriesRange>(CaloriesRangeNotifier.new);

/// `GET /api/comidas/historial` de los últimos 7 o 30 días (hoy incluido).
final caloriesHistoryProvider = FutureProvider<HistorialCalorias>((ref) {
  final range = ref.watch(caloriesRangeProvider);
  final hoy = dateOnly(DateTime.now());
  return ref
      .watch(mealsRepositoryProvider)
      .caloriesHistory(desde: hoy.subtract(Duration(days: range.days - 1)), hasta: hoy);
});

final foodSearchProvider = FutureProvider.autoDispose.family<List<Alimento>, String>((ref, q) async {
  if (q.trim().length < 2) return const [];
  // Debounce: si el texto cambia antes de 300 ms, este provider se descarta.
  var disposed = false;
  ref.onDispose(() => disposed = true);
  await Future<void>.delayed(const Duration(milliseconds: 300));
  if (disposed) return const [];
  return ref.watch(mealsRepositoryProvider).searchFoods(q.trim());
});

class MealsActions {
  MealsActions(this.ref);
  final Ref ref;
  MealsRepository get _repo => ref.read(mealsRepositoryProvider);

  Future<Comida> create({
    required DateTime fecha,
    required TipoComida tipo,
    String? hora,
    String? nota,
    required List<ItemDraft> items,
  }) async {
    final c = await _repo.create(fecha: fecha, tipo: tipo, hora: hora, nota: nota, items: items);
    Invalidate.meals(ref, fecha);
    return c;
  }

  Future<void> addItems(String comidaId, DateTime fecha, List<ItemDraft> items) async {
    try {
      for (final i in items) {
        await _repo.addItem(comidaId, i);
      }
    } finally {
      Invalidate.meals(ref, fecha);
    }
  }

  Future<void> removeItem(Comida c, ComidaItem item) async {
    await _repo.removeItem(c.id, item.id);
    Invalidate.meals(ref, c.fecha);
  }

  Future<void> delete(Comida c) async {
    await _repo.delete(c.id);
    Invalidate.meals(ref, c.fecha);
  }

  Future<Estimacion> estimate(String texto) => _repo.estimate(texto);
}

final mealsActionsProvider = Provider<MealsActions>(MealsActions.new);
