import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';
import '../domain/account.dart';

class AccountRepositoryImpl implements AccountRepository {
  AccountRepositoryImpl(this.api);
  final ApiClient api;

  @override
  Future<Perfil> profile() async => Perfil.fromJson(asJson(await api.get('/api/perfil')));

  @override
  Future<Perfil> updateProfile(Perfil p) async => Perfil.fromJson(asJson(await api.put('/api/perfil', body: p.toUpdateJson())));

  @override
  Future<Perfil> setInitialWeight({double? pesoKg, DateTime? fecha}) async =>
      Perfil.fromJson(asJson(await api.put('/api/perfil/peso-inicial', body: {
        'pesoKg': pesoKg,
        if (pesoKg != null && fecha != null) 'fecha': apiDate(fecha),
      })));

  @override
  Future<List<AlimentoNoConsumido>> excludedFoods() async =>
      asJsonList(await api.get('/api/perfil/alimentos-no-consumidos')).map(AlimentoNoConsumido.fromJson).toList();

  @override
  Future<List<AlimentoNoConsumido>> updateExcludedFoods(List<AlimentoNoConsumido> items) async =>
      asJsonList(await api.put('/api/perfil/alimentos-no-consumidos', body: {
        'items': [for (final i in items) i.toJson()],
      })).map(AlimentoNoConsumido.fromJson).toList();

  @override
  Future<List<Logro>> achievements() async {
    final list = asJsonList(await api.get('/api/logros')).map(Logro.fromJson).toList();
    list.sort((a, b) => (b.fecha ?? DateTime(0)).compareTo(a.fecha ?? DateTime(0)));
    return list;
  }
}
