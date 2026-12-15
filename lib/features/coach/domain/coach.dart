import '../../../core/utils/json.dart';

class Conversacion {
  const Conversacion({required this.id, required this.titulo, this.fechaUltimoMensaje});
  final String id;
  final String titulo;
  final DateTime? fechaUltimoMensaje;

  factory Conversacion.fromJson(Json j) => Conversacion(
        id: '${j['id']}',
        titulo: asString(j['titulo']) ?? 'Conversación',
        fechaUltimoMensaje: asDateTime(j['fechaUltimoMensaje']),
      );
}

class MensajeCoach {
  const MensajeCoach({
    required this.id,
    required this.rol,
    required this.texto,
    this.fechaHora,
    this.pending = false,
    this.receta,
  });
  final String id;

  /// usuario · coach
  final String rol;
  final String texto;
  final DateTime? fechaHora;

  /// Enviado y esperando respuesta (solo local).
  final bool pending;

  /// Receta estructurada de la IA (`{ nombre, ingredientes, pasos, kcalAprox,
  /// proteinaAprox }`), si la API la reenvía. Hoy el contrato solo garantiza el texto.
  final Json? receta;

  bool get esUsuario => rol == 'usuario';

  factory MensajeCoach.fromJson(Json j) => MensajeCoach(
        id: '${j['id']}',
        rol: asString(j['rol']) ?? 'coach',
        texto: asString(j['texto']) ?? '',
        fechaHora: asDateTime(j['fechaHora']),
        receta: _receta(j['receta']),
      );
}

Json? _receta(dynamic v) => v is Map && v.isNotEmpty ? asJson(v) : null;

class RespuestaCoach {
  const RespuestaCoach({
    required this.conversacionId,
    required this.mensajeId,
    required this.respuesta,
    this.fechaHora,
    this.receta,
  });
  final String conversacionId;
  final String mensajeId;
  final String respuesta;
  final DateTime? fechaHora;

  /// Opcional: ver [MensajeCoach.receta].
  final Json? receta;

  factory RespuestaCoach.fromJson(Json j) => RespuestaCoach(
        conversacionId: '${j['conversacionId']}',
        mensajeId: '${j['mensajeId']}',
        respuesta: asString(j['respuesta']) ?? '',
        fechaHora: asDateTime(j['fechaHora']),
        receta: _receta(j['receta']),
      );
}

abstract interface class CoachRepository {
  Future<RespuestaCoach> send(String texto, {String? conversacionId});
  Future<List<Conversacion>> conversations();
  Future<(Conversacion, List<MensajeCoach>)> conversation(String id);
}
