import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../data/dashboard_repository_impl.dart';
import '../domain/dashboard.dart';

final dashboardRepositoryProvider =
    Provider<DashboardRepository>((ref) => DashboardRepositoryImpl(ref.watch(apiClientProvider)));

final dashboardProvider = FutureProvider<Dashboard>((ref) => ref.watch(dashboardRepositoryProvider).get());
