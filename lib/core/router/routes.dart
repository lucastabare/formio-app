/// Rutas de la app. Las notificaciones locales usan estas mismas rutas como
/// payload para abrir la pantalla correspondiente.
abstract final class Routes {
  static const splash = '/splash';
  static const login = '/login';
  static const changePassword = '/cambiar-password';

  static const home = '/inicio';
  static const weight = '/peso';
  static const meals = '/comidas';
  static const gym = '/gym';
  static const account = '/cuenta';

  static const notifications = '/notificaciones';
  static const coach = '/coach';

  // Sub-rutas
  static const mealsAdd = '/comidas/agregar';
  static const gymSession = '/gym/sesion';
  static const gymHistory = '/gym/historial';
  static const gymExercise = '/gym/ejercicio'; // /gym/ejercicio/:id: detalle + progreso de carga
  static const treadmillSession = '/cinta/sesion';
  static const accountProfile = '/cuenta/datos';
  static const accountAchievements = '/cuenta/logros';
}
