import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/formio_symbols.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../../weight/presentation/measurements_tab.dart';
import '../../weight/presentation/weight_entry_sheet.dart';
import '../domain/dashboard.dart';
import 'dashboard_providers.dart';
import '../../treadmill/domain/treadmill.dart';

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
    const gap = SizedBox(height: FormioSpace.gap);
    return ListView(
      key: const Key('home.list'),
      padding: kPagePadding,
      children: [
        Text(Fmt.weekdayDayMonth(d.fecha),
            maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: FormioSpace.md),
        MetallicButton(
          key: const Key('home.register'),
          icon: Sym.add,
          label: 'Registrar',
          onPressed: () => showRegisterSheet(context, lastKg: d.pesoKg),
        ),
        const SizedBox(height: FormioSpace.lg),
        _CardRow(left: _WeightTodayCard(d), right: _KcalCard(d)),
        gap,
        if (d.cinta case final c? when c.tieneCinta) ...[
          TreadmillDailyCard(c),
          gap,
        ],
        _RoutineCard(d),
        gap,
        _CardRow(left: _StreakCard(d), right: _ProgressCard(d)),
        const SectionTitle('Últimos 30 días'),
        FormioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PillarChip(pillar: Pillar.weight, label: 'Peso · media 7 días'),
              const SizedBox(height: FormioSpace.md),
              WeightChart(
                key: const Key('home.weightChart'),
                height: 180,
                daily: [for (final t in d.tendencia30Dias) DayValue(t.fecha, t.pesoKg)],
                movingAverage: [for (final t in d.tendencia30Dias) DayValue(t.fecha, t.mediaMovil7)],
              ),
              const SizedBox(height: FormioSpace.lg),
              const PillarChip(pillar: Pillar.meals, label: 'Kcal por día'),
              const SizedBox(height: FormioSpace.md),
              KcalBarChart(
                key: const Key('home.kcalChart'),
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

/// Dos tarjetas lado a lado con el mismo alto (el de la más alta) y un
/// mínimo común, para que la grilla de Inicio quede pareja.
class _CardRow extends StatelessWidget {
  const _CardRow({required this.left, required this.right});
  final Widget left;
  final Widget right;

  static const minHeight = 136.0;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: minHeight),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: left),
            const SizedBox(width: FormioSpace.gap),
            Expanded(child: right),
          ],
        ),
      ),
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
                  style: const TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
            ),
            Text(
              v == null ? '—' : Fmt.delta(v),
              maxLines: 1,
              style: FormioText.mono(
                size: 12,
                color: v == null ? FormioColors.textDisabled : (v <= 0 ? FormioColors.success : FormioColors.redHighlight),
              ),
            ),
          ],
        );
    return FormioCard(
      key: const Key('home.weight'),
      accent: Pillar.weight.color,
      onTap: () => context.go(Routes.weight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardHeader(icon: Pillar.weight.icon, label: 'Peso', color: Pillar.weight.color),
          const SizedBox(height: FormioSpace.sm),
          ScaleDown(child: MonoValue(Fmt.kg(d.pesoKg), unit: 'kg', size: 28, color: FormioColors.weight)),
          if (!d.pesoCargadoHoy)
            const Text('Falta el de hoy',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: FormioColors.meals)),
          const Spacer(),
          const SizedBox(height: FormioSpace.sm),
          delta('vs ayer', d.deltaVsAyer),
          const SizedBox(height: FormioSpace.xs),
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
      key: const Key('home.kcal'),
      accent: Pillar.meals.color,
      onTap: () => context.go(Routes.meals),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardHeader(icon: Pillar.meals.icon, label: 'Kcal', color: Pillar.meals.color),
          const SizedBox(height: FormioSpace.sm),
          // El anillo se achica si la tarjeta es angosta (teléfonos de 320 dp):
          // media pantalla menos márgenes, separación, padding y franja de color.
          Center(
            child: ProgressRing(
              value: consumed,
              max: goal,
              color: Pillar.meals.color,
              size: math.min(96.0, (MediaQuery.sizeOf(context).width - 2 * FormioSpace.page - FormioSpace.gap) / 2 - 2 * FormioSpace.card - 4),
              stroke: 8,
              // El texto va dentro del cuadrado inscripto en el anillo (lado ≈ 0,7 del
              // diámetro interno) para no tocar el trazo.
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: ScaleDown(
                  alignment: Alignment.center,
                  child: Column(
                    key: const Key('home.kcal.ringText'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(Fmt.integer(consumed), style: FormioText.mono(size: 20, weight: FontWeight.w700)),
                      Text('de ${goal > 0 ? Fmt.integer(goal) : '—'}',
                          style: FormioText.mono(size: 11, color: FormioColors.textSecondary)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const Spacer(),
          const SizedBox(height: FormioSpace.sm),
          ScaleDown(
            key: const Key('home.protein'),
            child: Text.rich(
              TextSpan(children: [
                const TextSpan(text: 'Proteína ', style: TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
                TextSpan(
                  text: '${Fmt.integer(d.proteinaG ?? 0)} / ${Fmt.integer(d.proteinaObjetivoG)} g',
                  style: FormioText.mono(size: 12),
                ),
              ]),
              maxLines: 1,
              softWrap: false,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Cinta en la daily": objetivo de hoy y "Empezar".
class TreadmillDailyCard extends StatelessWidget {
  const TreadmillDailyCard(this.c, {super.key});
  final CintaDashboard c;

  @override
  Widget build(BuildContext context) {
    final o = c.objetivo;
    final hecho = o == null ? 0.0 : (c.minutosHechos / o.minutos).clamp(0.0, 1.0);
    return FormioCard(
      key: const Key('home.treadmill'),
      accent: FormioColors.treadmill,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const FormioIcon(FormioIcons.treadmill, filled: true, color: FormioColors.treadmill, size: 20),
              const SizedBox(width: FormioSpace.sm),
              Expanded(child: Text('Cinta en la daily', style: Theme.of(context).textTheme.titleMedium)),
              Text(
                c.esDiaDaily ? (c.horaDaily ?? '') : 'hoy sin daily',
                style: FormioText.mono(size: 12, color: FormioColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: FormioSpace.md),
          if (o != null)
            Row(
              children: [
                Expanded(child: _Goal(label: 'Minutos', value: '${o.minutos}', unit: 'min')),
                Expanded(
                  child: _Goal(
                    label: 'Velocidad',
                    value: o.velocidadMinKmh == o.velocidadMaxKmh
                        ? Fmt.dec(o.velocidadMinKmh)
                        : '${Fmt.dec(o.velocidadMinKmh)}–${Fmt.dec(o.velocidadMaxKmh)}',
                    unit: 'km/h',
                  ),
                ),
                Expanded(
                  child: _Goal(
                    label: 'Inclinación',
                    value: o.inclinacionMinPct == o.inclinacionMaxPct
                        ? Fmt.dec(o.inclinacionMinPct)
                        : '${Fmt.dec(o.inclinacionMinPct)}–${Fmt.dec(o.inclinacionMaxPct)}',
                    unit: '%',
                  ),
                ),
              ],
            ),
          if (c.minutosHechos > 0) ...[
            const SizedBox(height: FormioSpace.md),
            GradientProgressBar(value: hecho, height: 6),
            const SizedBox(height: 4),
            Text(
              c.cumplido
                  ? '¡Hecho! ${Fmt.integer(c.minutosHechos)} min · ${Fmt.integer(c.kcal)} kcal'
                  : '${Fmt.integer(c.minutosHechos)} de ${o?.minutos ?? '—'} min',
              style: FormioText.mono(size: 12, color: c.cumplido ? FormioColors.success : FormioColors.textSecondary),
            ),
          ],
          const SizedBox(height: FormioSpace.md),
          MetallicButton(
            key: const Key('home.treadmillStart'),
            icon: Sym.playArrow,
            label: c.cumplido ? 'Caminar otra vez' : 'Empezar',
            onPressed: () => context.push(Routes.treadmillSession),
          ),
        ],
      ),
    );
  }
}

class _Goal extends StatelessWidget {
  const _Goal({required this.label, required this.value, required this.unit});
  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) => Padding(
        // Hueco a la derecha para que el valor no toque la columna siguiente.
        padding: const EdgeInsets.only(right: FormioSpace.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: FormioColors.textSecondary, fontSize: 12)),
            const SizedBox(height: 2),
            ScaleDown(child: MonoValue(value, unit: unit, size: 18)),
          ],
        ),
      );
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
      key: const Key('home.routine'),
      accent: Pillar.training.color,
      onTap: () => context.go(Routes.gym),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Pillar.training.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(FormioRadii.md),
            ),
            child: r.codigo != null && !r.esDescanso
                ? Text(r.codigo!.length > 2 ? r.codigo!.substring(0, 1) : r.codigo!,
                    style: const TextStyle(
                        fontFamily: FormioFonts.display, fontWeight: FontWeight.w700, fontSize: 20, color: FormioColors.training))
                : Icon(r.esDescanso ? Sym.selfImprovement : Pillar.training.icon, color: Pillar.training.color),
          ),
          const SizedBox(width: FormioSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Rutina de hoy',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
                const SizedBox(height: 2),
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
          ),
          const SizedBox(width: FormioSpace.sm),
          if (r.completada)
            const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(SymFilled.checkCircle, color: FormioColors.success, size: 20),
              SizedBox(width: FormioSpace.xs),
              Text('Hecha', style: TextStyle(color: FormioColors.success)),
            ])
          else if (!r.esDescanso)
            FilledButton(
              key: const Key('home.startRoutine'),
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: FormioSpace.lg)),
              onPressed: () => context.push('${Routes.gymSession}?start=1'),
              child: const Text('Empezar'),
            ),
        ],
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard(this.d);
  final Dashboard d;

  @override
  Widget build(BuildContext context) {
    return FormioCard(
      key: const Key('home.streak'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const CardHeader(icon: FormioIcons.streak, label: 'Racha', color: FormioColors.training, filled: true),
          const SizedBox(height: FormioSpace.sm),
          ScaleDown(child: MonoValue('${d.rachaActual}', unit: d.rachaActual == 1 ? 'día' : 'días', size: 28)),
          const Spacer(),
          const SizedBox(height: FormioSpace.sm),
          Text.rich(
            TextSpan(children: [
              const TextSpan(text: 'Mejor ', style: TextStyle(color: FormioColors.textSecondary)),
              TextSpan(text: '${d.rachaMejor}', style: FormioText.mono(size: 12)),
            ]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard(this.d);
  final Dashboard d;

  @override
  Widget build(BuildContext context) {
    final pct = (d.progresoObjetivoPct ?? 0).clamp(0, 100) / 100;
    return FormioCard(
      key: const Key('home.progress'),
      onTap: () => context.go(Routes.weight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardHeader(icon: Sym.trendingDown, label: 'Bajaste', color: Pillar.weight.color),
          const SizedBox(height: FormioSpace.sm),
          ScaleDown(child: MonoValue(Fmt.kg(d.kgBajados), unit: 'kg', size: 28)),
          const Spacer(),
          const SizedBox(height: FormioSpace.sm),
          GradientProgressBar(value: pct.toDouble(), height: 6),
          const SizedBox(height: FormioSpace.xs),
          Text('${Fmt.integer(d.progresoObjetivoPct ?? 0)} % del objetivo',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
        ],
      ),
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
                  icon: Sym.straighten),
              option(Pillar.training, 'Entrenamiento', 'Rutina de hoy', () => context.push(Routes.gymSession)),
            ],
          ),
        ),
      );
    },
  );
}
