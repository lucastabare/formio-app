import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../../../core/config/env.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/dio_factory.dart';
import '../../../core/storage/token_storage.dart';
import 'local_notifications.dart';
import 'reminder_sync.dart';

const reminderTaskUniqueName = 'formio-recordatorios';
const reminderTaskName = 'formio.recordatorios.pendientes';

/// Punto de entrada del isolate de WorkManager.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, _) async {
    WidgetsFlutterBinding.ensureInitialized();
    if (!Env.isConfigured) return true;
    final storage = TokenStorage();
    if (await storage.read() == null) return true; // sin sesión: nada que hacer
    try {
      final sync = ReminderSync(
        api: ApiClient(createAuthedDio(storage: storage)),
        notifier: LocalNotifications.instance,
        shown: SecureShownRemindersStore(),
      );
      await sync.run();
      return true;
    } catch (_) {
      return false; // WorkManager reintenta con backoff
    }
  });
}

/// Registra la tarea periódica (cada 15 min, con red). Idempotente.
Future<void> registerReminderWorker() async {
  await Workmanager().initialize(callbackDispatcher);
  await Workmanager().registerPeriodicTask(
    reminderTaskUniqueName,
    reminderTaskName,
    frequency: const Duration(minutes: 15),
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
  );
}
