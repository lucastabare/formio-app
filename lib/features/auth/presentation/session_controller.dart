import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../domain/auth_repository.dart';

/// `mustChangePassword`: hay sesión pero con la contraseña temporal; la única
/// pantalla disponible es la de cambio de contraseña.
enum SessionStatus { unknown, authenticated, mustChangePassword, unauthenticated }

/// Estado global de la sesión. El router redirige según este valor.
class SessionController extends Notifier<SessionStatus> {
  @override
  SessionStatus build() {
    _restore();
    return SessionStatus.unknown;
  }

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  Future<void> _restore() async {
    if (!await _repo.hasSession()) {
      state = SessionStatus.unauthenticated;
      return;
    }
    state = await _repo.mustChangePassword() ? SessionStatus.mustChangePassword : SessionStatus.authenticated;
  }

  Future<void> login(String email, String password) async {
    final mustChange = await _repo.login(email: email, password: password);
    ref.read(sessionNoticeProvider.notifier).set(null);
    state = mustChange ? SessionStatus.mustChangePassword : SessionStatus.authenticated;
  }

  Future<void> changePassword(String current, String next) async {
    await _repo.changePassword(current: current, next: next);
    state = SessionStatus.authenticated;
  }

  Future<void> logout() async {
    await _repo.logout();
    state = SessionStatus.unauthenticated;
  }

  /// Llamado por el interceptor cuando el refresh token ya no sirve.
  void expire() => state = SessionStatus.unauthenticated;

  /// El interceptor vio 401 `USUARIO_DESACTIVADO` (ya borró los tokens).
  void deactivated() {
    ref.read(sessionNoticeProvider.notifier).set(kMensajeDesactivado);
    state = SessionStatus.unauthenticated;
  }

  /// El interceptor vio 403 `DEBE_CAMBIAR_PASSWORD` (le resetearon la contraseña).
  Future<void> requirePasswordChange() async {
    if (state != SessionStatus.authenticated) return;
    await _repo.markPasswordChangeRequired();
    state = SessionStatus.mustChangePassword;
  }
}

final sessionControllerProvider =
    NotifierProvider<SessionController, SessionStatus>(SessionController.new);

/// Aviso para mostrar en el login (p. ej. usuario desactivado).
class SessionNotice extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? message) => state = message;
}

final sessionNoticeProvider = NotifierProvider<SessionNotice, String?>(SessionNotice.new);
