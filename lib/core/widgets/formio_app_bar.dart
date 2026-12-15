import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../features/notifications/presentation/notifications_providers.dart';
import '../router/routes.dart';
import '../theme/formio_tokens.dart';
import 'formio_widgets.dart';

/// AppBar común: logo Formio (o título de la pantalla con el logo chico) y la
/// campanita con el badge de no leídas.
class FormioAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const FormioAppBar({super.key, this.title, this.showBell = true, this.bottom, this.actions = const []});

  /// Título de una pantalla secundaria. Si es null, se muestra el logo grande.
  final String? title;
  final bool showBell;
  final PreferredSizeWidget? bottom;
  final List<Widget> actions;

  @override
  Size get preferredSize => Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppBar(
      titleSpacing: Navigator.of(context).canPop() ? 0 : FormioSpace.lg,
      title: title == null
          ? const FormioLogo()
          : Row(
              children: [
                const FormioLogo(size: 16),
                const SizedBox(width: FormioSpace.sm),
                Container(width: 1, height: 16, color: FormioColors.border),
                const SizedBox(width: FormioSpace.sm),
                Flexible(child: Text(title!, overflow: TextOverflow.ellipsis)),
              ],
            ),
      actions: [
        ...actions,
        if (showBell) const NotificationBell(),
        const SizedBox(width: FormioSpace.xs),
      ],
      bottom: bottom,
      shape: const Border(bottom: BorderSide(color: FormioColors.border)),
    );
  }
}

class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    return IconButton(
      tooltip: 'Notificaciones',
      onPressed: () => context.push(Routes.notifications),
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text(unread > 99 ? '99+' : '$unread', style: FormioText.mono(size: 10, weight: FontWeight.w700)),
        child: const Icon(Symbols.notifications_rounded),
      ),
    );
  }
}
