import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';
import '../domain/reminders.dart';

/// Tipos que no se muestran desde el polling porque los programa la app.
/// `cintaSeguimiento` sí se muestra: depende de si ya caminaste.
const soloAvisoLocal = {'cinta'};

/// Lo que corre WorkManager cada 15 minutos: trae los recordatorios
/// pendientes, muestra los que no se mostraron y los marca entregados.
class ReminderSync {
  ReminderSync({required this.api, required this.notifier, required this.shown});

  final ApiClient api;
  final LocalNotifier notifier;
  final ShownRemindersStore shown;

  /// Devuelve cuántas notificaciones mostró.
  Future<int> run() async {
    final pending = asJsonList(await api.get('/api/recordatorios/pendientes')).map(RecordatorioPendiente.fromJson);
    final already = await shown.read();
    var count = 0;
    for (final r in pending) {
      // El aviso `cinta` lo programa la app con zonedSchedule (llega a
      // horario); mostrarlo también acá lo duplicaría. Se marca entregado igual.
      if (!already.contains(r.id) && !soloAvisoLocal.contains(r.tipo)) {
        await notifier.show(
          id: notificationIdFor(r.id),
          title: r.titulo,
          body: r.mensaje,
          payload: r.route,
        );
        await shown.add(r.id);
        count++;
      }
      try {
        await api.post('/api/recordatorios/${r.id}/entregado');
      } catch (_) {
        // Se reintenta en la próxima corrida; el store evita duplicarla.
      }
    }
    return count;
  }
}

/// Store en almacenamiento seguro (accesible desde el isolate de WorkManager).
class SecureShownRemindersStore implements ShownRemindersStore {
  SecureShownRemindersStore([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _storage;
  static const _key = 'formio.recordatorios_mostrados';
  static const _max = 100;

  @override
  Future<Set<String>> read() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) return {};
    try {
      return (jsonDecode(raw) as List).map((e) => '$e').toSet();
    } catch (_) {
      return {};
    }
  }

  @override
  Future<void> add(String id) async {
    final list = (await read()).toList()..add(id);
    final trimmed = list.length > _max ? list.sublist(list.length - _max) : list;
    await _storage.write(key: _key, value: jsonEncode(trimmed));
  }
}
