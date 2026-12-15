import '../../../core/utils/json.dart';
import 'receta.dart';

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

  /// Receta que propuso el coach (solo en mensajes del coach, y no siempre).
  final Receta? receta;

  bool get esUsuario => rol == 'usuario';

  factory MensajeCoach.fromJson(Json j) => MensajeCoach(
        id: '${j['id']}',
        rol: asString(j['rol']) ?? 'coach',
        texto: asString(j['texto']) ?? '',
        fechaHora: asDateTime(j['fechaHora']),
        receta: Receta.tryParse(j['receta']),
      );
}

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

  /// Receta propuesta, o null.
  final Receta? receta;

  factory RespuestaCoach.fromJson(Json j) => RespuestaCoach(
        conversacionId: '${j['conversacionId']}',
        mensajeId: '${j['mensajeId']}',
        respuesta: asString(j['respuesta']) ?? '',
        fechaHora: asDateTime(j['fechaHora']),
        receta: Receta.tryParse(j['receta']),
      );
}

abstract interface class CoachRepository {
  Future<RespuestaCoach> send(String texto, {String? conversacionId});
  Future<List<Conversacion>> conversations();
  Future<(Conversacion, List<MensajeCoach>)> conversation(String id);
}
