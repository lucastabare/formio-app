import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/invalidation.dart';
import '../../../core/providers.dart';
import '../data/account_repository_impl.dart';
import '../domain/account.dart';

final accountRepositoryProvider =
    Provider<AccountRepository>((ref) => AccountRepositoryImpl(ref.watch(apiClientProvider)));

final profileProvider = FutureProvider<Perfil>((ref) => ref.watch(accountRepositoryProvider).profile());

final excludedFoodsProvider =
    FutureProvider<List<AlimentoNoConsumido>>((ref) => ref.watch(accountRepositoryProvider).excludedFoods());

final achievementsProvider = FutureProvider<List<Logro>>((ref) => ref.watch(accountRepositoryProvider).achievements());

/// Ejercicio elegido para el gráfico de cargas en Cuenta.
class SelectedLoadExercise extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? id) => state = id;
}

final selectedLoadExerciseProvider = NotifierProvider<SelectedLoadExercise, String?>(SelectedLoadExercise.new);

class AccountActions {
  AccountActions(this.ref);
  final Ref ref;

  Future<Perfil> saveProfile(Perfil p) async {
    final saved = await ref.read(accountRepositoryProvider).updateProfile(p);
    Invalidate.profile(ref);
    return saved;
  }

  Future<void> saveExcludedFoods(List<AlimentoNoConsumido> items) async {
    await ref.read(accountRepositoryProvider).updateExcludedFoods(items);
    ref.invalidate(excludedFoodsProvider);
  }
}

final accountActionsProvider = Provider<AccountActions>(AccountActions.new);
