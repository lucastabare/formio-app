import '../../../core/router/routes.dart';
import '../../../core/utils/json.dart';

/// `GET /api/recordatorios/pendientes`: recordatorios `notificado` de hoy que
/// la app todavía no mostró.
class RecordatorioPendiente {
  const RecordatorioPendiente({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.mensaje,
    this.fechaHoraProgramada,
  });

  final String id;

  /// peso · gym · comidas · cinta · cintaSeguimiento
  final String tipo;
  final String titulo;
  final String mensaje;
  final DateTime? fechaHoraProgramada;

  /// Pantalla que abre la notificación al tocarla.
  String get route => routeForReminder(tipo);

  factory RecordatorioPendiente.fromJson(Json j) => RecordatorioPendiente(
        id: '${j['id']}',
        tipo: asString(j['tipo']) ?? '',
        titulo: asString(j['titulo']) ?? 'Formio',
        mensaje: asString(j['mensaje']) ?? '',
        fechaHoraProgramada: asDateTime(j['fechaHoraProgramada']),
      );
}

String routeForReminder(String tipo) => switch (tipo) {
      'peso' => Routes.weight,
      'gym' => Routes.gym,
      'comidas' => Routes.meals,
      // Aviso de la daily (programado localmente) y seguimiento: directo a la sesión de cinta.
      'cinta' || 'cintaSeguimiento' => Routes.treadmillSession,
      _ => Routes.notifications,
    };

/// Id entero estable (FNV-1a 31 bits) para la notificación local.
int notificationIdFor(String reminderId) {
  var h = 0x811c9dc5;
  for (final c in reminderId.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h & 0x7fffffff;
}

/// Muestra una notificación local.
abstract interface class LocalNotifier {
  Future<void> show({required int id, required String title, required String body, required String payload});
}

/// Ids ya mostrados (por si falló el `entregado` y la API los vuelve a dar).
abstract interface class ShownRemindersStore {
  Future<Set<String>> read();
  Future<void> add(String id);
}
