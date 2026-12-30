import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:go_router/go_router.dart';

import '../router/routes.dart';
import '../theme/formio_tokens.dart';
import 'formio_app_bar.dart';

/// Esqueleto de las 5 secciones: AppBar con logo + campanita, bottom bar y el
/// botón flotante "Coach" (se esconde al scrollear hacia abajo y vuelve al subir).
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  static const tabs = [
    (icon: FormioIcons.home, label: 'Inicio'),
    (icon: FormioIcons.weight, label: 'Peso'),
    (icon: FormioIcons.meals, label: 'Comidas'),
    (icon: FormioIcons.gym, label: 'Gym'),
    (icon: FormioIcons.account, label: 'Cuenta'),
  ];

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _fabVisible = true;

  void _setFab(bool v) {
    if (v != _fabVisible) setState(() => _fabVisible = v);
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n is UserScrollNotification) {
      if (n.direction == ScrollDirection.reverse) _setFab(false);
      if (n.direction == ScrollDirection.forward) _setFab(true);
    } else if (n is ScrollUpdateNotification) {
      final d = n.scrollDelta ?? 0;
      if (n.metrics.pixels <= n.metrics.minScrollExtent) {
        _setFab(true);
      } else if (d > 2) {
        _setFab(false);
      } else if (d < -2) {
        _setFab(true);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.navigationShell;
    return Scaffold(
      appBar: const FormioAppBar(),
      body: NotificationListener<ScrollNotification>(onNotification: _onScroll, child: shell),
      floatingActionButton: CoachFab(visible: _fabVisible),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: FormioColors.border))),
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          destinations: [
            for (final t in AppShell.tabs)
              NavigationDestination(
                // Inactivo: contorno gris; activo: relleno claro sobre el indicador rojo oscuro.
                icon: FormioIcon(t.icon, color: FormioColors.textSecondary),
                selectedIcon: FormioIcon(t.icon, filled: true, color: FormioColors.textPrimary),
                label: t.label,
                tooltip: t.label,
              ),
          ],
          onDestinationSelected: (i) {
            _setFab(true);
            shell.goBranch(i, initialLocation: i == shell.currentIndex);
          },
        ),
      ),
    );
  }
}

/// FAB circular de 48 dp, solo ícono, abajo a la derecha sobre la bottom bar.
class CoachFab extends StatelessWidget {
  const CoachFab({super.key, this.visible = true});
  final bool visible;

  @override
  Widget build(BuildContext context) {
    return AnimatedSlide(
      offset: visible ? Offset.zero : const Offset(0, 2),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 150),
        child: IgnorePointer(
          ignoring: !visible,
          child: FloatingActionButton.small(
            key: const Key('coach.fab'),
            heroTag: 'coach-fab',
            tooltip: 'Coach',
            onPressed: () => context.push(Routes.coach),
            shape: const CircleBorder(side: BorderSide(color: FormioColors.redDeep)),
            child: const FormioIcon(FormioIcons.coach, filled: true, color: FormioColors.redHighlight, size: 22),
          ),
        ),
      ),
    );
  }
}
