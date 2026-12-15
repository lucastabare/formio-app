import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../data/notifications_repository_impl.dart';
import '../domain/notificacion.dart';

final notificationsRepositoryProvider =
    Provider<NotificationsRepository>((ref) => NotificationsRepositoryImpl(ref.watch(apiClientProvider)));

/// Badge de la campanita. Se refresca cada 2 minutos mientras la app está
/// abierta y cada vez que se invalida (al leer, al volver a primer plano).
final unreadCountProvider = FutureProvider<int>((ref) async {
  final timer = Timer(const Duration(minutes: 2), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(notificationsRepositoryProvider).unreadCount();
});

class NotificationsController extends AsyncNotifier<List<Notificacion>> {
  @override
  Future<List<Notificacion>> build() async {
    final page = await ref.watch(notificationsRepositoryProvider).list();
    return page.items;
  }

  Future<void> markRead(Notificacion n) async {
    if (n.leida) return;
    final current = state.value ?? const [];
    state = AsyncData([for (final x in current) x.id == n.id ? x.copyWith(leida: true) : x]);
    try {
      await ref.read(notificationsRepositoryProvider).markRead(n.id);
    } finally {
      ref.invalidate(unreadCountProvider);
    }
  }

  Future<void> markAllRead() async {
    final current = state.value ?? const [];
    state = AsyncData([for (final x in current) x.copyWith(leida: true)]);
    try {
      await ref.read(notificationsRepositoryProvider).markAllRead();
    } finally {
      ref.invalidate(unreadCountProvider);
    }
  }
}

final notificationsControllerProvider =
    AsyncNotifierProvider<NotificationsController, List<Notificacion>>(NotificationsController.new);
