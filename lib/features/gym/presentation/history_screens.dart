import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/formio_symbols.dart';

import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/formio_app_bar.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../domain/gym.dart';
import 'exercise_animation.dart';
import 'gym_providers.dart';

/// Historial de sesiones de los últimos 6 meses.
class GymHistoryScreen extends ConsumerWidget {
  const GymHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sessionsHistoryProvider);
    return Scaffold(
      appBar: const FormioAppBar(title: 'Historial'),
      body: state.when(
        loading: () => const AsyncStateView.loading(),
        error: (e, _) => AsyncStateView.error(message: '$e', onRetry: () => ref.invalidate(sessionsHistoryProvider)),
        data: (list) => list.isEmpty
            ? const AsyncStateView.empty(message: 'Todavía no hay sesiones.', icon: Sym.fitnessCenter)
            : ListView.separated(
                padding: const EdgeInsets.all(FormioSpace.lg),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: FormioSpace.sm),
                itemBuilder: (_, i) => _SessionTile(list[i]),
              ),
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile(this.s);
  final Sesion s;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (s.estado) {
      'completada' => ('Completada', FormioColors.training),
      'enCurso' => ('En curso', FormioColors.meals),
      _ => ('Cancelada', FormioColors.textDisabled),
    };
    return FormioCard(
      accent: color,
      onTap: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _SessionDetailSheet(id: s.id),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${Fmt.weekdayDayMonth(s.fecha)}${s.codigoRutina != null ? ' · ${s.codigoRutina}' : ''}'),
                const SizedBox(height: 2),
                Text(label, style: TextStyle(fontSize: 12, color: color)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (s.duracion != null && s.fin != null)
                Text(Fmt.clock(s.duracion!), style: FormioText.mono(size: 14, weight: FontWeight.w700)),
              if (s.totalSeries > 0)
                Text('${s.totalSeries} series', style: FormioText.mono(size: 11, color: FormioColors.textSecondary)),
            ],
          ),
        ],
      ),
    );
  }
}

class _SessionDetailSheet extends ConsumerWidget {
  const _SessionDetailSheet({required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sessionDetailProvider(id));
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: state.when(
        loading: () => const AsyncStateView.loading(),
        error: (e, _) => AsyncStateView.error(message: '$e'),
        data: (s) {
          final byExercise = <String, List<Serie>>{};
          for (final x in s.series) {
            byExercise.putIfAbsent(x.rutinaEjercicioId, () => []).add(x);
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(FormioSpace.lg, 0, FormioSpace.lg, FormioSpace.lg),
            children: [
              Text(Fmt.weekdayDayMonth(s.fecha), style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: FormioSpace.sm),
              Text(
                '${s.totalSeries} series · ${Fmt.integer(s.volumen)} kg de volumen'
                '${s.duracion != null && s.fin != null ? ' · ${Fmt.clock(s.duracion!)}' : ''}',
                style: FormioText.mono(size: 12, color: FormioColors.textSecondary),
              ),
              if (s.nota != null && s.nota!.isNotEmpty) ...[
                const SizedBox(height: FormioSpace.sm),
                Text('"${s.nota}"', style: const TextStyle(fontStyle: FontStyle.italic)),
              ],
              const SizedBox(height: FormioSpace.md),
              for (final entry in byExercise.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: FormioSpace.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          entry.value.first.clave != null
                              ? claveLegible(entry.value.first.clave!)
                              : 'Ejercicio ${byExercise.keys.toList().indexOf(entry.key) + 1}',
                          style: const TextStyle(color: FormioColors.textSecondary, fontSize: 12)),
                      Wrap(
                        spacing: FormioSpace.sm,
                        children: [
                          for (final x in entry.value..sort((a, b) => a.numeroSerie.compareTo(b.numeroSerie)))
                            Chip(
                              label: Text(
                                x.reps != null
                                    ? '${x.pesoKg != null && x.pesoKg! > 0 ? '${Fmt.kgPrecise(x.pesoKg)}×' : ''}${x.reps}'
                                    : '${x.duracionSeg ?? 0} s',
                                style: FormioText.mono(size: 12),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Detalle de un ejercicio: las 2 imágenes alternando cada 600 ms, series y
/// reps de la rutina, músculos, equipamiento, instrucciones en español y la
/// progresión de carga.
///
/// [prescripcion] llega desde la rutina o el plan semanal; si no, se busca en
/// lo ya cargado ([planPrescriptionsProvider]).
class ExerciseDetailScreen extends ConsumerWidget {
  const ExerciseDetailScreen({super.key, required this.ejercicioId, this.nombre, this.prescripcion});
  final String ejercicioId;
  final String? nombre;
  final EjercicioPrescrito? prescripcion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ex = ref.watch(exerciseProvider(ejercicioId));
    final p = prescripcion ?? ref.watch(planPrescriptionsProvider)[ejercicioId];
    final e = ex.value;
    final title = e?.nombre ?? nombre ?? p?.nombre ?? 'Ejercicio';
    final images = (p?.imagenes.isNotEmpty ?? false) ? p!.imagenes : e?.imagenes;
    final showProgress = p == null || !p.esCardio;

    return Scaffold(
      appBar: FormioAppBar(title: title),
      body: ListView(
        key: const Key('exercise.detail'),
        padding: EdgeInsets.fromLTRB(
            FormioSpace.page, FormioSpace.lg, FormioSpace.page, FormioSpace.xl + MediaQuery.paddingOf(context).bottom),
        children: [
          ExerciseAnimation(ejercicioId: ejercicioId, imageUrls: images),
          const SizedBox(height: FormioSpace.lg),
          Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleLarge),
          if (p != null) ...[
            const SizedBox(height: FormioSpace.md),
            _PrescriptionCard(p),
          ],
          ...ex.when(
            loading: () => const [SizedBox(height: 160, child: AsyncStateView.loading())],
            error: (err, _) => [
              const SizedBox(height: FormioSpace.lg),
              AsyncStateView.error(message: '$err', onRetry: () => ref.invalidate(exerciseProvider(ejercicioId))),
            ],
            data: (e) => _details(context, e),
          ),
          if (showProgress) ExerciseProgressBody(history: ref.watch(exerciseHistoryProvider(ejercicioId))),
        ],
      ),
    );
  }

  List<Widget> _details(BuildContext context, Ejercicio e) {
    final muscles = [?e.grupoMuscular, ...e.musculosSecundarios];
    return [
      const SectionTitle('Músculos'),
      if (muscles.isEmpty)
        const Text('Sin datos de músculos.', style: TextStyle(color: FormioColors.textSecondary))
      else
        Wrap(
          key: const Key('exercise.muscles'),
          spacing: FormioSpace.sm,
          runSpacing: FormioSpace.sm,
          children: [
            // Mismo alto para todos: el principal se distingue por color.
            if (e.grupoMuscular != null) _MuscleChip(e.grupoMuscular!, primary: true),
            for (final m in e.musculosSecundarios) _MuscleChip(m),
          ],
        ),
      const SectionTitle('Equipamiento'),
      Text(e.equipamiento ?? 'Sin equipamiento', key: const Key('exercise.equipment'), style: const TextStyle(fontSize: 16)),
      const SectionTitle('Instrucciones'),
      if (e.instrucciones.isEmpty)
        const EmptyHint(icon: Sym.menuBook, message: 'Este ejercicio todavía no tiene instrucciones.')
      else ...[
        if (!e.instruccionesTraducidas)
          const Padding(
            padding: EdgeInsets.only(bottom: FormioSpace.sm),
            child: Text('Todavía sin traducir.', style: TextStyle(fontSize: 12, color: FormioColors.textDisabled)),
          ),
        for (var i = 0; i < e.instrucciones.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: FormioSpace.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: FormioColors.surface, shape: BoxShape.circle),
                  child: Text('${i + 1}', style: FormioText.mono(size: 12, color: FormioColors.training)),
                ),
                const SizedBox(width: FormioSpace.md),
                Expanded(child: Text(e.instrucciones[i], style: const TextStyle(fontSize: 14, height: 1.4))),
              ],
            ),
          ),
      ],
    ];
  }
}

/// Series × reps, descanso y peso sugerido de la rutina.
class _MuscleChip extends StatelessWidget {
  const _MuscleChip(this.label, {this.primary = false});
  final String label;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final c = primary ? Pillar.training.color : FormioColors.textSecondary;
    return Container(
      constraints: const BoxConstraints(minHeight: 32),
      padding: const EdgeInsets.symmetric(horizontal: FormioSpace.md, vertical: 6),
      decoration: BoxDecoration(
        color: primary ? c.withValues(alpha: 0.12) : FormioColors.surface,
        borderRadius: BorderRadius.circular(FormioRadii.sm),
        border: Border.all(color: primary ? c.withValues(alpha: 0.5) : FormioColors.border),
      ),
      child: Text(label,
          style: TextStyle(fontSize: 13, fontWeight: primary ? FontWeight.w600 : FontWeight.w500, color: primary ? c : FormioColors.textPrimary)),
    );
  }
}

class _PrescriptionCard extends StatelessWidget {
  const _PrescriptionCard(this.p);
  final EjercicioPrescrito p;

  @override
  Widget build(BuildContext context) {
    Widget fact(String label, String value) => Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: FormioSpace.md),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
              const SizedBox(height: FormioSpace.xs),
              ScaleDown(child: Text(value, style: FormioText.mono(size: 16, weight: FontWeight.w700))),
            ],
            ),
          ),
        );
    return FormioCard(
      key: const Key('exercise.prescription'),
      accent: Pillar.training.color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              fact(p.esCardio ? 'Duración' : 'Series × reps', p.prescripcion),
              if (p.descansoSeg != null) fact('Descanso', '${p.descansoSeg} s'),
              if (p.pesoSugeridoKg != null) fact('Peso sugerido', '${Fmt.kgPrecise(p.pesoSugeridoKg)} kg'),
            ],
          ),
          if ((p.indicacion ?? p.notas) case final t? when t.isNotEmpty) ...[
            const SizedBox(height: FormioSpace.md),
            Text(t, style: const TextStyle(fontSize: 14, color: FormioColors.textSecondary)),
          ],
        ],
      ),
    );
  }
}

/// Gráfico de mejor peso por sesión + tabla. Reutilizado en Cuenta.
class ExerciseProgressBody extends StatelessWidget {
  const ExerciseProgressBody({super.key, required this.history});
  final AsyncValue<List<HistorialSesion>> history;

  @override
  Widget build(BuildContext context) {
    return history.when(
      loading: () => const SizedBox(height: 200, child: AsyncStateView.loading()),
      error: (e, _) => AsyncStateView.error(message: '$e'),
      data: (raw) {
        // La API las manda por fecha ascendente; se ordena igual por las dudas.
        final h = [...raw]..sort((a, b) => a.fecha.compareTo(b.fecha));
        if (h.isEmpty) {
          return const Padding(
            padding: EdgeInsets.only(top: FormioSpace.lg),
            child: AsyncStateView.empty(message: 'Sin sesiones con este ejercicio todavía.', icon: Sym.showChart),
          );
        }
        final best = h.map((x) => x.mejorPesoKg ?? 0).reduce((a, b) => a > b ? a : b);
        final first = h.first.mejorPesoKg ?? 0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle('Progreso de carga',
                trailing: Text('${Fmt.delta(best - first)} kg',
                    style: FormioText.mono(size: 13, color: FormioColors.training))),
            FormioCard(
              child: SimpleLineChart(
                color: Pillar.training.color,
                unit: 'kg',
                points: [for (final x in h) DayValue(x.fecha, x.mejorPesoKg)],
              ),
            ),
            const SizedBox(height: FormioSpace.md),
            FormioCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final x in h.reversed.take(12))
                    ListTile(
                      title: Text(Fmt.weekdayShort(x.fecha), style: const TextStyle(fontSize: 15)),
                      subtitle: Text(
                        '${x.series ?? '—'} series · ${x.repsTotales ?? '—'} reps · ${Fmt.integer(x.volumenKg)} kg vol.',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: FormioColors.textSecondary),
                      ),
                      trailing: Text('${Fmt.kgPrecise(x.mejorPesoKg)} kg',
                          style: FormioText.mono(size: 14, weight: FontWeight.w700)),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
