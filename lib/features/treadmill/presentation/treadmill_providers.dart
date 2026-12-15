import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/invalidation.dart';
import '../../../core/providers.dart';
import '../../account/domain/account.dart';
import '../../account/presentation/account_providers.dart';
import '../../notifications/data/local_notifications.dart';
import '../data/treadmill_repository_impl.dart';
import '../domain/treadmill.dart';
import '../domain/treadmill_reminder.dart';

final treadmillRepositoryProvider =
    Provider<TreadmillRepository>((ref) => TreadmillRepositoryImpl(ref.watch(apiClientProvider)));

final treadmillTodayProvider = FutureProvider<CintaHoy>((ref) => ref.watch(treadmillRepositoryProvider).today());

/// Historial de la pestaña "Cinta" de Gym: las últimas 12 semanas.
final treadmillHistoryProvider = FutureProvider<HistorialCinta>((ref) {
  final now = DateTime.now();
  return ref.watch(treadmillRepositoryProvider).history(desde: now.subtract(const Duration(days: 83)), hasta: now);
});

class TreadmillActions {
  TreadmillActions(this.ref);
  final Ref ref;

  Future<SesionCinta> save(NuevaSesionCinta s) async {
    final saved = await ref.read(treadmillRepositoryProvider).save(s);
    Invalidate.treadmill(ref);
    return saved;
  }
}

final treadmillActionsProvider = Provider<TreadmillActions>(TreadmillActions.new);

/// Mantener la pantalla encendida durante la sesión (wakelock). Se puede
/// reemplazar en tests.
abstract interface class ScreenAwake {
  Future<void> enable();
  Future<void> disable();
}

class WakelockScreenAwake implements ScreenAwake {
  const WakelockScreenAwake();
  @override
  Future<void> enable() => WakelockPlus.enable();
  @override
  Future<void> disable() => WakelockPlus.disable();
}

final screenAwakeProvider = Provider<ScreenAwake>((ref) => const WakelockScreenAwake());

/// Aviso local de la cinta (zonedSchedule). En tests se reemplaza por un fake.
final treadmillReminderSchedulerProvider =
    Provider<TreadmillReminderScheduler>((ref) => LocalNotifications.instance);

/// Mantiene el aviso local de la cinta en línea con el perfil (horario, días y
/// si hay cinta). Nunca tira: un aviso que no se pudo programar no debe romper
/// el guardado del perfil ni el arranque.
class TreadmillReminders {
  TreadmillReminders(this.ref);
  final Ref ref;

  Future<void> sync(Perfil p, {bool askExact = false}) async {
    try {
      await ref.read(treadmillReminderSchedulerProvider).schedule(avisosCintaDePerfil(p), askExact: askExact);
    } catch (e) {
      debugPrint('No se pudo programar el aviso de la cinta: $e');
    }
  }

  /// Al iniciar sesión, al abrir la app y al volver a primer plano (por si el
  /// usuario dio o sacó el permiso de alarmas exactas, o cambió el perfil en otro lado).
  Future<void> syncCurrentProfile() async {
    try {
      await sync(await ref.read(profileProvider.future));
    } catch (e) {
      debugPrint('Sin perfil para el aviso de la cinta: $e');
    }
  }

  /// Logout: no dejar avisos de otra sesión.
  Future<void> clear() async {
    try {
      await ref.read(treadmillReminderSchedulerProvider).schedule(const []);
    } catch (e) {
      debugPrint('No se pudo cancelar el aviso de la cinta: $e');
    }
  }
}

final treadmillRemindersProvider = Provider<TreadmillReminders>(TreadmillReminders.new);
