import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/invalidation.dart';
import '../../../core/providers.dart';
import '../data/account_repository_impl.dart';
import '../../treadmill/domain/treadmill_reminder.dart';
import '../../treadmill/presentation/treadmill_providers.dart';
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
    final before = ref.read(profileProvider).value;
    final saved = await ref.read(accountRepositoryProvider).updateProfile(p);
    Invalidate.profile(ref);
    // Cambió el horario, los días o la cinta de la daily: reprogramar el aviso
    // local. Sin esperar: pedir el permiso de alarmas exactas abre un ajuste
    // del sistema y no debe trabar el botón "Guardar".
    final avisos = avisosCintaDePerfil(saved);
    if (before == null || !listEquals(avisosCintaDePerfil(before), avisos)) {
      unawaited(ref.read(treadmillRemindersProvider).sync(saved, askExact: avisos.isNotEmpty));
    }
    return saved;
  }

  /// [pesoKg] null = volver a tomar el primer pesaje.
  Future<Perfil> setInitialWeight({double? pesoKg, DateTime? fecha}) async {
    final saved = await ref.read(accountRepositoryProvider).setInitialWeight(pesoKg: pesoKg, fecha: fecha);
    Invalidate.profile(ref);
    return saved;
  }

  Future<void> saveExcludedFoods(List<AlimentoNoConsumido> items) async {
    await ref.read(accountRepositoryProvider).updateExcludedFoods(items);
    ref.invalidate(excludedFoodsProvider);
  }
}

final accountActionsProvider = Provider<AccountActions>(AccountActions.new);
