import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/formio_symbols.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/formio_app_bar.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../../account/presentation/account_providers.dart';
import '../domain/treadmill.dart';
import '../domain/treadmill_run.dart';
import 'treadmill_providers.dart';

/// Sesión de cinta: cronómetro grande, velocidad e inclinación editables,
/// kcal en vivo (ACSM) y "Terminar", que la guarda. La pantalla no se apaga.
class TreadmillSessionScreen extends ConsumerStatefulWidget {
  const TreadmillSessionScreen({super.key, this.clock});

  /// Reloj del cronómetro; se reemplaza en tests.
  final DateTime Function()? clock;

  @override
  ConsumerState<TreadmillSessionScreen> createState() => _TreadmillSessionScreenState();
}

class _TreadmillSessionScreenState extends ConsumerState<TreadmillSessionScreen> {
  TreadmillRun? _run;
  Timer? _ticker;
  bool _saving = false;
  bool _saved = false;
  String? _error;
  late final ScreenAwake _awake = ref.read(screenAwakeProvider);

  @override
  void initState() {
    super.initState();
    _keepAwake(true);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _keepAwake(false);
    super.dispose();
  }

  void _keepAwake(bool on) {
    // Sin el plugin (tests) o sin permiso no rompe la sesión.
    (on ? _awake.enable() : _awake.disable()).catchError((Object _) {});
  }

  TreadmillRun _ensureRun(ObjetivoCinta? objetivo, double? pesoKg) => _run ??= TreadmillRun(
        velocidadKmh: objetivo?.velocidadSugerida ?? 3.0,
        inclinacionPct: objetivo?.inclinacionSugerida ?? 0,
        pesoKg: pesoKg,
        now: widget.clock,
      );

  void _toggle(TreadmillRun run) {
    setState(() {
      if (run.running) {
        run.pause();
        _ticker?.cancel();
      } else {
        run.start();
        _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
          if (mounted) setState(() {});
        });
      }
    });
  }

  Future<void> _finish(TreadmillRun run) async {
    final nueva = run.toNuevaSesion();
    if (nueva == null) {
      setState(() => _error = 'Caminá al menos un minuto para guardar la sesión.');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Terminar sesión'),
        content: Text(
          '${nueva.minutos} min · ${Fmt.dec(nueva.velocidadKmh)} km/h · ${Fmt.dec(nueva.inclinacionPct)} %'
          '${run.kcal == null ? '' : '\n~${Fmt.integer(run.kcal)} kcal'}',
          style: FormioText.mono(size: 14),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Seguir')),
          FilledButton(key: const Key('treadmill.confirm'), onPressed: () => Navigator.pop(ctx, true), child: const Text('Guardar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    run.pause();
    _ticker?.cancel();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final s = await ref.read(treadmillActionsProvider).save(nueva);
      _saved = true;
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('¡Sesión guardada!'),
          content: Text(
            '${Fmt.integer(s.minutos)} min · ~${Fmt.integer(s.kcalEstimadas)} kcal',
            style: FormioText.mono(size: 16, color: FormioColors.treadmill),
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Listo'))],
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      setState(() => _error = e.code == 'SIN_PESO'
          ? 'Cargá tu peso primero: las kcal se calculan con él.'
          : e.userMessage);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _confirmDiscard() async {
    final run = _run;
    if (run == null || !run.started || _saved) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Descartar la sesión?'),
        content: const Text('Si salís sin terminar, no se guarda.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Seguir caminando')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Descartar')),
        ],
      ),
    );
    return ok == true;
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(treadmillTodayProvider);
    final profile = ref.watch(profileProvider);
    final peso = profile.value?.calculados.pesoActualKg;
    final objetivo = today.value?.objetivo;
    // El objetivo y el peso se toman una vez, al armar la sesión.
    final waiting = (today.isLoading || profile.isLoading) && _run == null;
    final run = waiting ? null : _ensureRun(objetivo, peso);

    return PopScope(
      canPop: run == null || !run.started || _saved,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) {
          _saved = true; // permite salir
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: const FormioAppBar(title: 'Cinta', showBell: false),
        body: run == null
            ? const AsyncStateView.loading()
            : ListView(
                padding: const EdgeInsets.fromLTRB(FormioSpace.lg, FormioSpace.lg, FormioSpace.lg, FormioSpace.xxl),
                children: [
                  if (objetivo != null) _GoalChip(objetivo),
                  const SizedBox(height: FormioSpace.xl),
                  _Clock(run: run, objetivo: objetivo),
                  const SizedBox(height: FormioSpace.xl),
                  Row(
                    children: [
                      Expanded(
                        child: _Stepper(
                          keyPrefix: 'treadmill.speed',
                          label: 'Velocidad',
                          value: Fmt.dec(run.velocidadKmh),
                          unit: 'km/h',
                          onMinus: () => setState(() => run.setVelocidad(run.velocidadKmh - TreadmillLimits.pasoVelocidad)),
                          onPlus: () => setState(() => run.setVelocidad(run.velocidadKmh + TreadmillLimits.pasoVelocidad)),
                          hint: objetivo == null
                              ? null
                              : '${Fmt.dec(objetivo.velocidadMinKmh)}–${Fmt.dec(objetivo.velocidadMaxKmh)}',
                        ),
                      ),
                      const SizedBox(width: FormioSpace.md),
                      Expanded(
                        child: _Stepper(
                          keyPrefix: 'treadmill.incline',
                          label: 'Inclinación',
                          value: Fmt.dec(run.inclinacionPct),
                          unit: '%',
                          onMinus: () =>
                              setState(() => run.setInclinacion(run.inclinacionPct - TreadmillLimits.pasoInclinacion)),
                          onPlus: () =>
                              setState(() => run.setInclinacion(run.inclinacionPct + TreadmillLimits.pasoInclinacion)),
                          hint: objetivo == null
                              ? null
                              : '${Fmt.dec(objetivo.inclinacionMinPct)}–${Fmt.dec(objetivo.inclinacionMaxPct)}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: FormioSpace.md),
                  FormioCard(
                    accent: FormioColors.treadmill,
                    child: Row(
                      children: [
                        const FormioIcon(FormioIcons.burned, filled: true, color: FormioColors.treadmill),
                        const SizedBox(width: FormioSpace.sm),
                        const Expanded(child: Text('Kcal estimadas', style: TextStyle(color: FormioColors.textSecondary))),
                        MonoValue(
                          key: const Key('treadmill.kcal'),
                          run.kcal == null ? '—' : Fmt.dec(run.kcal),
                          unit: 'kcal',
                          size: 26,
                          color: FormioColors.treadmill,
                        ),
                      ],
                    ),
                  ),
                  if (peso == null)
                    const Padding(
                      padding: EdgeInsets.only(top: FormioSpace.sm),
                      child: Text('Sin peso cargado no se pueden estimar las kcal.',
                          style: TextStyle(color: FormioColors.textSecondary, fontSize: 12)),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: FormioSpace.md),
                      child: Text(_error!, key: const Key('treadmill.error'), style: const TextStyle(color: FormioColors.redHighlight)),
                    ),
                  const SizedBox(height: FormioSpace.xl),
                  MetallicButton(
                    key: const Key('treadmill.start'),
                    icon: run.running ? Sym.pause : Sym.playArrow,
                    label: run.running ? 'Pausa' : (run.started ? 'Seguir' : 'Empezar'),
                    onPressed: _saving ? null : () => _toggle(run),
                  ),
                  const SizedBox(height: FormioSpace.md),
                  OutlinedButton.icon(
                    key: const Key('treadmill.finish'),
                    icon: const Icon(Sym.stop, color: FormioColors.redHighlight),
                    label: Text(_saving ? 'Guardando…' : 'Terminar'),
                    onPressed: (!run.started || _saving) ? null : () => _finish(run),
                  ),
                ],
              ),
      ),
    );
  }
}

class _GoalChip extends StatelessWidget {
  const _GoalChip(this.o);
  final ObjetivoCinta o;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          PillarChip(pillar: Pillar.treadmill, label: 'Nivel ${o.nivel}'),
          const SizedBox(width: FormioSpace.sm),
          Expanded(
            child: Text(
              'Objetivo ${o.minutos} min',
              style: const TextStyle(color: FormioColors.textSecondary),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
}

class _Clock extends StatelessWidget {
  const _Clock({required this.run, this.objetivo});
  final TreadmillRun run;
  final ObjetivoCinta? objetivo;

  @override
  Widget build(BuildContext context) {
    final e = run.elapsed;
    final h = e.inHours;
    final mm = (e.inMinutes % 60).toString().padLeft(2, '0');
    final ss = (e.inSeconds % 60).toString().padLeft(2, '0');
    final text = h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
    final goal = objetivo?.minutos;
    return Column(
      children: [
        FittedBox(
          child: Text(
            text,
            key: const Key('treadmill.clock'),
            style: FormioText.mono(
              size: 88,
              weight: FontWeight.w700,
              color: run.running ? FormioColors.textPrimary : FormioColors.textSecondary,
            ),
          ),
        ),
        if (goal != null) ...[
          const SizedBox(height: FormioSpace.sm),
          GradientProgressBar(value: e.inSeconds / (goal * 60)),
          const SizedBox(height: 6),
          Text(
            e.inMinutes >= goal ? '¡Objetivo cumplido!' : 'faltan ${goal - e.inMinutes} min',
            style: FormioText.mono(size: 12, color: FormioColors.textSecondary),
          ),
        ],
      ],
    );
  }
}

/// Botones − / + de 48 dp: superficie con borde, ícono principal.
final _stepStyle = IconButton.styleFrom(
  minimumSize: const Size.square(FormioSpace.minTouch),
  backgroundColor: FormioColors.surface,
  foregroundColor: FormioColors.textPrimary,
  side: const BorderSide(color: FormioColors.border),
);

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.keyPrefix,
    required this.label,
    required this.value,
    required this.unit,
    required this.onMinus,
    required this.onPlus,
    this.hint,
  });

  final String keyPrefix;
  final String label;
  final String value;
  final String unit;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final String? hint;

  @override
  Widget build(BuildContext context) => FormioCard(
        padding: const EdgeInsets.all(FormioSpace.md),
        child: Column(
          children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: FormioColors.textSecondary, fontSize: 13)),
            const SizedBox(height: FormioSpace.xs),
            ScaleDown(alignment: Alignment.center, child: MonoValue(value, key: Key('$keyPrefix.value'), unit: unit, size: 30)),
            if (hint != null)
              Text('objetivo $hint', style: FormioText.mono(size: 10, color: FormioColors.textDisabled)),
            const SizedBox(height: FormioSpace.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton.outlined(
                  style: _stepStyle,
                  iconSize: 24,
                  key: Key('$keyPrefix.minus'),
                  onPressed: onMinus,
                  icon: const Icon(Sym.remove),
                ),
                IconButton.outlined(
                  style: _stepStyle,
                  iconSize: 24,
                  key: Key('$keyPrefix.plus'),
                  onPressed: onPlus,
                  icon: const Icon(Sym.add),
                ),
              ],
            ),
          ],
        ),
      );
}
