import '../../../core/utils/json.dart';

class Notificacion {
  const Notificacion({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.mensaje,
    required this.fechaHora,
    required this.leida,
  });

  final String id;

  /// recordatorio · logro · sistema
  final String tipo;
  final String titulo;
  final String mensaje;
  final DateTime? fechaHora;
  final bool leida;

  Notificacion copyWith({bool? leida}) => Notificacion(
        id: id,
        tipo: tipo,
        titulo: titulo,
        mensaje: mensaje,
        fechaHora: fechaHora,
        leida: leida ?? this.leida,
      );

  factory Notificacion.fromJson(Json j) => Notificacion(
        id: '${j['id']}',
        tipo: asString(j['tipo']) ?? 'sistema',
        titulo: asString(j['titulo']) ?? '',
        mensaje: asString(j['mensaje']) ?? '',
        fechaHora: asDateTime(j['fechaHora']),
        leida: asBool(j['leida']),
      );
}

class NotificacionesPage {
  const NotificacionesPage({required this.items, required this.total});
  final List<Notificacion> items;
  final int total;
}

abstract interface class NotificationsRepository {
  Future<NotificacionesPage> list({bool soloNoLeidas = false, int pagina = 1, int tamanio = 30});
  Future<int> unreadCount();
  Future<void> markRead(String id);
  Future<int> markAllRead();
}
