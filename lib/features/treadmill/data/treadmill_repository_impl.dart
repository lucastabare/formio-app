import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';
import '../domain/treadmill.dart';

class TreadmillRepositoryImpl implements TreadmillRepository {
  TreadmillRepositoryImpl(this.api);
  final ApiClient api;

  @override
  Future<CintaHoy> today() async => CintaHoy.fromJson(asJson(await api.get('/api/cinta/hoy')));

  @override
  Future<SesionCinta> save(NuevaSesionCinta s) async =>
      SesionCinta.fromJson(asJson(await api.post('/api/cinta/sesiones', body: s.toJson())));

  @override
  Future<HistorialCinta> history({DateTime? desde, DateTime? hasta}) async =>
      HistorialCinta.fromJson(asJson(await api.get('/api/cinta/historial', query: {
        'desde': desde == null ? null : apiDate(desde),
        'hasta': hasta == null ? null : apiDate(hasta),
      })));
}
