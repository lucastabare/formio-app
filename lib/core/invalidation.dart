import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/account/presentation/account_providers.dart';
import '../features/dashboard/presentation/dashboard_providers.dart';
import '../features/gym/presentation/gym_providers.dart';
import '../features/meals/presentation/meals_providers.dart';
import '../features/notifications/presentation/notifications_providers.dart';
import '../features/treadmill/presentation/treadmill_providers.dart';
import '../features/weight/presentation/weight_providers.dart';
import 'utils/json.dart';

/// Qué refrescar después de cada escritura. Centralizado para que las
/// features no se importen entre sí para invalidarse.
abstract final class Invalidate {
  /// Peso cargado/borrado: recalcula perfil, logros y notificaciones.
  static void weight(Ref ref) {
    ref.invalidate(weightOverviewProvider);
    ref.invalidate(weightProgressProvider);
    ref.invalidate(dashboardProvider);
    ref.invalidate(unreadCountProvider);
    ref.invalidate(profileProvider);
    ref.invalidate(achievementsProvider);
    ref.invalidate(daySummaryProvider); // la proteína objetivo depende del peso
  }

  static void measurements(Ref ref) {
    ref.invalidate(measurementsProvider);
    ref.invalidate(profileProvider);
  }

  /// Perfil editado: objetivos, plan semanal y recordatorios cambian.
  static void profile(Ref ref) {
    ref.invalidate(profileProvider);
    ref.invalidate(dashboardProvider);
    ref.invalidate(daySummaryProvider);
    ref.invalidate(weightOverviewProvider);
    ref.invalidate(weightProgressProvider);
    ref.invalidate(todayRoutineProvider);
    ref.invalidate(weekPlanProvider);
    // La daily (horario, días, si hay cinta) vive en el perfil.
    ref.invalidate(treadmillTodayProvider);
  }

  /// Sesión de cinta guardada: kcal quemadas del día, racha de actividad y recordatorios.
  static void treadmill(Ref ref) {
    ref.invalidate(treadmillTodayProvider);
    ref.invalidate(treadmillHistoryProvider);
    ref.invalidate(dashboardProvider);
    ref.invalidate(caloriesHistoryProvider);
    ref.invalidate(unreadCountProvider);
  }

  /// Comidas del día [fecha] cambiaron: resumen, lista e inicio.
  static void meals(Ref ref, DateTime fecha) {
    final d = dateOnly(fecha);
    ref.invalidate(dayMealsProvider(d));
    ref.invalidate(daySummaryProvider(d));
    ref.invalidate(dashboardProvider);
    ref.invalidate(caloriesHistoryProvider);
  }

  /// Sesión iniciada/finalizada o plan regenerado.
  static void workout(Ref ref) {
    ref.invalidate(todayRoutineProvider);
    ref.invalidate(weekPlanProvider);
    ref.invalidate(streakProvider);
    ref.invalidate(sessionsHistoryProvider);
    ref.invalidate(dashboardProvider);
    ref.invalidate(unreadCountProvider);
    ref.invalidate(caloriesHistoryProvider); // kcal quemadas en gym
  }
}
