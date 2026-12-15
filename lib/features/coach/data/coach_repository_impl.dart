import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';
import '../domain/coach.dart';

class CoachRepositoryImpl implements CoachRepository {
  CoachRepositoryImpl(this.api);
  final ApiClient api;

  @override
  Future<RespuestaCoach> send(String texto, {String? conversacionId}) async => RespuestaCoach.fromJson(asJson(
        await api.post('/api/coach/mensaje', body: {'conversacionId': ?conversacionId, 'texto': texto}),
      ));

  @override
  Future<List<Conversacion>> conversations() async {
    final list = asJsonList(await api.get('/api/coach/conversaciones')).map(Conversacion.fromJson).toList();
    list.sort((a, b) => (b.fechaUltimoMensaje ?? DateTime(0)).compareTo(a.fechaUltimoMensaje ?? DateTime(0)));
    return list;
  }

  @override
  Future<(Conversacion, List<MensajeCoach>)> conversation(String id) async {
    final j = asJson(await api.get('/api/coach/conversaciones/$id'));
    // Se respeta el orden de la API (pregunta y respuesta pueden compartir hora).
    final msgs = asJsonList(j['mensajes']).map(MensajeCoach.fromJson).toList();
    return (Conversacion.fromJson(j), msgs);
  }
}
