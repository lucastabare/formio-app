import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../../weight/presentation/measurements_tab.dart';
import '../../weight/presentation/weight_entry_sheet.dart';
import '../domain/dashboard.dart';
import 'dashboard_providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(dashboardProvider);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(dashboardProvider.future),
      child: state.when(
        loading: () => const AsyncStateView.loading(),
        error: (e, _) => ListView(children: [
          const SizedBox(height: 120),
          AsyncStateView.error(message: '$e', onRetry: () => ref.invalidate(dashboardProvider)),
        ]),
        data: (d) => _HomeContent(d),
      ),
    );
  }
}

class _HomeContent extends StatelessWidget {
  const _HomeContent(this.d);
  final Dashboard d;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(FormioSpace.lg, FormioSpace.lg, FormioSpace.lg, 96),
      children: [
        Text(Fmt.weekdayDayMonth(d.fecha), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: FormioSpace.md),
        MetallicButton(
          key: const Key('home.register'),
          icon: Icons.add,
          label: 'Registrar',
          onPressed: () => showRegisterSheet(context, lastKg: d.pesoKg),
        ),
        const SizedBox(height: FormioSpace.lg),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _WeightTodayCard(d)),
            const SizedBox(width: FormioSpace.md),
            Expanded(child: _KcalCard(d)),
          ],
        ),
        const SizedBox(height: FormioSpace.md),
        _RoutineCard(d),
        const SizedBox(height: FormioSpace.md),
        _StreakAndProgress(d),
        const SectionTitle('Últimos 30 días'),
        FormioCard(
          padding: const EdgeInsets.fromLTRB(FormioSpace.sm, FormioSpace.lg, FormioSpace.lg, FormioSpace.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(left: FormioSpace.sm, bottom: FormioSpace.sm),
                child: PillarChip(pillar: Pillar.weight, label: 'Peso · media 7 días'),
              ),
              WeightChart(
                height: 180,
                daily: [for (final t in d.tendencia30Dias) DayValue(t.fecha, t.pesoKg)],
                movingAverage: [for (final t in d.tendencia30Dias) DayValue(t.fecha, t.mediaMovil7)],
              ),
              const SizedBox(height: FormioSpace.md),
              const Padding(
                padding: EdgeInsets.only(left: FormioSpace.sm, bottom: FormioSpace.sm),
                child: PillarChip(pillar: Pillar.meals, label: 'Kcal por día'),
              ),
              KcalBarChart(
                days: [for (final t in d.tendencia30Dias) DayValue(t.fecha, t.kcal)],
                goal: d.kcalObjetivo,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WeightTodayCard extends StatelessWidget {
  const _WeightTodayCard(this.d);
  final Dashboard d;

  @override
  Widget build(BuildContext context) {
    Widget delta(String label, double? v) => Row(
          children: [
            Expanded(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: FormioColors.textSecondary)),
            ),
            Text(
              v == null ? '—' : Fmt.delta(v),
              style: FormioText.mono(
                size: 12,
                color: v == null ? FormioColors.textDisabled : (v <= 0 ? FormioColors.success : FormioColors.redHighlight),
              ),
            ),
          ],
        );
    return FormioCard(
      accent: Pillar.weight.color,
      onTap: () => context.go(Routes.weight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Pillar.weight.icon, size: 16, color: Pillar.weight.color),
            const SizedBox(width: 6),
            const Text('Peso', style: TextStyle(fontSize: 13, color: FormioColors.textSecondary)),
          ]),
          const SizedBox(height: FormioSpace.sm),
          FittedBox(child: MonoValue(Fmt.kg(d.pesoKg), unit: 'kg', size: 28, color: FormioColors.weight)),
          if (!d.pesoCargadoHoy)
            const Text('Falta el de hoy', style: TextStyle(fontSize: 11, color: FormioColors.meals)),
          const SizedBox(height: FormioSpace.sm),
          delta('vs ayer', d.deltaVsAyer),
          const SizedBox(height: 2),
          delta('vs semana', d.deltaVsSemana),
        ],
      ),
    );
  }
}

class _KcalCard extends StatelessWidget {
  const _KcalCard(this.d);
  final Dashboard d;

  @override
  Widget build(BuildContext context) {
    final consumed = d.kcalConsumidas ?? 0;
    final goal = d.kcalObjetivo ?? 0;
    return FormioCard(
      accent: Pillar.meals.color,
      onTap: () => context.go(Routes.meals),
      child: Column(
        children: [
          ProgressRing(
            value: consumed,
            max: goal,
            color: Pillar.meals.color,
            size: 104,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(Fmt.integer(consumed), style: FormioText.mono(size: 20, weight: FontWeight.w700)),
                Text('/ ${goal > 0 ? Fmt.integer(goal) : '—'} kcal',
                    style: FormioText.mono(size: 10, color: FormioColors.textSecondary)),
              ],
            ),
          ),
          const SizedBox(height: FormioSpace.sm),
          Text(
            'Proteína ${Fmt.integer(d.proteinaG ?? 0)} / ${Fmt.integer(d.proteinaObjetivoG)} g',
            style: FormioText.mono(size: 11, color: FormioColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _RoutineCard extends StatelessWidget {
  const _RoutineCard(this.d);
  final Dashboard d;

  @override
  Widget build(BuildContext context) {
    final r = d.rutina;
    final title = r.esDescanso
        ? 'Día de descanso'
        : (r.nombre ?? (r.tipoDia == 'cardio' ? 'Cardio' : 'Rutina ${r.codigo ?? ''}'));
    return FormioCard(
      accent: Pillar.training.color,
      onTap: () => context.go(Routes.gym),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Pillar.training.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(FormioRadii.md),
            ),
            child: r.codigo != null && !r.esDescanso
                ? Text(r.codigo!.length > 2 ? r.codigo!.substring(0, 1) : r.codigo!,
                    style: const TextStyle(
                        fontFamily: FormioFonts.display, fontWeight: FontWeight.w700, color: FormioColors.training))
                : Icon(r.esDescanso ? Icons.self_improvement : Pillar.training.icon, color: Pillar.training.color),
          ),
          const SizedBox(width: FormioSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Rutina de hoy', style: TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
                Text(title, style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
          ),
          if (r.completada)
            const Row(children: [
              Icon(Icons.check_circle, color: FormioColors.success, size: 20),
              SizedBox(width: 4),
              Text('Hecha', style: TextStyle(color: FormioColors.success)),
            ])
          else if (!r.esDescanso)
            FilledButton(
              key: const Key('home.startRoutine'),
              onPressed: () => context.push('${Routes.gymSession}?start=1'),
              child: const Text('Empezar'),
            ),
        ],
      ),
    );
  }
}

class _StreakAndProgress extends StatelessWidget {
  const _StreakAndProgress(this.d);
  final Dashboard d;

  @override
  Widget build(BuildContext context) {
    final pct = (d.progresoObjetivoPct ?? 0).clamp(0, 100) / 100;
    return Row(
      children: [
        Expanded(
          child: FormioCard(
            child: Row(
              children: [
                const Icon(Icons.local_fire_department_rounded, color: FormioColors.training, size: 28),
                const SizedBox(width: FormioSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: MonoValue('${d.rachaActual}', unit: d.rachaActual == 1 ? 'día' : 'días', size: 22),
                      ),
                      Text('Racha · mejor ${d.rachaMejor}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, color: FormioColors.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: FormioSpace.md),
        Expanded(
          child: FormioCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: MonoValue(Fmt.kg(d.kgBajados), unit: 'kg bajados', size: 22),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(value: pct.toDouble(), minHeight: 6),
                ),
                const SizedBox(height: 4),
                Text('${Fmt.integer(d.progresoObjetivoPct ?? 0)}% del objetivo',
                    style: const TextStyle(fontSize: 11, color: FormioColors.textSecondary)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Hoja "+ Registrar": peso, comida, medición o entrenamiento.
Future<void> showRegisterSheet(BuildContext context, {double? lastKg}) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (ctx) {
      Widget option(Pillar p, String title, String subtitle, VoidCallback onTap, {IconData? icon}) => ListTile(
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: p.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(FormioRadii.sm),
              ),
              child: Icon(icon ?? p.icon, color: p.color),
            ),
            title: Text(title),
            subtitle: Text(subtitle, style: const TextStyle(color: FormioColors.textSecondary, fontSize: 12)),
            onTap: () {
              Navigator.pop(ctx);
              onTap();
            },
          );
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: FormioSpace.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              option(Pillar.weight, 'Peso', 'Carga rápida', () => showWeightEntrySheet(context, lastKg: lastKg)),
              option(Pillar.meals, 'Comida', 'Del catálogo o con texto libre', () => context.push(Routes.mealsAdd)),
              option(Pillar.weight, 'Medición', 'Cintura, cuello, cadera…', () => showMeasurementSheet(context),
                  icon: Icons.straighten),
              option(Pillar.training, 'Entrenamiento', 'Rutina de hoy', () => context.push(Routes.gymSession)),
            ],
          ),
        ),
      );
    },
  );
}
