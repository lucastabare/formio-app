import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';
import '../domain/notificacion.dart';

class NotificationsRepositoryImpl implements NotificationsRepository {
  NotificationsRepositoryImpl(this.api);
  final ApiClient api;

  @override
  Future<NotificacionesPage> list({bool soloNoLeidas = false, int pagina = 1, int tamanio = 30}) async {
    final data = asJson(await api.get('/api/notificaciones', query: {
      if (soloNoLeidas) 'soloNoLeidas': true,
      'pagina': pagina,
      'tamanio': tamanio,
    }));
    return NotificacionesPage(
      items: asJsonList(data['items']).map(Notificacion.fromJson).toList(),
      total: asInt(data['total']) ?? 0,
    );
  }

  @override
  Future<int> unreadCount() async =>
      asInt(asJson(await api.get('/api/notificaciones/no-leidas/cantidad'))['cantidad']) ?? 0;

  @override
  Future<void> markRead(String id) => api.post('/api/notificaciones/$id/leida');

  @override
  Future<int> markAllRead() async =>
      asInt(asJson(await api.post('/api/notificaciones/leer-todas'))['marcadas']) ?? 0;
}
