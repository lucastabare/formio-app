import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/formio_symbols.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../domain/weight.dart';
import 'measurements_tab.dart';
import 'weight_entry_sheet.dart';
import 'weight_progress_card.dart';
import 'weight_providers.dart';

class WeightScreen extends StatelessWidget {
  const WeightScreen({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: const Column(
        children: [
          TabBar(tabs: [Tab(text: 'Peso'), Tab(text: 'Mediciones')]),
          Expanded(child: TabBarView(children: [WeightTab(), MeasurementsTab()])),
        ],
      ),
    );
  }
}

class WeightTab extends ConsumerWidget {
  const WeightTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(weightOverviewProvider);
    return RefreshIndicator(
      onRefresh: () {
        ref.invalidate(weightProgressProvider);
        return ref.refresh(weightOverviewProvider.future);
      },
      child: state.when(
        loading: () => const AsyncStateView.loading(),
        error: (e, _) => ListView(children: [
          const SizedBox(height: 100),
          AsyncStateView.error(message: '$e', onRetry: () => ref.invalidate(weightOverviewProvider)),
        ]),
        data: (o) => _WeightContent(o),
      ),
    );
  }
}

class _WeightContent extends ConsumerWidget {
  const _WeightContent(this.o);
  final WeightOverview o;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final last = o.pesos.isEmpty ? null : o.pesos.first;
    final today = DateTime.now();
    final loadedToday = last != null &&
        last.fechaHora.year == today.year &&
        last.fechaHora.month == today.month &&
        last.fechaHora.day == today.day;
    final range = ref.watch(weightRangeProvider);
    final progress = ref.watch(weightProgressProvider);

    return ListView(
      key: const Key('weight.list'),
      padding: kPagePadding,
      children: [
        progress.when(
          loading: () => const SizedBox(height: 180, child: AsyncStateView.loading()),
          error: (e, _) => AsyncStateView.error(message: '$e', onRetry: () => ref.invalidate(weightProgressProvider)),
          data: WeightProgressCard.new,
        ),
        const SizedBox(height: FormioSpace.md),
        // Carga rápida
        FormioCard(
          accent: Pillar.weight.color,
          onTap: () => showWeightEntrySheet(context, lastKg: last?.pesoKg),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(loadedToday ? 'Peso de hoy' : 'Falta el peso de hoy',
                        key: const Key('weight.quickLabel'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: FormioColors.textSecondary, fontSize: 14)),
                    const SizedBox(height: FormioSpace.xs),
                    ScaleDown(
                      child: MonoValue(Fmt.kg(o.pesoActualKg ?? last?.pesoKg),
                          unit: 'kg', size: 36, color: FormioColors.weight),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: FormioSpace.md),
              MetallicButton(
                key: const Key('weight.quickAdd'),
                expand: false,
                icon: Sym.add,
                label: 'Cargar',
                onPressed: () => showWeightEntrySheet(context, lastKg: last?.pesoKg),
              ),
            ],
          ),
        ),
        SectionTitle(
          'Evolución',
          trailing: SegmentedButton<WeightRange>(
            key: const Key('weight.range'),
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: [for (final r in WeightRange.values) ButtonSegment(value: r, label: Text(r.label))],
            selected: {range},
            onSelectionChanged: (s) => ref.read(weightRangeProvider.notifier).set(s.first),
          ),
        ),
        FormioCard(
          child: Column(
            children: [
              switch (progress) {
                AsyncData(value: final p) => WeightChart(
                    key: const Key('weight.chart'),
                    daily: [for (final d in p.serie) DayValue(d.fecha, d.pesoKg)],
                    movingAverage: [for (final d in p.serie) DayValue(d.fecha, d.mediaMovil7)],
                    goalKg: p.pesoObjetivoKg,
                    initialKg: p.pesoInicialKg,
                    initialDate: p.fechaPesoInicial,
                  ),
                AsyncError() => const SizedBox(height: 220),
                _ => const SizedBox(height: 220, child: AsyncStateView.loading()),
              },
              const SizedBox(height: FormioSpace.sm),
              const _Legend(),
            ],
          ),
        ),
        const SectionTitle('Historial'),
        if (o.pesos.isEmpty)
          const AsyncStateView.empty(message: 'Sin pesajes en este rango.', icon: Sym.monitorWeight)
        else
          FormioCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < o.pesos.length; i++) ...[
                  if (i > 0) const Divider(),
                  _WeightRow(
                    p: o.pesos[i],
                    previous: i + 1 < o.pesos.length ? o.pesos[i + 1] : null,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget item(Color c, String t, {bool dashed = false, bool dot = false}) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            dot
                ? CircleAvatar(radius: 3, backgroundColor: c)
                : Container(width: 14, height: dashed ? 1.5 : 2.5, color: c),
            const SizedBox(width: 6),
            Text(t, style: const TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
          ],
        );
    return Wrap(
      spacing: FormioSpace.lg,
      runSpacing: FormioSpace.xs,
      alignment: WrapAlignment.center,
      children: [
        item(FormioColors.weight, 'Peso diario', dot: true),
        item(FormioColors.weight, 'Media 7 días'),
        item(FormioColors.textDisabled, 'Inicial', dashed: true),
        item(FormioColors.redHighlight, 'Objetivo', dashed: true),
      ],
    );
  }
}

class _WeightRow extends ConsumerWidget {
  const _WeightRow({required this.p, this.previous});
  final Pesaje p;
  final Pesaje? previous;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Borrar pesaje'),
        content: Text('¿Borrar ${Fmt.kg(p.pesoKg)} kg del ${Fmt.dateTime(p.fechaHora)}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(weightActionsProvider).delete(p.id);
    } on ApiException catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.userMessage)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = previous == null ? null : p.pesoKg - previous!.pesoKg;
    return ListTile(
      onTap: () => showWeightEntrySheet(context, editing: p),
      title: Text(Fmt.weekdayShort(p.fechaHora),
          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15)),
      subtitle: Text(
        [Fmt.time(p.fechaHora), if (p.nota != null && p.nota!.isNotEmpty) p.nota!].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: FormioColors.textSecondary, fontSize: 13),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(Fmt.kgPrecise(p.pesoKg), style: FormioText.mono(size: 16, weight: FontWeight.w700)),
              if (d != null)
                Text(Fmt.delta(d),
                    style: FormioText.mono(
                        size: 11, color: d <= 0 ? FormioColors.success : FormioColors.redHighlight)),
            ],
          ),
          IconButton(
            tooltip: 'Borrar',
            icon: const Icon(Sym.delete, size: 20, color: FormioColors.textDisabled),
            onPressed: () => _delete(context, ref),
          ),
        ],
      ),
    );
  }
}
