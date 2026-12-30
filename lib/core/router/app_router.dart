import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/account/presentation/account_screen.dart';
import '../../features/account/presentation/profile_edit_screen.dart';
import '../../features/auth/presentation/change_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/session_controller.dart';
import '../../features/coach/presentation/coach_screen.dart';
import '../../features/dashboard/presentation/home_screen.dart';
import '../../features/gym/presentation/gym_screen.dart';
import '../../features/gym/domain/gym.dart';
import '../../features/gym/presentation/history_screens.dart';
import '../../features/gym/presentation/session_screen.dart';
import '../../features/meals/domain/meals.dart';
import '../../features/meals/presentation/add_meal_screen.dart';
import '../../features/meals/presentation/meals_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/weight/presentation/weight_screen.dart';
import '../widgets/app_shell.dart';
import '../widgets/formio_widgets.dart';
import '../utils/json.dart';
import 'routes.dart';
import '../../features/treadmill/presentation/treadmill_session_screen.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Ruta pedida desde una notificación antes de que la sesión esté lista.
class PendingDeepLink extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? route) => state = route;
}

final pendingDeepLinkProvider = NotifierProvider<PendingDeepLink, String?>(PendingDeepLink.new);

/// Abre [route] ahora si hay sesión, o apenas se restaure.
void openDeepLink(ProviderContainer container, String route) {
  final status = container.read(sessionControllerProvider);
  if (status == SessionStatus.authenticated) {
    container.read(routerProvider).go(route);
  } else {
    container.read(pendingDeepLinkProvider.notifier).set(route);
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<SessionStatus>(ref.read(sessionControllerProvider));
  ref.listen(sessionControllerProvider, (_, next) => refresh.value = next);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: Routes.home,
    refreshListenable: refresh,
    redirect: (context, state) {
      final status = refresh.value;
      final loc = state.matchedLocation;
      if (status == SessionStatus.unknown) return loc == Routes.splash ? null : Routes.splash;
      if (status == SessionStatus.unauthenticated) return loc == Routes.login ? null : Routes.login;
      // Contraseña temporal: no se puede usar la app hasta cambiarla.
      if (status == SessionStatus.mustChangePassword) return loc == Routes.changePassword ? null : Routes.changePassword;
      if (loc == Routes.login || loc == Routes.splash || loc == Routes.changePassword) {
        final pending = ref.read(pendingDeepLinkProvider);
        if (pending != null) {
          Future.microtask(() => ref.read(pendingDeepLinkProvider.notifier).set(null));
          return pending;
        }
        return Routes.home;
      }
      return null;
    },
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const _SplashScreen()),
      GoRoute(path: Routes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(path: Routes.changePassword, builder: (_, _) => const ChangePasswordScreen()),
      ...rootRoutes,
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: homeRoutes),
          StatefulShellBranch(routes: weightRoutes),
          StatefulShellBranch(routes: mealsRoutes),
          StatefulShellBranch(routes: gymRoutes),
          StatefulShellBranch(routes: accountRoutes),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();
  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: FormioLogo(size: 44)));
}

// --- Rutas por feature -------------------------------------------------------

/// Pantallas que se abren por encima del shell (sin bottom bar).
final rootRoutes = <RouteBase>[
  GoRoute(path: Routes.notifications, builder: (_, _) => const NotificationsScreen()),
  GoRoute(path: Routes.coach, builder: (_, _) => const CoachScreen()),
  GoRoute(
    path: Routes.gymSession,
    builder: (_, state) => SessionScreen(autoStart: state.uri.queryParameters['start'] == '1'),
  ),
  GoRoute(path: Routes.treadmillSession, builder: (_, _) => const TreadmillSessionScreen()),
  GoRoute(path: Routes.accountProfile, builder: (_, _) => const ProfileEditScreen()),
  GoRoute(path: Routes.accountAchievements, builder: (_, _) => const AchievementsScreen()),
  GoRoute(path: Routes.gymHistory, builder: (_, _) => const GymHistoryScreen()),
  GoRoute(
    path: '${Routes.gymExercise}/:id',
    builder: (_, state) => ExerciseDetailScreen(
      ejercicioId: state.pathParameters['id']!,
      nombre: state.uri.queryParameters['nombre'],
      prescripcion: state.extra is EjercicioPrescrito ? state.extra! as EjercicioPrescrito : null,
    ),
  ),
  GoRoute(
    path: Routes.mealsAdd,
    builder: (_, state) {
      final q = state.uri.queryParameters;
      final extra = state.extra;
      return AddMealScreen(
        fecha: asDate(q['fecha']) ?? dateOnly(DateTime.now()),
        comidaId: q['comidaId'],
        tipo: q['tipo'] == null ? null : TipoComida.parse(q['tipo']),
        initialItems: extra is List<ItemDraft> ? extra : const [],
        initialText: q['texto'],
      );
    },
  ),
];

final homeRoutes = <RouteBase>[GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen())];
final weightRoutes = <RouteBase>[
  GoRoute(
    path: Routes.weight,
    builder: (_, state) => WeightScreen(initialTab: state.uri.queryParameters['tab'] == 'mediciones' ? 1 : 0),
  ),
];
final mealsRoutes = <RouteBase>[
  GoRoute(
    path: Routes.meals,
    builder: (_, state) => MealsScreen(initialTab: state.uri.queryParameters['tab'] == 'historial' ? 1 : 0),
  ),
];
final gymRoutes = <RouteBase>[
  GoRoute(
    path: Routes.gym,
    builder: (_, state) => GymScreen(initialTab: state.uri.queryParameters['tab'] == 'cinta' ? 1 : 0),
  ),
];
final accountRoutes = <RouteBase>[GoRoute(path: Routes.account, builder: (_, _) => const AccountScreen())];
