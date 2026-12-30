import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/formio_symbols.dart';

import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/formio_app_bar.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../domain/notificacion.dart';
import 'notifications_providers.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notificationsControllerProvider);
    final hasUnread = state.value?.any((n) => !n.leida) ?? false;
    return Scaffold(
      appBar: FormioAppBar(
        title: 'Notificaciones',
        showBell: false,
        actions: [
          // Ícono (no texto) para que el título no se corte en 320-360 dp.
          IconButton(
            key: const Key('notifications.markAll'),
            tooltip: 'Marcar todas como leídas',
            onPressed: hasUnread ? () => ref.read(notificationsControllerProvider.notifier).markAllRead() : null,
            icon: const Icon(Sym.doneAll),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(notificationsControllerProvider.future),
        child: state.when(
          loading: () => const AsyncStateView.loading(),
          error: (e, _) => ListView(children: [
            const SizedBox(height: 120),
            AsyncStateView.error(message: '$e', onRetry: () => ref.invalidate(notificationsControllerProvider)),
          ]),
          data: (items) => items.isEmpty
              ? ListView(children: const [
                  SizedBox(height: 120),
                  AsyncStateView.empty(message: 'No tenés notificaciones.', icon: Sym.notifications),
                ])
              : ListView.separated(
                  padding: const EdgeInsets.all(FormioSpace.lg),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: FormioSpace.sm),
                  itemBuilder: (_, i) => _NotificationTile(
                    n: items[i],
                    onTap: () => ref.read(notificationsControllerProvider.notifier).markRead(items[i]),
                  ),
                ),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.n, required this.onTap});
  final Notificacion n;
  final VoidCallback onTap;

  (IconData, Color) get _style => switch (n.tipo) {
        'logro' => (Sym.emojiEvents, FormioColors.meals),
        'recordatorio' => (Sym.alarm, FormioColors.redHighlight),
        _ => (Sym.info, FormioColors.textSecondary),
      };

  @override
  Widget build(BuildContext context) {
    final (icon, color) = _style;
    return FormioCard(
      onTap: onTap,
      accent: n.leida ? null : FormioColors.red,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: FormioColors.surface, borderRadius: BorderRadius.circular(FormioRadii.sm)),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: FormioSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  n.titulo,
                  style: TextStyle(
                    fontWeight: n.leida ? FontWeight.w500 : FontWeight.w700,
                    color: n.leida ? FormioColors.textSecondary : FormioColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(n.mensaje, style: const TextStyle(color: FormioColors.textSecondary, fontSize: 13)),
                if (n.fechaHora != null) ...[
                  const SizedBox(height: 6),
                  Text(Fmt.relative(n.fechaHora!), style: FormioText.mono(size: 11, color: FormioColors.textDisabled)),
                ],
              ],
            ),
          ),
          if (!n.leida)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: CircleAvatar(radius: 4, backgroundColor: FormioColors.red),
            ),
        ],
      ),
    );
  }
}
