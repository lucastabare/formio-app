import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers.dart';
import '../data/coach_repository_impl.dart';
import '../domain/coach.dart';

final coachRepositoryProvider = Provider<CoachRepository>((ref) => CoachRepositoryImpl(ref.watch(apiClientProvider)));

final conversationsProvider =
    FutureProvider.autoDispose<List<Conversacion>>((ref) => ref.watch(coachRepositoryProvider).conversations());

class CoachState {
  const CoachState({this.conversacionId, this.titulo, this.mensajes = const [], this.sending = false, this.error});
  final String? conversacionId;
  final String? titulo;
  final List<MensajeCoach> mensajes;
  final bool sending;

  /// Último error al enviar (ej. IA no disponible). La pregunta no se guardó.
  final String? error;

  CoachState copyWith({
    String? conversacionId,
    String? titulo,
    List<MensajeCoach>? mensajes,
    bool? sending,
    String? error,
    bool clearError = false,
  }) =>
      CoachState(
        conversacionId: conversacionId ?? this.conversacionId,
        titulo: titulo ?? this.titulo,
        mensajes: mensajes ?? this.mensajes,
        sending: sending ?? this.sending,
        error: clearError ? null : (error ?? this.error),
      );
}

/// Chat con el coach. Al abrir retoma la conversación más reciente.
class CoachController extends AsyncNotifier<CoachState> {
  CoachRepository get _repo => ref.read(coachRepositoryProvider);

  @override
  Future<CoachState> build() async {
    final convs = await ref.read(coachRepositoryProvider).conversations();
    if (convs.isEmpty) return const CoachState();
    return _load(convs.first.id);
  }

  Future<CoachState> _load(String id) async {
    final (c, msgs) = await _repo.conversation(id);
    return CoachState(conversacionId: c.id, titulo: c.titulo, mensajes: msgs);
  }

  Future<void> open(String id) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _load(id));
  }

  void newConversation() => state = const AsyncData(CoachState());

  /// Envía [texto]. Devuelve false si falló (el texto vuelve al input).
  Future<bool> send(String texto) async {
    final t = texto.trim();
    final current = state.value ?? const CoachState();
    if (t.isEmpty || current.sending) return false;
    final local = MensajeCoach(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}',
      rol: 'usuario',
      texto: t,
      fechaHora: DateTime.now(),
      pending: true,
    );
    state = AsyncData(current.copyWith(mensajes: [...current.mensajes, local], sending: true, clearError: true));
    try {
      final r = await _repo.send(t, conversacionId: current.conversacionId);
      final s = state.value!;
      state = AsyncData(s.copyWith(
        conversacionId: r.conversacionId,
        sending: false,
        mensajes: [
          for (final m in s.mensajes)
            m.id == local.id ? MensajeCoach(id: m.id, rol: m.rol, texto: m.texto, fechaHora: m.fechaHora) : m,
          MensajeCoach(
            id: r.mensajeId,
            rol: 'coach',
            texto: r.respuesta,
            fechaHora: r.fechaHora ?? DateTime.now(),
            receta: r.receta,
          ),
        ],
      ));
      ref.invalidate(conversationsProvider);
      return true;
    } on ApiException catch (e) {
      final s = state.value!;
      state = AsyncData(s.copyWith(
        sending: false,
        mensajes: s.mensajes.where((m) => m.id != local.id).toList(),
        error: coachErrorMessage(e),
      ));
      return false;
    }
  }
}

/// Mensaje del límite diario de mensajes (429 `LIMITE_COACH`).
const kMensajeLimiteCoach = 'Llegaste al límite de mensajes de hoy. Mañana seguimos.';

String coachErrorMessage(ApiException e) {
  if (e.code == 'LIMITE_COACH') return kMensajeLimiteCoach;
  if (e.isAiUnavailable || e.statusCode == 503) return 'El coach no está disponible ahora. Probá en un rato.';
  return e.userMessage;
}

final coachControllerProvider = AsyncNotifierProvider<CoachController, CoachState>(CoachController.new);
