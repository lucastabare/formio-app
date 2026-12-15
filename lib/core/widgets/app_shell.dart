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

  static const _destinations = [
    NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Inicio'),
    NavigationDestination(
        icon: Icon(Icons.monitor_weight_outlined), selectedIcon: Icon(Icons.monitor_weight), label: 'Peso'),
    NavigationDestination(
        icon: Icon(Icons.restaurant_outlined), selectedIcon: Icon(Icons.restaurant_rounded), label: 'Comidas'),
    NavigationDestination(
        icon: Icon(Icons.fitness_center_outlined), selectedIcon: Icon(Icons.fitness_center_rounded), label: 'Gym'),
    NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person_rounded), label: 'Cuenta'),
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
          destinations: _destinations,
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
      icon: const Icon(Icons.auto_awesome, color: FormioColors.redHighlight),
      label: const Text('Coach', style: TextStyle(fontFamily: FormioFonts.display, fontWeight: FontWeight.w600)),
    );
  }
}
