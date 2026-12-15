import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';
import '../domain/dashboard.dart';

class DashboardRepositoryImpl implements DashboardRepository {
  DashboardRepositoryImpl(this.api);
  final ApiClient api;

  @override
  Future<Dashboard> get() async => Dashboard.fromJson(asJson(await api.get('/api/dashboard')));
}
