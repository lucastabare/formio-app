import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';
import '../domain/weight.dart';

class WeightRepositoryImpl implements WeightRepository {
  WeightRepositoryImpl(this.api);
  final ApiClient api;

  @override
  Future<WeightOverview> overview({DateTime? desde, DateTime? hasta}) async {
    final data = await api.get('/api/pesos', query: {
      'desde': desde == null ? null : apiDate(desde),
      'hasta': hasta == null ? null : apiDate(hasta),
    });
    return WeightOverview.fromJson(asJson(data));
  }

  @override
  Future<ProgresoPeso> progress({DateTime? desde, DateTime? hasta}) async {
    final data = await api.get('/api/pesos/progreso', query: {
      'desde': desde == null ? null : apiDate(desde),
      'hasta': hasta == null ? null : apiDate(hasta),
    });
    return ProgresoPeso.fromJson(asJson(data));
  }

  @override
  Future<Pesaje> add({required double pesoKg, DateTime? fechaHora, String? nota}) async {
    final data = await api.post('/api/pesos', body: {
      'pesoKg': pesoKg,
      if (fechaHora != null) 'fechaHora': apiDateTime(fechaHora),
      if (nota != null && nota.isNotEmpty) 'nota': nota,
    });
    return Pesaje.fromJson(asJson(data));
  }

  @override
  Future<Pesaje> update(String id, {required double pesoKg, DateTime? fechaHora, String? nota}) async {
    final data = await api.put('/api/pesos/$id', body: {
      'pesoKg': pesoKg,
      if (fechaHora != null) 'fechaHora': apiDateTime(fechaHora),
      // Se manda siempre: la API reemplaza la nota (null la borra).
      'nota': (nota == null || nota.isEmpty) ? null : nota,
    });
    return Pesaje.fromJson(asJson(data));
  }

  @override
  Future<void> delete(String id) => api.delete('/api/pesos/$id');

  @override
  Future<List<Medicion>> measurements({DateTime? desde, DateTime? hasta}) async {
    final data = await api.get('/api/mediciones', query: {
      'desde': desde == null ? null : apiDate(desde),
      'hasta': hasta == null ? null : apiDate(hasta),
    });
    return asJsonList(data).map(Medicion.fromJson).toList()..sort((a, b) => b.fecha.compareTo(a.fecha));
  }

  @override
  Future<Medicion> addMeasurement({DateTime? fecha, required Map<Medida, double> valores, String? nota}) async {
    final data = await api.post('/api/mediciones', body: {
      if (fecha != null) 'fecha': apiDate(fecha),
      for (final e in valores.entries) e.key.field: e.value,
      if (nota != null && nota.isNotEmpty) 'nota': nota,
    });
    return Medicion.fromJson(asJson(data));
  }

  @override
  Future<void> deleteMeasurement(String id) => api.delete('/api/mediciones/$id');
}
