import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/reminders.dart';

/// Notificaciones locales de Android (canal "Recordatorios").
class LocalNotifications implements LocalNotifier {
  LocalNotifications._();
  static final instance = LocalNotifications._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _channel = AndroidNotificationDetails(
    'formio_recordatorios',
    'Recordatorios',
    channelDescription: 'Peso de la mañana, gym y comidas',
    importance: Importance.high,
    priority: Priority.high,
    color: Color(0xFFDC2626),
    category: AndroidNotificationCategory.reminder,
  );

  /// [onTap] recibe la ruta (payload) de la notificación tocada con la app viva.
  Future<void> init({void Function(String route)? onTap}) async {
    if (_ready) return;
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
      onDidReceiveNotificationResponse: (r) {
        final p = r.payload;
        if (p != null && p.startsWith('/')) onTap?.call(p);
      },
    );
    _ready = true;
  }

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
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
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
}
