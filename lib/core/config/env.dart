/// Configuración inyectada en build con `--dart-define`. Nada de esto vive en
/// archivos versionados.
///
///   flutter run --dart-define=API_URL=https://... --dart-define=FORMIO_API_KEY=...
abstract final class Env {
  static const apiUrl = String.fromEnvironment('API_URL');
  static const apiKey = String.fromEnvironment('FORMIO_API_KEY');

  static bool get isConfigured => apiUrl.isNotEmpty && apiKey.isNotEmpty;

  /// Base sin barra final, para concatenar rutas `/api/...`.
  static String get baseUrl =>
      apiUrl.endsWith('/') ? apiUrl.substring(0, apiUrl.length - 1) : apiUrl;
}
