import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/formio_app_bar.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../domain/gym.dart';
import 'active_session_controller.dart';
import 'exercise_animation.dart';
import 'gym_providers.dart';

/// Sesión activa: cada ejercicio con su animación, instrucciones, series
/// (peso y reps o duración) y temporizador de descanso.
class SessionScreen extends ConsumerStatefulWidget {
  const SessionScreen({super.key, this.autoStart = false});

  /// Desde "Empezar" de Inicio: inicia la sesión apenas carga la rutina.
  final bool autoStart;

  @override
  ConsumerState<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends ConsumerState<SessionScreen> {
  final _pages = PageController();
  bool _autoStarted = false;
  bool _busy = false;
  DateTime? _restEnd;
  int _restTotal = 0;
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _snack(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  Future<void> _guard(Future<void> Function() f) async {
    setState(() => _busy = true);
    try {
      await f();
    } on ApiException catch (e) {
      _snack(switch (e.code) {
        'SIN_RUTINA_HOY' => 'Hoy no hay rutina programada.',
        'SESION_EN_CURSO' => 'Ya hay una sesión en curso.',
        'SESION_SIN_SERIES' => 'Cargá al menos una serie antes de finalizar.',
        _ => e.userMessage,
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _startRest(int seconds) {
    if (seconds <= 0) return;
    setState(() {
      _restTotal = seconds;
      _restEnd = DateTime.now().add(Duration(seconds: seconds));
    });
  }

  Future<void> _finish() async {
    final nota = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final c = TextEditingController();
        return AlertDialog(
          title: const Text('Finalizar sesión'),
          content: TextField(
            controller: c,
            maxLength: 300,
            decoration: const InputDecoration(hintText: '¿Cómo te sentiste? (opcional)'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Seguir entrenando')),
            FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Finalizar')),
          ],
        );
      },
    );
    if (nota == null) return;
    await _guard(() async {
      final s = await ref.read(activeSessionProvider.notifier).finish(nota: nota);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Symbols.emoji_events_rounded, color: FormioColors.meals, size: 40),
          title: const Text('¡Sesión completada!'),
          content: Text(
            '${s.totalSeries} series · ${Fmt.integer(s.volumen)} kg de volumen'
            '${s.duracion != null ? ' · ${Fmt.clock(s.duracion!)}' : ''}',
            textAlign: TextAlign.center,
            style: FormioText.mono(size: 13, color: FormioColors.textSecondary),
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Listo'))],
        ),
      );
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(activeSessionProvider);
    final data = state.value;

    if (widget.autoStart && !_autoStarted && data != null && !data.started && !data.rutina.esDescanso) {
      _autoStarted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _guard(() async {
          await ref.read(activeSessionProvider.notifier).start();
          final s = ref.read(activeSessionProvider).value;
          if (s != null && _pages.hasClients) _pages.jumpToPage(s.firstPending);
        });
      });
    }

    return Scaffold(
      appBar: FormioAppBar(
        title: data?.rutina.titulo ?? 'Entrenamiento',
        actions: [
          if (data != null && data.started && !data.finished)
            TextButton(
              key: const Key('session.finish'),
              onPressed: _busy ? null : _finish,
              child: const Text('Finalizar'),
            ),
        ],
      ),
      body: state.when(
        loading: () => const AsyncStateView.loading(),
        error: (e, _) => AsyncStateView.error(message: '$e', onRetry: () => ref.invalidate(activeSessionProvider)),
        data: (s) {
          if (s.rutina.esDescanso) {
            return const AsyncStateView.empty(
              message: 'Hoy es día de descanso. Caminar un rato también suma.',
              icon: Symbols.self_improvement_rounded,
            );
          }
          if (s.rutina.ejercicios.isEmpty) {
            return const AsyncStateView.empty(message: 'La rutina de hoy no tiene ejercicios.');
          }
          return Column(
            children: [
              _SessionHeader(state: s, page: _page),
              if (_restEnd != null)
                _RestTimer(
                  end: _restEnd!,
                  total: _restTotal,
                  onAdd: () => setState(() {
                    _restEnd = _restEnd!.add(const Duration(seconds: 15));
                    _restTotal += 15;
                  }),
                  onDone: () => setState(() => _restEnd = null),
                ),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemCount: s.rutina.ejercicios.length,
                  itemBuilder: (_, i) => _ExercisePage(
                    key: ValueKey(s.rutina.ejercicios[i].rutinaEjercicioId),
                    e: s.rutina.ejercicios[i],
                    done: s.sesion?.seriesDe(s.rutina.ejercicios[i].rutinaEjercicioId) ?? const [],
                    started: s.started,
                    finished: s.finished,
                    busy: _busy,
                    isLast: i == s.rutina.ejercicios.length - 1,
                    onStart: () => _guard(() => ref.read(activeSessionProvider.notifier).start()),
                    onNext: () => _pages.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
                    onSet: ({double? pesoKg, int? reps, int? duracionSeg}) => _guard(() async {
                      final e = s.rutina.ejercicios[i];
                      await ref
                          .read(activeSessionProvider.notifier)
                          .addSet(e, pesoKg: pesoKg, reps: reps, duracionSeg: duracionSeg);
                      HapticFeedback.mediumImpact();
                      if (!e.esCardio) _startRest(e.descansoSeg ?? 90);
                    }),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SessionHeader extends StatefulWidget {
  const _SessionHeader({required this.state, required this.page});
  final ActiveSessionState state;
  final int page;

  @override
  State<_SessionHeader> createState() => _SessionHeaderState();
}

class _SessionHeaderState extends State<_SessionHeader> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.state.started && !widget.state.finished) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final r = s.rutina;
    final total = r.ejercicios.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(FormioSpace.lg, FormioSpace.md, FormioSpace.lg, FormioSpace.md),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: FormioColors.border))),
      child: Column(
        children: [
          Row(
            children: [
              if (r.semana != null)
                Text('Semana ${r.semana}${r.faseLabel != null ? ' · ${r.faseLabel}' : ''}',
                    style: const TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
              const Spacer(),
              Icon(Symbols.timer_rounded,
                  size: 16, color: s.started ? FormioColors.redHighlight : FormioColors.textDisabled),
              const SizedBox(width: 4),
              Text(
                s.sesion?.duracion == null ? '00:00' : Fmt.clock(s.sesion!.duracion!),
                key: const Key('session.elapsed'),
                style: FormioText.mono(size: 16, weight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: FormioSpace.sm),
          Row(
            children: [
              for (var i = 0; i < total; i++)
                Expanded(
                  child: Container(
                    height: 4,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(2),
                      color: i == widget.page
                          ? FormioColors.red
                          : (_doneAll(s, r.ejercicios[i]) ? FormioColors.redDeep : FormioColors.surface),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static bool _doneAll(ActiveSessionState s, EjercicioPrescrito e) {
    final n = s.sesion?.seriesDe(e.rutinaEjercicioId).length ?? 0;
    return n >= (e.esCardio ? 1 : (e.series == 0 ? 1 : e.series));
  }
}

class _RestTimer extends StatefulWidget {
  const _RestTimer({required this.end, required this.total, required this.onAdd, required this.onDone});
  final DateTime end;
  final int total;
  final VoidCallback onAdd;
  final VoidCallback onDone;

  @override
  State<_RestTimer> createState() => _RestTimerState();
}

class _RestTimerState extends State<_RestTimer> {
  Timer? _t;
  bool _notified = false;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      final left = widget.end.difference(DateTime.now());
      if (left <= Duration.zero && !_notified) {
        _notified = true;
        HapticFeedback.heavyImpact();
        Future<void>.delayed(const Duration(milliseconds: 800), () {
          if (mounted) widget.onDone();
        });
      }
      setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant _RestTimer old) {
    super.didUpdateWidget(old);
    if (old.end != widget.end) _notified = false;
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var left = widget.end.difference(DateTime.now());
    if (left.isNegative) left = Duration.zero;
    final pct = widget.total == 0 ? 0.0 : left.inMilliseconds / (widget.total * 1000);
    return Container(
      key: const Key('session.rest'),
      color: FormioColors.card,
      padding: const EdgeInsets.symmetric(horizontal: FormioSpace.lg, vertical: FormioSpace.sm),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 28,
            child: CircularProgressIndicator(value: pct.clamp(0, 1), strokeWidth: 3),
          ),
          const SizedBox(width: FormioSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Descanso', style: TextStyle(fontSize: 11, color: FormioColors.textSecondary)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(Fmt.clock(left + const Duration(milliseconds: 999)),
                      style: FormioText.mono(size: 22, weight: FontWeight.w700, color: FormioColors.redHighlight)),
                ),
              ],
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: widget.onAdd,
            child: const Text('+15 s'),
          ),
          TextButton(
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: widget.onDone,
            child: const Text('Saltar'),
          ),
        ],
      ),
    );
  }
}

typedef OnSet = Future<void> Function({double? pesoKg, int? reps, int? duracionSeg});

class _ExercisePage extends ConsumerStatefulWidget {
  const _ExercisePage({
    super.key,
    required this.e,
    required this.done,
    required this.started,
    required this.finished,
    required this.busy,
    required this.isLast,
    required this.onStart,
    required this.onNext,
    required this.onSet,
  });

  final EjercicioPrescrito e;
  final List<Serie> done;
  final bool started;
  final bool finished;
  final bool busy;
  final bool isLast;
  final VoidCallback onStart;
  final VoidCallback onNext;
  final OnSet onSet;

  @override
  ConsumerState<_ExercisePage> createState() => _ExercisePageState();
}

class _ExercisePageState extends ConsumerState<_ExercisePage> {
  late double _peso;
  late int _reps;
  late int _segundos;
  late int _minutos;

  EjercicioPrescrito get e => widget.e;
  bool get _usaDuracion => e.esCore && e.duracionSeg != null;

  @override
  void initState() {
    super.initState();
    final last = widget.done.isEmpty ? null : widget.done.last;
    _peso = last?.pesoKg ?? e.pesoSugeridoKg ?? 0;
    _reps = last?.reps ?? e.repsMax ?? e.repsMin ?? 10;
    _segundos = last?.duracionSeg ?? e.duracionSeg ?? 30;
    _minutos = e.duracionMin ?? ((e.duracionSeg ?? 600) ~/ 60);
  }

  int get _target => e.esCardio ? 1 : (e.series == 0 ? 1 : e.series);

  Future<void> _editPeso() async {
    var v = KeypadValue.fromDouble(_peso);
    final res = await showModalBottomSheet<double>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: const EdgeInsets.fromLTRB(FormioSpace.lg, 0, FormioSpace.lg, FormioSpace.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${v.text.isEmpty ? '0' : v.text} kg', style: FormioText.mono(size: 44, weight: FontWeight.w700)),
              const SizedBox(height: FormioSpace.md),
              NumericKeypad(onKey: (k) => set(() => v = v.press(k))),
              const SizedBox(height: FormioSpace.md),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: () => Navigator.pop(ctx, v.value ?? 0), child: const Text('Listo')),
              ),
            ],
          ),
        ),
      ),
    );
    if (res != null) setState(() => _peso = res);
  }

  void _register() {
    if (e.esCardio) {
      widget.onSet(duracionSeg: _minutos * 60);
    } else if (_usaDuracion) {
      widget.onSet(duracionSeg: _segundos);
    } else {
      widget.onSet(pesoKg: e.esFuerza ? _peso : (_peso > 0 ? _peso : null), reps: _reps);
    }
  }

  @override
  Widget build(BuildContext context) {
    final complete = widget.done.length >= _target;
    // La rutina del día no trae el incremento: pasos de 2,5 kg y tocando el
    // número se escribe cualquier valor.
    const step = 2.5;

    return ListView(
      padding: const EdgeInsets.fromLTRB(FormioSpace.lg, FormioSpace.lg, FormioSpace.lg, 40),
      children: [
        if (e.ejercicioId != null) ExerciseAnimation(ejercicioId: e.ejercicioId!),
        const SizedBox(height: FormioSpace.md),
        Text(e.nombre, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: FormioSpace.sm),
        Wrap(
          spacing: FormioSpace.sm,
          runSpacing: FormioSpace.sm,
          children: [
            PillarChip(pillar: Pillar.training, label: e.prescripcion),
            if (e.pesoSugeridoKg != null && e.pesoSugeridoKg! > 0)
              _InfoChip(Symbols.fitness_center_rounded, 'sugerido ${Fmt.kgPrecise(e.pesoSugeridoKg)} kg'),
            if (e.descansoSeg != null && !e.esCardio) _InfoChip(Symbols.hourglass_bottom_rounded, '${e.descansoSeg} s descanso'),
          ],
        ),
        if (e.indicacion != null && e.indicacion!.isNotEmpty) ...[
          const SizedBox(height: FormioSpace.md),
          Text(e.indicacion!, style: const TextStyle(color: FormioColors.textSecondary)),
        ],
        if (e.ejercicioId != null) _Instructions(ejercicioId: e.ejercicioId!),
        const SizedBox(height: FormioSpace.md),
        for (final s in widget.done)
          Container(
            margin: const EdgeInsets.only(bottom: FormioSpace.xs),
            padding: const EdgeInsets.symmetric(horizontal: FormioSpace.md, vertical: FormioSpace.sm),
            decoration: BoxDecoration(
              color: FormioColors.surface,
              borderRadius: BorderRadius.circular(FormioRadii.sm),
            ),
            child: Row(
              children: [
                const Icon(Symbols.check_circle_rounded, fill: 1, size: 18, color: FormioColors.training),
                const SizedBox(width: FormioSpace.sm),
                Text('Serie ${s.numeroSerie}', style: const TextStyle(color: FormioColors.textSecondary)),
                const Spacer(),
                Text(_serieLabel(s), style: FormioText.mono(size: 15, weight: FontWeight.w700)),
              ],
            ),
          ),
        const SizedBox(height: FormioSpace.md),
        if (!widget.started)
          MetallicButton(
            key: const Key('session.start'),
            label: 'Comenzar sesión',
            icon: Symbols.play_arrow_rounded,
            loading: widget.busy,
            onPressed: widget.onStart,
          )
        else if (widget.finished)
          const Center(child: Text('Sesión finalizada', style: TextStyle(color: FormioColors.success)))
        else ...[
          if (e.esCardio)
            _Stepper(label: 'Minutos', value: '$_minutos', onMinus: () => setState(() => _minutos = (_minutos - 1).clamp(1, 180)), onPlus: () => setState(() => _minutos = (_minutos + 1).clamp(1, 180)))
          else if (_usaDuracion)
            _Stepper(label: 'Segundos', value: '$_segundos', onMinus: () => setState(() => _segundos = (_segundos - 5).clamp(5, 600)), onPlus: () => setState(() => _segundos = (_segundos + 5).clamp(5, 600)))
          else
            Row(
              children: [
                Expanded(
                  child: _Stepper(
                    key: const Key('session.peso'),
                    label: 'Peso (kg)',
                    value: Fmt.kgPrecise(_peso),
                    onTapValue: _editPeso,
                    onMinus: () => setState(() => _peso = (_peso - step).clamp(0, 500)),
                    onPlus: () => setState(() => _peso = (_peso + step).clamp(0, 500)),
                  ),
                ),
                const SizedBox(width: FormioSpace.md),
                Expanded(
                  child: _Stepper(
                    key: const Key('session.reps'),
                    label: 'Reps',
                    value: '$_reps',
                    onMinus: () => setState(() => _reps = (_reps - 1).clamp(1, 100)),
                    onPlus: () => setState(() => _reps = (_reps + 1).clamp(1, 100)),
                  ),
                ),
              ],
            ),
          const SizedBox(height: FormioSpace.md),
          if (complete)
            OutlinedButton.icon(
              onPressed: widget.isLast ? null : widget.onNext,
              icon: const Icon(Symbols.check_rounded, color: FormioColors.training),
              label: Text(widget.isLast ? 'Último ejercicio: finalizá arriba' : 'Completo · siguiente'),
            ),
          if (complete) const SizedBox(height: FormioSpace.sm),
          if (complete)
            OutlinedButton(
              key: const Key('session.addSet'),
              onPressed: widget.busy ? null : _register,
              child: Text(e.esCardio ? 'Registrar cardio' : 'Registrar serie ${widget.done.length + 1}'),
            )
          else
            FilledButton(
              key: const Key('session.addSet'),
              onPressed: widget.busy ? null : _register,
              child: Text(e.esCardio ? 'Registrar cardio' : 'Registrar serie ${widget.done.length + 1}'),
            ),
        ],
      ],
    );
  }

  static String _serieLabel(Serie s) {
    if (s.reps != null) return '${s.pesoKg != null && s.pesoKg! > 0 ? '${Fmt.kgPrecise(s.pesoKg)} kg × ' : ''}${s.reps}';
    if (s.duracionSeg != null) {
      return s.duracionSeg! >= 120 ? '${s.duracionSeg! ~/ 60} min' : '${s.duracionSeg} s';
    }
    return '—';
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: FormioColors.surface,
          borderRadius: BorderRadius.circular(FormioRadii.sm),
          border: Border.all(color: FormioColors.border),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: FormioColors.textSecondary),
          const SizedBox(width: 6),
          Text(text, style: FormioText.mono(size: 11, color: FormioColors.textSecondary)),
        ]),
      );
}

class _Instructions extends ConsumerWidget {
  const _Instructions({required this.ejercicioId});
  final String ejercicioId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ex = ref.watch(exerciseProvider(ejercicioId));
    final steps = ex.value?.instrucciones ?? const <String>[];
    if (steps.isEmpty) return const SizedBox.shrink();
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text('Instrucciones', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        childrenPadding: const EdgeInsets.only(bottom: FormioSpace.sm),
        children: [
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${i + 1}. ', style: FormioText.mono(size: 13, color: FormioColors.redHighlight)),
                  Expanded(child: Text(steps[i], style: const TextStyle(color: FormioColors.textSecondary))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    super.key,
    required this.label,
    required this.value,
    required this.onMinus,
    required this.onPlus,
    this.onTapValue,
  });

  final String label;
  final String value;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final VoidCallback? onTapValue;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(FormioSpace.sm),
      decoration: BoxDecoration(
        color: FormioColors.surface,
        borderRadius: BorderRadius.circular(FormioRadii.md),
        border: Border.all(color: FormioColors.border),
      ),
      child: Column(
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
          Row(
            children: [
              IconButton(onPressed: onMinus, icon: const Icon(Symbols.remove_rounded)),
              Expanded(
                child: GestureDetector(
                  onTap: onTapValue,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(value, style: FormioText.mono(size: 26, weight: FontWeight.w700)),
                  ),
                ),
              ),
              IconButton(onPressed: onPlus, icon: const Icon(Symbols.add_rounded)),
            ],
          ),
        ],
      ),
    );
  }
}
