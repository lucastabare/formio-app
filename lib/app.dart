import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/session_controller.dart';
import 'features/dashboard/presentation/dashboard_providers.dart';
import 'features/notifications/presentation/notifications_providers.dart';
import 'features/treadmill/presentation/treadmill_providers.dart';

class FormioApp extends ConsumerStatefulWidget {
  const FormioApp({super.key});

  @override
  ConsumerState<FormioApp> createState() => _FormioAppState();
}

class _FormioAppState extends ConsumerState<FormioApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Al volver a primer plano: badge e inicio al día (el worker pudo haber
    // generado notificaciones, o pasó la medianoche).
    _lifecycle = AppLifecycleListener(onResume: () {
      if (ref.read(sessionControllerProvider) != SessionStatus.authenticated) return;
      ref.invalidate(unreadCountProvider);
      ref.invalidate(dashboardProvider);
      // Por si dio o sacó el permiso de alarmas exactas mientras tanto.
      ref.read(treadmillRemindersProvider).syncCurrentProfile();
    });
    // Aviso local de la cinta: programarlo con la sesión abierta, borrarlo al salir.
    ref.listenManual(sessionControllerProvider, (prev, next) {
      if (next == SessionStatus.authenticated) {
        ref.read(treadmillRemindersProvider).syncCurrentProfile();
      } else if (next == SessionStatus.unauthenticated && prev == SessionStatus.authenticated) {
        ref.read(treadmillRemindersProvider).clear();
      }
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'Formio',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.dark,
      routerConfig: router,
      locale: const Locale('es', 'AR'),
      supportedLocales: const [Locale('es', 'AR'), Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}
