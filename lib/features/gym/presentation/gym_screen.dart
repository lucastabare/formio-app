import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/network/api_client.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/json.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../domain/gym.dart';
import 'gym_providers.dart';
import '../../treadmill/presentation/treadmill_history_tab.dart';

/// Pestañas "Plan" (rutinas y plan semanal) y "Cinta" (historial de la cinta en casa).
class GymScreen extends StatelessWidget {
  const GymScreen({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        initialIndex: initialTab,
        child: const Column(
          children: [
            TabBar(tabs: [Tab(text: 'Plan'), Tab(key: Key('gym.treadmillTab'), text: 'Cinta')]),
            Expanded(child: TabBarView(children: [GymPlanTab(), TreadmillHistoryTab()])),
          ],
        ),
      );
}

class GymPlanTab extends ConsumerWidget {
  const GymPlanTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayRoutineProvider);
    final week = ref.watch(weekPlanProvider);
    final plan = ref.watch(planProvider);
    final streak = ref.watch(streakProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(weekPlanProvider);
        ref.invalidate(planProvider);
        ref.invalidate(streakProvider);
        ref.invalidate(todayRoutineProvider);
        await ref.read(todayRoutineProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(FormioSpace.lg, FormioSpace.lg, FormioSpace.lg, 96),
        children: [
          if (plan.value == null && plan.hasValue)
            _NoPlanCard()
          else ...[
            today.when(
              loading: () => const SizedBox(height: 120, child: AsyncStateView.loading()),
              error: (e, _) => AsyncStateView.error(message: '$e', onRetry: () => ref.invalidate(todayRoutineProvider)),
              data: (r) => _TodayCard(r),
            ),
            const SizedBox(height: FormioSpace.md),
            Row(
              children: [
                Expanded(child: _StreakCard(streak.value)),
                const SizedBox(width: FormioSpace.md),
                Expanded(
                  child: FormioCard(
                    onTap: () => context.push(Routes.gymHistory),
                    child: const Row(
                      children: [
                        Icon(Symbols.history_rounded, color: FormioColors.textSecondary),
                        SizedBox(width: FormioSpace.sm),
                        Expanded(child: Text('Historial')),
                        Icon(Symbols.chevron_right_rounded, color: FormioColors.textDisabled),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SectionTitle('Plan semanal'),
            week.when(
              loading: () => const SizedBox(height: 80, child: AsyncStateView.loading()),
              error: (e, _) => AsyncStateView.error(message: '$e', onRetry: () => ref.invalidate(weekPlanProvider)),
              data: (w) => _WeekStrip(w.dias),
            ),
            if (plan.value != null) ...[
              const SectionTitle('Rutinas del plan'),
              for (final r in plan.value!.rutinas) _RoutineTile(r),
            ],
          ],
        ],
      ),
    );
  }
}

class _NoPlanCard extends ConsumerStatefulWidget {
  @override
  ConsumerState<_NoPlanCard> createState() => _NoPlanCardState();
}

class _NoPlanCardState extends ConsumerState<_NoPlanCard> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return FormioCard(
      accent: Pillar.training.color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Todavía no tenés plan', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: FormioSpace.sm),
          const Text(
            'Cuerpo completo, 3 días por semana, rutinas A/B y bajo impacto. Se adapta semana a semana.',
            style: TextStyle(color: FormioColors.textSecondary),
          ),
          const SizedBox(height: FormioSpace.lg),
          MetallicButton(
            label: 'Generar plan',
            loading: _busy,
            onPressed: () async {
              setState(() => _busy = true);
              try {
                await ref.read(gymActionsProvider).generatePlan();
              } on ApiException catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.userMessage)));
                }
              } finally {
                if (mounted) setState(() => _busy = false);
              }
            },
          ),
        ],
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard(this.r);
  final RutinaDelDia r;

  @override
  Widget build(BuildContext context) {
    return FormioCard(
      accent: Pillar.training.color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const PillarChip(pillar: Pillar.training, label: 'Hoy'),
              const Spacer(),
              if (r.semana != null)
                Text('Semana ${r.semana}${r.faseLabel != null ? ' · ${r.faseLabel}' : ''}',
                    style: const TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
            ],
          ),
          const SizedBox(height: FormioSpace.md),
          Text(r.titulo, style: Theme.of(context).textTheme.headlineSmall),
          if (!r.esDescanso) ...[
            const SizedBox(height: FormioSpace.sm),
            for (final e in r.ejercicios)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    const Icon(Symbols.circle_rounded, fill: 1, size: 5, color: FormioColors.textDisabled),
                    const SizedBox(width: FormioSpace.sm),
                    Expanded(child: Text(e.nombre, style: const TextStyle(fontSize: 13))),
                    Text(e.prescripcion, style: FormioText.mono(size: 12, color: FormioColors.textSecondary)),
                  ],
                ),
              ),
            const SizedBox(height: FormioSpace.md),
            MetallicButton(
              key: const Key('gym.start'),
              icon: Symbols.play_arrow_rounded,
              label: r.sesionId != null ? 'Continuar sesión' : 'Empezar',
              onPressed: () => context.push(r.sesionId != null ? Routes.gymSession : '${Routes.gymSession}?start=1'),
            ),
          ] else
            const Padding(
              padding: EdgeInsets.only(top: FormioSpace.sm),
              child: Text('Recuperar también es entrenar.', style: TextStyle(color: FormioColors.textSecondary)),
            ),
        ],
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard(this.r);
  final Racha? r;

  @override
  Widget build(BuildContext context) {
    return FormioCard(
      child: Row(
        children: [
          const Icon(Symbols.local_fire_department_rounded, color: FormioColors.training),
          const SizedBox(width: FormioSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${r?.actual ?? '—'}', style: FormioText.mono(size: 20, weight: FontWeight.w700)),
                Text('racha · mejor ${r?.mejor ?? '—'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: FormioColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip(this.days);
  final List<RutinaDelDia> days;

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(DateTime.now());
    return Row(
      children: [
        for (final d in days)
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              padding: const EdgeInsets.symmetric(vertical: FormioSpace.md),
              decoration: BoxDecoration(
                color: d.fecha == today ? FormioColors.redDeep.withValues(alpha: 0.35) : FormioColors.card,
                borderRadius: BorderRadius.circular(FormioRadii.md),
                border: Border.all(color: d.fecha == today ? FormioColors.red : FormioColors.border),
              ),
              child: Column(
                children: [
                  Text(Fmt.shortWeekday(d.fecha),
                      style: const TextStyle(fontSize: 11, color: FormioColors.textSecondary)),
                  const SizedBox(height: 6),
                  Text(
                    d.sigla,
                    style: TextStyle(
                      fontFamily: FormioFonts.display,
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                      color: d.esDescanso ? FormioColors.textDisabled : FormioColors.training,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Icon(
                    d.sesionId != null ? Symbols.check_circle_rounded : Symbols.circle_rounded,
                    fill: 1,
                    size: 12,
                    color: d.sesionId != null ? FormioColors.training : Colors.transparent,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _RoutineTile extends StatelessWidget {
  const _RoutineTile(this.r);
  final RutinaPlan r;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: FormioSpace.sm),
      child: FormioCard(
        padding: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            leading: Text(r.codigo.length > 2 ? r.codigo.substring(0, 1) : r.codigo,
                style: const TextStyle(
                    fontFamily: FormioFonts.display,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    color: FormioColors.training)),
            title: Text(r.nombre),
            subtitle: Text('${r.ejercicios.length} ejercicios',
                style: const TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
            children: [
              for (final e in r.ejercicios)
                ListTile(
                  dense: true,
                  title: Text(e.nombre),
                  trailing: e.ejercicioId != null && e.tipo != 'cardio'
                      ? const Icon(Symbols.show_chart_rounded, color: FormioColors.training, size: 18)
                      : null,
                  onTap: e.ejercicioId == null
                      ? null
                      : () => context.push('${Routes.gymExerciseProgress}/${e.ejercicioId}?nombre=${Uri.encodeQueryComponent(e.nombre)}'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
