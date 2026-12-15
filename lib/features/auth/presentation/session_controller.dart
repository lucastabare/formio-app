import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../domain/auth_repository.dart';

enum SessionStatus { unknown, authenticated, unauthenticated }

/// Estado global de la sesión. El router redirige según este valor.
class SessionController extends Notifier<SessionStatus> {
  @override
  SessionStatus build() {
    _restore();
    return SessionStatus.unknown;
  }

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  Future<void> _restore() async {
    final has = await _repo.hasSession();
    state = has ? SessionStatus.authenticated : SessionStatus.unauthenticated;
  }

  Future<void> login(String email, String password) async {
    await _repo.login(email: email, password: password);
    state = SessionStatus.authenticated;
  }

  Future<void> logout() async {
    await _repo.logout();
    state = SessionStatus.unauthenticated;
  }

  /// Llamado por el interceptor cuando el refresh token ya no sirve.
  void expire() => state = SessionStatus.unauthenticated;
}

final sessionControllerProvider =
    NotifierProvider<SessionController, SessionStatus>(SessionController.new);
