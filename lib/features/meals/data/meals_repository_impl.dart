import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';
import '../domain/meals.dart';

class MealsRepositoryImpl implements MealsRepository {
  MealsRepositoryImpl(this.api);
  final ApiClient api;

  @override
  Future<HistorialCalorias> caloriesHistory({DateTime? desde, DateTime? hasta}) async =>
      HistorialCalorias.fromJson(asJson(await api.get('/api/comidas/historial', query: {
        'desde': desde == null ? null : apiDate(desde),
        'hasta': hasta == null ? null : apiDate(hasta),
      })));

  @override
  Future<List<Comida>> day(DateTime fecha) async {
    final data = await api.get('/api/comidas', query: {'fecha': apiDate(fecha)});
    final list = asJsonList(data).map(Comida.fromJson).toList();
    list.sort((a, b) {
      final t = a.tipo.index.compareTo(b.tipo.index);
      return t != 0 ? t : (a.hora ?? '').compareTo(b.hora ?? '');
    });
    return list;
  }

  @override
  Future<ResumenDia> summary(DateTime fecha) async =>
      ResumenDia.fromJson(asJson(await api.get('/api/comidas/resumen', query: {'fecha': apiDate(fecha)})));

  @override
  Future<List<Alimento>> searchFoods(String query, {int limite = 30}) async {
    final data = await api.get('/api/alimentos', query: {'buscar': query, 'limite': limite});
    return asJsonList(data).map(Alimento.fromJson).toList();
  }

  @override
  Future<Comida> create({
    required DateTime fecha,
    required TipoComida tipo,
    String? hora,
    String? nota,
    required List<ItemDraft> items,
  }) async {
    final data = await api.post('/api/comidas', body: {
      'fecha': apiDate(fecha),
      'tipo': tipo.api,
      'hora': ?hora,
      if (nota != null && nota.isNotEmpty) 'nota': nota,
      'items': [for (final i in items) i.toJson()],
    });
    return Comida.fromJson(asJson(data));
  }

  @override
  Future<Comida> addItem(String comidaId, ItemDraft item) async =>
      Comida.fromJson(asJson(await api.post('/api/comidas/$comidaId/items', body: item.toJson())));

  @override
  Future<Comida> removeItem(String comidaId, String itemId) async =>
      Comida.fromJson(asJson(await api.delete('/api/comidas/$comidaId/items/$itemId')));

  @override
  Future<void> delete(String comidaId) => api.delete('/api/comidas/$comidaId');

  @override
  Future<Estimacion> estimate(String texto) async =>
      Estimacion.fromJson(asJson(await api.post('/api/comidas/estimar', body: {'texto': texto})));
}
