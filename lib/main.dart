import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'app.dart';
import 'core/providers.dart';
import 'core/router/app_router.dart';
import 'core/theme/formio_tokens.dart';
import 'features/auth/presentation/session_controller.dart';
import 'features/notifications/data/background_worker.dart';
import 'features/notifications/data/local_notifications.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'es_AR';
  await initializeDateFormatting('es_AR');
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: FormioColors.background,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: FormioColors.card,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  final container = ProviderContainer(overrides: [
    sessionExpiredCallbackProvider.overrideWith(
      (ref) => () => ref.read(sessionControllerProvider.notifier).expire(),
    ),
    sessionDeactivatedCallbackProvider.overrideWith(
      (ref) => () => ref.read(sessionControllerProvider.notifier).deactivated(),
    ),
    passwordChangeRequiredCallbackProvider.overrideWith(
      (ref) => () => ref.read(sessionControllerProvider.notifier).requirePasswordChange(),
    ),
  ]);

  // Notificaciones: tocar una abre su pantalla (con la app viva o cerrada).
  final notifications = LocalNotifications.instance;
  await notifications.init(onTap: (route) => openDeepLink(container, route));
  final launchRoute = await notifications.launchRoute();
  if (launchRoute != null) container.read(pendingDeepLinkProvider.notifier).set(launchRoute);

  runApp(UncontrolledProviderScope(container: container, child: const FormioApp()));

  // Primer inicio: permiso de notificaciones (Android 13+) y worker periódico.
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    try {
      await notifications.requestPermissionOnce();
      await registerReminderWorker();
    } catch (e) {
      debugPrint('No se pudo configurar recordatorios: $e');
    }
  });
}
