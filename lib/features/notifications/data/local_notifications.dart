import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/router/routes.dart';
import '../../treadmill/domain/treadmill_reminder.dart';
import '../domain/reminders.dart';

/// Notificaciones locales de Android (canal "Recordatorios").
///
/// Además de mostrar los recordatorios del polling, programa el aviso de la
/// cinta con `zonedSchedule` para que llegue a horario aunque el worker de
/// 15 minutos (inexacto por diseño de WorkManager) se demore.
class LocalNotifications implements LocalNotifier, TreadmillReminderScheduler {
  LocalNotifications._();
  static final instance = LocalNotifications._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _smallIcon = 'ic_stat_formio';

  static const _channel = AndroidNotificationDetails(
    'formio_recordatorios',
    'Recordatorios',
    channelDescription: 'Peso de la mañana, gym, cinta y comidas',
    importance: Importance.high,
    priority: Priority.high,
    // Silueta blanca de la F (res/drawable-*/ic_stat_formio.png): Android tiñe el ícono chico.
    icon: _smallIcon,
    color: Color(0xFFDC2626),
    category: AndroidNotificationCategory.reminder,
  );

  /// [onTap] recibe la ruta (payload) de la notificación tocada con la app viva.
  Future<void> init({void Function(String route)? onTap}) async {
    if (_ready) return;
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@drawable/$_smallIcon')),
      onDidReceiveNotificationResponse: (r) {
        final p = r.payload;
        if (p != null && p.startsWith('/')) onTap?.call(p);
      },
    );
    _ready = true;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Ruta de la notificación que abrió la app (si la abrió una).
  Future<String?> launchRoute() async {
    final d = await _plugin.getNotificationAppLaunchDetails();
    final p = d?.didNotificationLaunchApp == true ? d?.notificationResponse?.payload : null;
    return p != null && p.startsWith('/') ? p : null;
  }

  /// Android 13+: pide el permiso una sola vez (primer inicio).
  Future<void> requestPermissionOnce({FlutterSecureStorage storage = const FlutterSecureStorage()}) async {
    const key = 'formio.permiso_notificaciones_pedido';
    if (await storage.read(key: key) != null) return;
    await _android?.requestNotificationsPermission();
    await storage.write(key: key, value: '1');
  }

  @override
  Future<void> show({required int id, required String title, required String body, required String payload}) async {
    if (!_ready) await init();
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      payload: payload,
      notificationDetails: const NotificationDetails(android: _channel),
    );
  }

  // ---------------------------------------------------------------------------
  // Aviso de la cinta (HoraDaily − 5 min, días de daily, hora de Córdoba)

  static const _exactAskedKey = 'formio.permiso_alarmas_exactas_pedido';
  static bool _tzReady = false;

  static tz.Location get _zona {
    if (!_tzReady) {
      tz_data.initializeTimeZones();
      _tzReady = true;
    }
    return tz.getLocation(avisoCintaZona);
  }

  @override
  Future<void> schedule(List<AvisoCinta> avisos, {bool askExact = false}) async {
    if (!_ready) await init();
    for (final id in avisoCintaIds) {
      await _plugin.cancel(id: id);
    }
    if (avisos.isEmpty) return;

    final mode = await _scheduleMode(askExact: askExact);
    final zona = _zona;
    final now = tz.TZDateTime.now(zona);
    for (final a in avisos) {
      await _plugin.zonedSchedule(
        id: a.notificationId,
        title: 'Cinta en la daily',
        body: 'En $avisoCintaAnticipacionMin minutos arranca la daily: subite a la cinta.',
        payload: Routes.treadmillSession,
        scheduledDate: proximoAvisoCinta(a, now),
        notificationDetails: const NotificationDetails(android: _channel),
        androidScheduleMode: mode,
        // Se repite cada semana en ese día y horario.
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    }
  }

  /// Exacta si hay permiso de alarmas exactas. En Android 14+ viene denegado:
  /// se pide (abre el ajuste del sistema) la primera vez, o de nuevo cuando el
  /// usuario cambia la daily; si lo niega, inexacta (puede llegar unos minutos tarde).
  Future<AndroidScheduleMode> _scheduleMode({required bool askExact}) async {
    final android = _android;
    if (android == null) return AndroidScheduleMode.inexactAllowWhileIdle;
    if (await android.canScheduleExactNotifications() ?? false) return AndroidScheduleMode.exactAllowWhileIdle;

    const storage = FlutterSecureStorage();
    final asked = await storage.read(key: _exactAskedKey) != null;
    if (!asked || askExact) {
      await storage.write(key: _exactAskedKey, value: '1');
      final granted = await android.requestExactAlarmsPermission() ?? false;
      if (granted || (await android.canScheduleExactNotifications() ?? false)) {
        return AndroidScheduleMode.exactAllowWhileIdle;
      }
    }
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }
}
