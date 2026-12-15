import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../router/routes.dart';
import '../theme/formio_tokens.dart';
import 'formio_app_bar.dart';

/// Esqueleto de las 5 secciones: AppBar con logo + campanita, bottom bar y el
/// botón flotante "Coach".
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  /// Ícono y color de cada sección: el tab activo va relleno y con el color de su pilar.
  static const _tabs = [
    (icon: FormioIcons.home, color: FormioColors.red, label: 'Inicio'),
    (icon: FormioIcons.weight, color: FormioColors.weight, label: 'Peso'),
    (icon: FormioIcons.meals, color: FormioColors.meals, label: 'Comidas'),
    (icon: FormioIcons.gym, color: FormioColors.training, label: 'Gym'),
    (icon: FormioIcons.account, color: FormioColors.textPrimary, label: 'Cuenta'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const FormioAppBar(),
      body: navigationShell,
      floatingActionButton: const CoachFab(),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: FormioColors.border))),
        child: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          destinations: [
            for (final t in _tabs)
              NavigationDestination(
                icon: FormioIcon(t.icon, color: FormioColors.textSecondary),
                selectedIcon: FormioIcon(t.icon, filled: true, color: t.color),
                label: t.label,
              ),
          ],
          onDestinationSelected: (i) => navigationShell.goBranch(i, initialLocation: i == navigationShell.currentIndex),
        ),
      ),
    );
  }
}

class CoachFab extends StatelessWidget {
  const CoachFab({super.key});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.extended(
      heroTag: 'coach-fab',
      onPressed: () => context.push(Routes.coach),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FormioRadii.xl),
        side: const BorderSide(color: FormioColors.redDeep),
      ),
      icon: const FormioIcon(FormioIcons.coach, filled: true, color: FormioColors.redHighlight),
      label: const Text('Coach', style: TextStyle(fontFamily: FormioFonts.display, fontWeight: FontWeight.w600)),
    );
  }
}
