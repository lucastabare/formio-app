import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/formio_symbols.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/formio_app_bar.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../../auth/presentation/session_controller.dart';
import '../../gym/presentation/gym_providers.dart';
import '../../gym/presentation/history_screens.dart';
import '../../weight/domain/weight.dart';
import '../../weight/presentation/weight_providers.dart';
import '../domain/account.dart';
import 'account_providers.dart';
import 'excluded_foods_sheet.dart';
import 'initial_weight_sheet.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(excludedFoodsProvider);
        ref.invalidate(achievementsProvider);
        ref.invalidate(streakProvider);
        ref.invalidate(weightOverviewProvider);
        ref.invalidate(measurementsProvider);
        ref.invalidate(profileProvider);
        await ref.read(profileProvider.future);
      },
      child: profile.when(
        loading: () => const AsyncStateView.loading(),
        error: (e, _) => ListView(children: [
          const SizedBox(height: 120),
          AsyncStateView.error(message: '$e', onRetry: () => ref.invalidate(profileProvider)),
        ]),
        data: (p) => ListView(
          key: const Key('account.list'),
          padding: kPagePadding,
          children: [
            _MyDataCard(p),
            const SectionTitle('Valores calculados'),
            _CalculatedGrid(p.calculados),
            const SectionTitle('Progreso'),
            _ProgressCard(p),
            const SizedBox(height: FormioSpace.md),
            const _ProgressCharts(),
            const SectionTitle('Rachas y logros'),
            const _StreakAndAchievements(),
            const SectionTitle('Alimentos que no como'),
            const _ExcludedFoodsCard(),
            const SizedBox(height: FormioSpace.xxl),
            OutlinedButton.icon(
              key: const Key('account.logout'),
              icon: const Icon(Sym.logout, color: FormioColors.redHighlight),
              label: const Text('Cerrar sesión'),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Cerrar sesión'),
                    content: const Text('Vas a tener que volver a ingresar con tu email y contraseña.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salir')),
                    ],
                  ),
                );
                if (ok == true) await ref.read(sessionControllerProvider.notifier).logout();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MyDataCard extends StatelessWidget {
  const _MyDataCard(this.p);
  final Perfil p;

  @override
  Widget build(BuildContext context) {
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Expanded(flex: 2, child: Text(k, style: const TextStyle(color: FormioColors.textSecondary, fontSize: 14))),
              const SizedBox(width: FormioSpace.md),
              Expanded(flex: 3, child: Text(v, textAlign: TextAlign.right, style: FormioText.mono(size: 13))),
            ],
          ),
        );
    return FormioCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('Mis datos', style: Theme.of(context).textTheme.titleMedium),
              const Spacer(),
              TextButton.icon(
                key: const Key('account.edit'),
                onPressed: () => context.push(Routes.accountProfile),
                icon: const Icon(Sym.edit, size: 16),
                label: const Text('Editar'),
              ),
            ],
          ),
          row('Edad', p.edad == null ? '—' : '${p.edad} años'),
          row('Altura', p.alturaCm == null ? '—' : '${Fmt.integer(p.alturaCm)} cm'),
          row('Sexo', p.sexo?.label ?? '—'),
          row('Actividad', p.nivelActividad?.label ?? '—'),
          row('Objetivo', p.pesoObjetivoKg == null ? '—' : '${Fmt.kg(p.pesoObjetivoKg)} kg'),
          row('Ritmo', p.ritmoObjetivoKgSemana == null ? '—' : '${Fmt.dec(p.ritmoObjetivoKgSemana)} kg/sem'),
          row('Gym', '${p.diasGym.map((d) => d.corto).join(' ')}${p.horaGym != null ? ' · ${p.horaGym}' : ''}'),
          row('Cardio', p.diaCardio?.label ?? '—'),
          row('Peso hasta', p.horaLimitePeso ?? '—'),
          row('Cinta en la daily',
              p.tieneCinta ? '${p.diasDaily.map((d) => d.corto).join(' ')} · ${p.horaDaily}' : 'No'),
        ],
      ),
    );
  }
}

class _CalculatedGrid extends StatelessWidget {
  const _CalculatedGrid(this.c);
  final Calculados c;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('IMC', Fmt.dec(c.imc), c.categoriaImc ?? ''),
      ('TMB', Fmt.integer(c.tmbKcal), 'kcal/día'),
      ('TDEE', Fmt.integer(c.tdeeKcal), 'kcal/día'),
      ('Kcal objetivo', Fmt.integer(c.kcalObjetivo), 'kcal/día'),
      ('Proteína', Fmt.integer(c.proteinaObjetivoG), 'g/día'),
      ('% grasa', c.porcentajeGrasa == null ? '—' : Fmt.dec(c.porcentajeGrasa), 'US Navy'),
    ];
    return EqualGrid(
      children: [
        for (final (k, v, u) in items)
          FormioCard(
            padding: const EdgeInsets.all(FormioSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(k, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
                const SizedBox(height: FormioSpace.xs),
                ScaleDown(child: Text(v, style: FormioText.mono(size: 20, weight: FontWeight.w700))),
                const SizedBox(height: FormioSpace.xs),
                Text(u,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, color: FormioColors.textDisabled)),
              ],
            ),
          ),
      ],
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard(this.p);
  final Perfil p;

  @override
  Widget build(BuildContext context) {
    final c = p.calculados;
    final pct = ((c.progresoObjetivoPct ?? 0).clamp(0, 100)) / 100;
    return FormioCard(
      accent: Pillar.weight.color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Bajaste', style: TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
                    MonoValue(Fmt.kg(c.kgBajados), unit: 'kg', size: 32, color: FormioColors.weight),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${Fmt.integer(c.progresoObjetivoPct ?? 0)}%',
                      style: FormioText.mono(size: 22, weight: FontWeight.w700, color: FormioColors.redHighlight)),
                  const Text('al objetivo', style: TextStyle(fontSize: 11, color: FormioColors.textSecondary)),
                ],
              ),
            ],
          ),
          const SizedBox(height: FormioSpace.md),
          GradientProgressBar(value: pct.toDouble(), height: 8),
          const SizedBox(height: FormioSpace.sm),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ScaleDown(
                      child: Text('Inicial ${Fmt.kg(c.pesoInicialKg)} kg',
                          style: FormioText.mono(size: 12, color: FormioColors.textSecondary)),
                    ),
                    if (c.fechaPesoInicial != null || c.pesoInicialManual)
                      Text(
                        [
                          if (c.fechaPesoInicial != null) Fmt.dateShort(c.fechaPesoInicial!),
                          if (c.pesoInicialManual) 'manual',
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FormioText.mono(size: 11, color: FormioColors.textDisabled),
                      ),
                  ],
                ),
              ),
              TextButton.icon(
                key: const Key('account.initialWeight'),
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: () => showInitialWeightSheet(context, c),
                icon: const Icon(Sym.edit, size: 16),
                label: const Text('Editar'),
              ),
            ],
          ),
          const SizedBox(height: FormioSpace.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final t in [
                'Actual ${Fmt.kg(c.pesoActualKg)}',
                'Mín. ${Fmt.kg(c.pesoMinimoKg)}',
                'Faltan ${Fmt.kg(c.kgParaObjetivo)}',
              ])
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(t, style: FormioText.mono(size: 11, color: FormioColors.textSecondary)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _Chart { peso, medidas, cargas }

class _ProgressCharts extends ConsumerStatefulWidget {
  const _ProgressCharts();

  @override
  ConsumerState<_ProgressCharts> createState() => _ProgressChartsState();
}

class _ProgressChartsState extends ConsumerState<_ProgressCharts> {
  _Chart _chart = _Chart.peso;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<_Chart>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: _Chart.peso, label: Text('Peso')),
            ButtonSegment(value: _Chart.medidas, label: Text('Medidas')),
            ButtonSegment(value: _Chart.cargas, label: Text('Cargas')),
          ],
          selected: {_chart},
          onSelectionChanged: (s) => setState(() => _chart = s.first),
        ),
        const SizedBox(height: FormioSpace.md),
        switch (_chart) {
          _Chart.peso => _weight(),
          _Chart.medidas => _measures(),
          _Chart.cargas => _loads(),
        },
      ],
    );
  }

  Widget _chartCard(Widget child) => FormioCard(
        padding: const EdgeInsets.fromLTRB(FormioSpace.sm, FormioSpace.lg, FormioSpace.lg, FormioSpace.sm),
        child: child,
      );

  Widget _weight() {
    final o = ref.watch(weightOverviewProvider);
    return o.when(
      loading: () => const SizedBox(height: 220, child: AsyncStateView.loading()),
      error: (e, _) => AsyncStateView.error(message: '$e'),
      data: (o) => _chartCard(WeightChart(
        daily: [for (final d in o.diario) DayValue(d.fecha, d.pesoKg)],
        movingAverage: [for (final d in o.diario) DayValue(d.fecha, d.mediaMovil7)],
        goalKg: o.pesoObjetivoKg,
      )),
    );
  }

  Widget _measures() {
    final m = ref.watch(measurementsProvider);
    return m.when(
      loading: () => const SizedBox(height: 180, child: AsyncStateView.loading()),
      error: (e, _) => AsyncStateView.error(message: '$e'),
      data: (items) => _chartCard(Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(left: FormioSpace.sm, bottom: FormioSpace.sm),
            child: PillarChip(pillar: Pillar.weight, label: 'Cintura (cm)'),
          ),
          SimpleLineChart(
            color: Pillar.weight.color,
            unit: 'cm',
            points: [for (final x in items) DayValue(x.fecha, Medida.cintura.of(x))],
          ),
        ],
      )),
    );
  }

  Widget _loads() {
    final plan = ref.watch(planProvider).value;
    final exercises = plan?.ejerciciosConCatalogo ?? const [];
    if (exercises.isEmpty) {
      return const AsyncStateView.empty(message: 'Generá un plan en Gym para ver tus cargas.', icon: Sym.showChart);
    }
    final selected = ref.watch(selectedLoadExerciseProvider) ?? exercises.first.ejercicioId!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: selected,
          isExpanded: true,
          dropdownColor: FormioColors.surface,
          items: [
            for (final e in exercises) DropdownMenuItem(value: e.ejercicioId, child: Text(e.nombre)),
          ],
          onChanged: (v) => ref.read(selectedLoadExerciseProvider.notifier).set(v),
        ),
        ExerciseProgressBody(history: ref.watch(exerciseHistoryProvider(selected))),
      ],
    );
  }
}

class _StreakAndAchievements extends ConsumerWidget {
  const _StreakAndAchievements();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streak = ref.watch(streakProvider).value;
    final logros = ref.watch(achievementsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FormioCard(
          child: Row(
            children: [
              const Icon(Sym.localFireDepartment, color: FormioColors.training, size: 32),
              const SizedBox(width: FormioSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Racha de gym', style: TextStyle(color: FormioColors.textSecondary, fontSize: 12)),
                    MonoValue('${streak?.actual ?? '—'}', unit: 'días', size: 24),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text('Mejor', style: TextStyle(color: FormioColors.textSecondary, fontSize: 12)),
                  Text('${streak?.mejor ?? '—'}', style: FormioText.mono(size: 20, weight: FontWeight.w700)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: FormioSpace.sm),
        logros.when(
          loading: () => const SizedBox(height: 60, child: AsyncStateView.loading()),
          error: (e, _) => AsyncStateView.error(message: '$e'),
          data: (list) => list.isEmpty
              ? const AsyncStateView.empty(
                  message: 'Tus logros aparecen al bajar cada kilo y en cada nuevo mínimo.',
                  icon: Sym.emojiEvents)
              : FormioCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final l in list.take(5)) AchievementTile(l),
                      if (list.length > 5)
                        TextButton(
                          onPressed: () => context.push(Routes.accountAchievements),
                          child: Text('Ver los ${list.length} logros'),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class AchievementTile extends StatelessWidget {
  const AchievementTile(this.l, {super.key});
  final Logro l;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(
        l.tipo == 'nuevoMinimo' ? Sym.trendingDown : Sym.emojiEvents,
        color: l.tipo == 'nuevoMinimo' ? FormioColors.weight : FormioColors.meals,
      ),
      title: Text(l.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15)),
      // La fecha va debajo (no a la derecha) para dejarle todo el ancho al texto.
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (l.descripcion != null)
            Text(l.descripcion!,
                maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: FormioColors.textSecondary)),
          if (l.fecha != null)
            Text(Fmt.dateShort(l.fecha!), style: FormioText.mono(size: 11, color: FormioColors.textDisabled)),
        ],
      ),
    );
  }
}

class _ExcludedFoodsCard extends ConsumerWidget {
  const _ExcludedFoodsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(excludedFoodsProvider);
    return FormioCard(
      accent: Pillar.meals.color,
      onTap: () => showExcludedFoodsSheet(context, state.value ?? const []),
      child: state.when(
        loading: () => const SizedBox(height: 40, child: AsyncStateView.loading()),
        error: (e, _) => Text('$e', style: const TextStyle(color: FormioColors.redHighlight)),
        data: (list) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (list.isEmpty)
              const Text('Ninguno. Tocá para agregar.', style: TextStyle(color: FormioColors.textSecondary))
            else
              Wrap(
                spacing: FormioSpace.sm,
                runSpacing: FormioSpace.sm,
                children: [
                  for (final a in list)
                    Chip(
                      label: Text(a.excepciones.isEmpty ? a.nombre : '${a.nombre} (salvo ${a.excepciones.join(', ')})'),
                    ),
                ],
              ),
            const SizedBox(height: FormioSpace.sm),
            const Text('La IA los tiene en cuenta al estimar comidas y en el Coach.',
                style: TextStyle(fontSize: 11, color: FormioColors.textDisabled)),
          ],
        ),
      ),
    );
  }
}

/// Lista completa de logros.
class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(achievementsProvider);
    return Scaffold(
      appBar: const FormioAppBar(title: 'Logros'),
      body: state.when(
        loading: () => const AsyncStateView.loading(),
        error: (e, _) => AsyncStateView.error(message: '$e', onRetry: () => ref.invalidate(achievementsProvider)),
        data: (list) => ListView(children: [for (final l in list) AchievementTile(l)]),
      ),
    );
  }
}
