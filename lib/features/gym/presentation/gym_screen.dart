import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/formio_symbols.dart';

import '../../../core/network/api_client.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/json.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../domain/gym.dart';
import 'exercise_animation.dart';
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
        key: const Key('gym.planList'),
        padding: kPagePadding,
        children: [
          if (plan.value == null && plan.hasValue)
            _NoPlanCard()
          else ...[
            if (today.value?.plan case final p?) ...[_PlanHeader(p), const SizedBox(height: FormioSpace.gap)],
            today.when(
              loading: () => const SizedBox(height: 120, child: AsyncStateView.loading()),
              error: (e, _) => AsyncStateView.error(message: '$e', onRetry: () => ref.invalidate(todayRoutineProvider)),
              data: (r) => _TodayCard(r),
            ),
            const SizedBox(height: FormioSpace.gap),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _StreakCard(streak.value)),
                  const SizedBox(width: FormioSpace.gap),
                  Expanded(
                    child: FormioCard(
                      key: const Key('gym.history'),
                      onTap: () => context.push(Routes.gymHistory),
                      child: const Row(
                        children: [
                          Icon(Sym.history, color: FormioColors.textSecondary),
                          SizedBox(width: FormioSpace.sm),
                          Expanded(child: Text('Historial', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14))),
                          Icon(Sym.chevronRight, color: FormioColors.textDisabled),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SectionTitle('Plan semanal'),
            week.when(
              loading: () => const SizedBox(height: 80, child: AsyncStateView.loading()),
              error: (e, _) => AsyncStateView.error(message: '$e', onRetry: () => ref.invalidate(weekPlanProvider)),
              data: (w) => _WeekStrip(w.dias),
            ),
            if (plan.value != null) ...[
              const SectionTitle('Rutinas del plan'),
              for (final r in plan.value!.rutinas) ...[_RoutineTile(r), const SizedBox(height: FormioSpace.gap)],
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

/// Nombre del plan activo y "Semana X de N" (el plan asignado por el profe, o
/// el generado automático).
class _PlanHeader extends StatelessWidget {
  const _PlanHeader(this.plan);
  final PlanVigente plan;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key('gym.planHeader'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(plan.nombre, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(plan.semanaLabel,
                  style: const TextStyle(fontFamily: FormioFonts.mono, fontSize: 13, color: FormioColors.textSecondary)),
            ],
          ),
        ),
        if (plan.terminado) ...[
          const SizedBox(width: FormioSpace.sm),
          const PillarChip(pillar: Pillar.training, label: 'Terminado'),
        ],
      ],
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
              const SizedBox(width: FormioSpace.sm),
              Expanded(
                child: _subtitulo(r) == null
                    ? const SizedBox.shrink()
                    : Text(_subtitulo(r)!,
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
              ),
            ],
          ),
          const SizedBox(height: FormioSpace.md),
          Text(r.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleLarge),
          if (!r.esDescanso) ...[
            const SizedBox(height: FormioSpace.sm),
            for (final e in r.ejercicios) ExerciseRow(e),
            const SizedBox(height: FormioSpace.md),
            MetallicButton(
              key: const Key('gym.start'),
              icon: Sym.playArrow,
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

/// La semana ya está en el encabezado del plan; si no vino `plan`, se muestra acá como antes.
String? _subtitulo(RutinaDelDia r) {
  if (r.plan != null) return r.faseLabel;
  if (r.semana == null) return null;
  return 'Semana ${r.semana}${r.faseLabel != null ? ' · ${r.faseLabel}' : ''}';
}

class _StreakCard extends StatelessWidget {
  const _StreakCard(this.r);
  final Racha? r;

  @override
  Widget build(BuildContext context) {
    return FormioCard(
      key: const Key('gym.streak'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CardHeader(icon: FormioIcons.streak, label: 'Racha', color: FormioColors.training, filled: true),
          const SizedBox(height: FormioSpace.sm),
          ScaleDown(child: MonoValue('${r?.actual ?? '—'}', unit: 'días', size: 22)),
          Text('Mejor ${r?.mejor ?? '—'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: FormioColors.textSecondary)),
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
                  ScaleDown(
                    alignment: Alignment.center,
                    child: Text(Fmt.shortWeekday(d.fecha), style: const TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
                  ),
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
                    d.sesionId != null ? SymFilled.checkCircle : SymFilled.circle,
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

class _RoutineTile extends ConsumerWidget {
  const _RoutineTile(this.r);
  final RutinaPlan r;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prescriptions = ref.watch(planPrescriptionsProvider);
    return FormioCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: Key('gym.routine.${r.codigo}'),
          tilePadding: const EdgeInsets.symmetric(horizontal: FormioSpace.lg),
          childrenPadding: const EdgeInsets.fromLTRB(FormioSpace.lg, 0, FormioSpace.lg, FormioSpace.sm),
          leading: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Pillar.training.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(FormioRadii.md),
            ),
            child: Text(r.codigo.length > 2 ? r.codigo.substring(0, 1) : r.codigo,
                style: const TextStyle(
                    fontFamily: FormioFonts.display, fontWeight: FontWeight.w700, fontSize: 18, color: FormioColors.training)),
          ),
          title: Text(r.nombre, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16)),
          subtitle: Text('${r.ejercicios.length} ejercicios',
              style: const TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
          children: [
            for (final e in r.ejercicios)
              ExerciseRow(
                prescriptions[e.ejercicioId] ??
                    EjercicioPrescrito(
                      rutinaEjercicioId: e.clave,
                      clave: e.clave,
                      nombre: e.nombre,
                      ejercicioId: e.ejercicioId,
                      tipo: e.tipo ?? 'fuerza',
                    ),
                showPrescription: prescriptions.containsKey(e.ejercicioId),
              ),
          ],
        ),
      ),
    );
  }
}

/// Abre el detalle del ejercicio (imágenes, músculos, instrucciones, progreso).
void openExercise(BuildContext context, EjercicioPrescrito e) {
  final id = e.ejercicioId;
  if (id == null) return;
  context.push('${Routes.gymExercise}/$id?nombre=${Uri.encodeQueryComponent(e.nombre)}', extra: e);
}

/// Ejercicio de una rutina: miniatura de 56 dp (primera imagen), nombre y
/// series × reps. Tocar abre el detalle.
class ExerciseRow extends StatelessWidget {
  const ExerciseRow(this.e, {super.key, this.showPrescription = true});
  final EjercicioPrescrito e;
  final bool showPrescription;

  @override
  Widget build(BuildContext context) {
    final tappable = e.ejercicioId != null;
    return InkWell(
      key: Key('exercise.row.${e.clave}'),
      borderRadius: BorderRadius.circular(FormioRadii.md),
      onTap: tappable ? () => openExercise(context, e) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: FormioSpace.xs),
        child: Row(
          children: [
            e.esCardio && e.ejercicioId == null
                ? Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(color: FormioColors.surface, borderRadius: BorderRadius.circular(FormioRadii.md)),
                    child: const Icon(FormioIcons.treadmill, color: FormioColors.textDisabled, size: 24),
                  )
                : ExerciseThumbnail(ejercicioId: e.ejercicioId, imageUrls: e.imagenes),
            const SizedBox(width: FormioSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(e.nombre, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
                  if (showPrescription) ...[
                    const SizedBox(height: 2),
                    Text(e.prescripcionLarga,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: FormioText.mono(size: 12, color: FormioColors.textSecondary)),
                  ],
                ],
              ),
            ),
            if (tappable) const Icon(Sym.chevronRight, color: FormioColors.textDisabled),
          ],
        ),
      ),
    );
  }
}
