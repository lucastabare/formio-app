import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/formio_symbols.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../domain/treadmill.dart';
import 'treadmill_providers.dart';

/// Pestaña "Cinta" de Gym: hoy, semanas del plan progresivo y sesiones.
class TreadmillHistoryTab extends ConsumerWidget {
  const TreadmillHistoryTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(treadmillTodayProvider);
    final history = ref.watch(treadmillHistoryProvider);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(treadmillTodayProvider);
        ref.invalidate(treadmillHistoryProvider);
        await ref.read(treadmillHistoryProvider.future);
      },
      child: ListView(
        key: const Key('treadmill.list'),
        padding: kPagePadding,
        children: [
          if (today.value case final t?) _TodayCard(t),
          const SizedBox(height: FormioSpace.md),
          history.when(
            loading: () => const SizedBox(height: 160, child: AsyncStateView.loading()),
            error: (e, _) => AsyncStateView.error(message: '$e', onRetry: () => ref.invalidate(treadmillHistoryProvider)),
            data: (h) => _History(h),
          ),
        ],
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard(this.t);
  final CintaHoy t;

  @override
  Widget build(BuildContext context) {
    final o = t.objetivo;
    return FormioCard(
      accent: FormioColors.treadmill,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const PillarChip(pillar: Pillar.treadmill, label: 'Hoy'),
              const Spacer(),
              if (t.semanaNumero != null)
                Text('Semana ${t.semanaNumero} · ${t.semanaDiasCompletos}/${t.diasParaAvanzar} días',
                    style: FormioText.mono(size: 12, color: FormioColors.textSecondary)),
            ],
          ),
          const SizedBox(height: FormioSpace.sm),
          if (o != null)
            Text('${o.minutos} min · ${Fmt.dec(o.velocidadMinKmh)}–${Fmt.dec(o.velocidadMaxKmh)} km/h · '
                '${Fmt.dec(o.inclinacionMinPct)}–${Fmt.dec(o.inclinacionMaxPct)} %',
                style: FormioText.mono(size: 14)),
          const SizedBox(height: 4),
          Text(
            t.cumplido
                ? 'Hecho: ${Fmt.integer(t.minutosHechos)} min · ${Fmt.integer(t.kcalHechas)} kcal'
                : (t.minutosHechos > 0 ? 'Llevás ${Fmt.integer(t.minutosHechos)} min' : 'Todavía sin caminar hoy'),
            style: TextStyle(color: t.cumplido ? FormioColors.success : FormioColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: FormioSpace.md),
          MetallicButton(
            key: const Key('treadmill.tab.start'),
            icon: Sym.playArrow,
            label: 'Empezar',
            onPressed: () => context.push(Routes.treadmillSession),
          ),
        ],
      ),
    );
  }
}

class _History extends StatelessWidget {
  const _History(this.h);
  final HistorialCinta h;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _Total('Minutos (12 sem.)', Fmt.integer(h.totalMinutos), 'min')),
            const SizedBox(width: FormioSpace.md),
            Expanded(child: _Total('Kcal (12 sem.)', Fmt.integer(h.totalKcal), 'kcal')),
          ],
        ),
        if (h.semanas.isNotEmpty) ...[
          const SectionTitle('Semanas'),
          FormioCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < h.semanas.length; i++) ...[
                  if (i > 0) const Divider(),
                  _WeekRow(h.semanas[i]),
                ],
              ],
            ),
          ),
        ],
        const SectionTitle('Sesiones'),
        if (h.sesiones.isEmpty)
          const AsyncStateView.empty(message: 'Todavía no hay sesiones de cinta.', icon: Sym.directionsWalk)
        else
          FormioCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < h.sesiones.length; i++) ...[
                  if (i > 0) const Divider(),
                  _SessionRow(h.sesiones[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _Total extends StatelessWidget {
  const _Total(this.label, this.value, this.unit);
  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) => FormioCard(
        padding: const EdgeInsets.all(FormioSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: FormioColors.textSecondary, fontSize: 12)),
            const SizedBox(height: 4),
            ScaleDown(child: MonoValue(value, unit: unit, size: 22, color: FormioColors.treadmill)),
          ],
        ),
      );
}

class _WeekRow extends StatelessWidget {
  const _WeekRow(this.w);
  final SemanaCinta w;

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(
          w.completa ? SymFilled.checkCircle : Sym.circle,
          color: w.completa ? FormioColors.treadmill : FormioColors.textDisabled,
        ),
        title: Text('Semana del ${Fmt.dayMonth(w.inicio)}',
            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15)),
        subtitle: Text('Nivel ${w.nivel} · ${w.diasCompletos} ${w.diasCompletos == 1 ? 'día completo' : 'días completos'}',
            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: FormioColors.textSecondary, fontSize: 13)),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('${Fmt.integer(w.minutos)} min', style: FormioText.mono(size: 14, weight: FontWeight.w700)),
            Text('${Fmt.integer(w.kcal)} kcal', style: FormioText.mono(size: 11, color: FormioColors.treadmill)),
          ],
        ),
      );
}

class _SessionRow extends StatelessWidget {
  const _SessionRow(this.s);
  final SesionCinta s;

  @override
  Widget build(BuildContext context) => ListTile(
        leading: const FormioIcon(FormioIcons.treadmill, color: FormioColors.treadmill),
        title: Text('${Fmt.weekdayShort(s.fechaHoraInicio)} · ${Fmt.time(s.fechaHoraInicio)}',
            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15)),
        subtitle: Text('${Fmt.dec(s.velocidadKmh)} km/h · ${Fmt.dec(s.inclinacionPct)} %',
            maxLines: 1, overflow: TextOverflow.ellipsis, style: FormioText.mono(size: 12, color: FormioColors.textSecondary)),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('${Fmt.integer(s.minutos)} min', style: FormioText.mono(size: 14, weight: FontWeight.w700)),
            Text('${Fmt.integer(s.kcalEstimadas)} kcal', style: FormioText.mono(size: 11, color: FormioColors.treadmill)),
          ],
        ),
      );
}
