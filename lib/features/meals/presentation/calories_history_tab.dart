import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../domain/meals.dart';
import 'meals_providers.dart';

/// Historial de calorías: consumidas vs objetivo y quemadas, 7 o 30 días.
class CaloriesHistoryTab extends ConsumerWidget {
  const CaloriesHistoryTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(caloriesRangeProvider);
    final state = ref.watch(caloriesHistoryProvider);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(caloriesHistoryProvider.future),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(FormioSpace.lg, FormioSpace.md, FormioSpace.lg, 96),
        children: [
          SectionTitle(
            'Calorías por día',
            trailing: SegmentedButton<CaloriesRange>(
              key: const Key('calories.range'),
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: [for (final r in CaloriesRange.values) ButtonSegment(value: r, label: Text(r.label))],
              selected: {range},
              onSelectionChanged: (s) => ref.read(caloriesRangeProvider.notifier).set(s.first),
            ),
          ),
          state.when(
            loading: () => const SizedBox(height: 260, child: AsyncStateView.loading()),
            error: (e, _) => AsyncStateView.error(message: '$e', onRetry: () => ref.invalidate(caloriesHistoryProvider)),
            data: (h) => _Content(h),
          ),
        ],
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content(this.h);
  final HistorialCalorias h;

  @override
  Widget build(BuildContext context) {
    final goal = h.promedioKcalObjetivo ?? h.dias.map((d) => d.kcalObjetivo).whereType<double>().lastOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FormioCard(
          padding: const EdgeInsets.fromLTRB(FormioSpace.sm, FormioSpace.lg, FormioSpace.lg, FormioSpace.sm),
          child: Column(
            children: [
              CaloriesHistoryChart(
                key: const Key('calories.chart'),
                days: [
                  for (final d in h.dias) CaloriesDay(d.fecha, consumed: d.kcalConsumidas, burned: d.kcalQuemadas),
                ],
                goal: goal,
              ),
              const SizedBox(height: FormioSpace.sm),
              const _Legend(),
            ],
          ),
        ),
        const SizedBox(height: FormioSpace.md),
        Row(
          children: [
            Expanded(
              child: _Stat(
                key: const Key('calories.average'),
                label: 'Promedio del período',
                value: Fmt.integer(h.promedioKcalConsumidas),
                unit: 'kcal/día',
                color: FormioColors.meals,
                footer: h.diasConRegistro == 0
                    ? 'sin comidas cargadas'
                    : 'en ${h.diasConRegistro} ${h.diasConRegistro == 1 ? 'día' : 'días'} con registro',
              ),
            ),
            const SizedBox(width: FormioSpace.md),
            Expanded(
              child: _Stat(
                key: const Key('calories.withinGoal'),
                label: 'Días dentro del objetivo',
                value: '${h.diasDentroDelObjetivo}',
                unit: 'de ${h.diasConRegistro}',
                color: FormioColors.success,
                footer: 'kcal netas ≤ objetivo',
              ),
            ),
          ],
        ),
        const SizedBox(height: FormioSpace.md),
        Row(
          children: [
            Expanded(
              child: _Stat(
                label: 'Quemadas (prom.)',
                value: Fmt.integer(h.promedioKcalQuemadas),
                unit: 'kcal',
                color: FormioColors.training,
              ),
            ),
            const SizedBox(width: FormioSpace.md),
            Expanded(
              child: _Stat(
                label: 'Balance (prom.)',
                value: h.promedioBalanceKcal == null
                    ? '—'
                    : '${h.promedioBalanceKcal! > 0 ? '+' : h.promedioBalanceKcal! < 0 ? '−' : ''}${Fmt.integer(h.promedioBalanceKcal!.abs())}',
                unit: 'kcal',
                color: (h.promedioBalanceKcal ?? 0) <= 0 ? FormioColors.success : FormioColors.redHighlight,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget item(Color c, String t, {bool line = false}) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: line ? 14 : 8, height: line ? 1.5 : 8, color: c),
            const SizedBox(width: 6),
            Text(t, style: const TextStyle(fontSize: 11, color: FormioColors.textSecondary)),
          ],
        );
    return Wrap(
      spacing: FormioSpace.lg,
      children: [
        item(FormioColors.meals, 'Consumidas'),
        item(FormioColors.training, 'Quemadas'),
        item(FormioColors.textSecondary, 'Objetivo', line: true),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({super.key, required this.label, required this.value, this.unit, this.color, this.footer});
  final String label;
  final String value;
  final String? unit;
  final Color? color;
  final String? footer;

  @override
  Widget build(BuildContext context) => FormioCard(
        padding: const EdgeInsets.all(FormioSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: FormioColors.textSecondary, fontSize: 12)),
            const SizedBox(height: 4),
            FittedBox(child: MonoValue(value, unit: unit, size: 22, color: color)),
            if (footer != null) ...[
              const SizedBox(height: 2),
              Text(footer!, style: const TextStyle(color: FormioColors.textDisabled, fontSize: 11)),
            ],
          ],
        ),
      );
}
