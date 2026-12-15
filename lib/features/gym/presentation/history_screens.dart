import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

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
            ? const AsyncStateView.empty(message: 'Todavía no hay sesiones.', icon: Symbols.fitness_center_rounded)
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

/// Ficha del ejercicio con su animación y la progresión de carga.
class ExerciseProgressScreen extends ConsumerWidget {
  const ExerciseProgressScreen({super.key, required this.ejercicioId, this.nombre});
  final String ejercicioId;
  final String? nombre;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ex = ref.watch(exerciseProvider(ejercicioId));
    final hist = ref.watch(exerciseHistoryProvider(ejercicioId));
    return Scaffold(
      appBar: FormioAppBar(title: nombre ?? ex.value?.nombre ?? 'Ejercicio'),
      body: ListView(
        padding: const EdgeInsets.all(FormioSpace.lg),
        children: [
          ExerciseAnimation(ejercicioId: ejercicioId, imageUrls: ex.value?.imagenes),
          if (ex.value != null) ...[
            const SizedBox(height: FormioSpace.md),
            Wrap(
              spacing: FormioSpace.sm,
              children: [
                if (ex.value!.grupoMuscular != null) PillarChip(pillar: Pillar.training, label: ex.value!.grupoMuscular),
                if (ex.value!.equipamiento != null) Chip(label: Text(ex.value!.equipamiento!)),
              ],
            ),
          ],
          ExerciseProgressBody(history: hist),
          if (ex.value != null && ex.value!.instrucciones.isNotEmpty) ...[
            const SectionTitle('Instrucciones'),
            for (var i = 0; i < ex.value!.instrucciones.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('${i + 1}. ${ex.value!.instrucciones[i]}',
                    style: const TextStyle(color: FormioColors.textSecondary)),
              ),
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
      data: (h) {
        if (h.isEmpty) {
          return const Padding(
            padding: EdgeInsets.only(top: FormioSpace.lg),
            child: AsyncStateView.empty(message: 'Sin sesiones con este ejercicio todavía.', icon: Symbols.show_chart_rounded),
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
              padding: const EdgeInsets.fromLTRB(FormioSpace.sm, FormioSpace.lg, FormioSpace.lg, FormioSpace.sm),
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
                      dense: true,
                      title: Text(Fmt.dateShort(x.fecha), style: FormioText.mono(size: 13)),
                      subtitle: Text(
                        '${x.series ?? '—'} series · ${x.repsTotales ?? '—'} reps · ${Fmt.integer(x.volumenKg)} kg vol.',
                        style: const TextStyle(fontSize: 11, color: FormioColors.textSecondary),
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
