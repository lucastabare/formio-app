import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../domain/weight.dart';
import 'measurements_tab.dart';
import 'weight_entry_sheet.dart';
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
      onRefresh: () => ref.refresh(weightOverviewProvider.future),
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(FormioSpace.lg, FormioSpace.lg, FormioSpace.lg, 96),
      children: [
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
                    Text(loadedToday ? 'Peso de hoy' : 'Todavía no cargaste el peso de hoy',
                        style: const TextStyle(color: FormioColors.textSecondary, fontSize: 13)),
                    const SizedBox(height: 4),
                    MonoValue(Fmt.kg(o.pesoActualKg ?? last?.pesoKg), unit: 'kg', size: 36, color: FormioColors.weight),
                  ],
                ),
              ),
              MetallicButton(
                key: const Key('weight.quickAdd'),
                expand: false,
                icon: Icons.add,
                label: 'Cargar',
                onPressed: () => showWeightEntrySheet(context, lastKg: last?.pesoKg),
              ),
            ],
          ),
        ),
        const SizedBox(height: FormioSpace.md),
        _StatsGrid(o),
        SectionTitle(
          'Evolución',
          trailing: SegmentedButton<int>(
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: const [
              ButtonSegment(value: 30, label: Text('30d')),
              ButtonSegment(value: 90, label: Text('90d')),
              ButtonSegment(value: 365, label: Text('1a')),
            ],
            selected: {range},
            onSelectionChanged: (s) => ref.read(weightRangeProvider.notifier).set(s.first),
          ),
        ),
        FormioCard(
          padding: const EdgeInsets.fromLTRB(FormioSpace.sm, FormioSpace.lg, FormioSpace.lg, FormioSpace.sm),
          child: Column(
            children: [
              WeightChart(
                daily: [for (final d in o.diario) DayValue(d.fecha, d.pesoKg)],
                movingAverage: [for (final d in o.diario) DayValue(d.fecha, d.mediaMovil7)],
                goalKg: o.pesoObjetivoKg,
              ),
              const SizedBox(height: FormioSpace.sm),
              const _Legend(),
            ],
          ),
        ),
        const SectionTitle('Historial'),
        if (o.pesos.isEmpty)
          const AsyncStateView.empty(message: 'Sin pesajes en este rango.', icon: Icons.monitor_weight_outlined)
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

class _StatsGrid extends StatelessWidget {
  const _StatsGrid(this.o);
  final WeightOverview o;

  @override
  Widget build(BuildContext context) {
    final t = o.tendenciaSemanalKg;
    return Row(
      children: [
        Expanded(
          child: _Stat(
            label: 'Tendencia',
            value: Fmt.delta(t),
            unit: 'kg/sem',
            color: t == null ? null : (t <= 0 ? FormioColors.success : FormioColors.redHighlight),
          ),
        ),
        const SizedBox(width: FormioSpace.sm),
        Expanded(child: _Stat(label: 'Bajados', value: Fmt.kg(o.kgBajados), unit: 'kg')),
        const SizedBox(width: FormioSpace.sm),
        Expanded(
          child: _Stat(
            label: 'Objetivo',
            value: Fmt.kg(o.pesoObjetivoKg),
            unit: 'kg',
            footer: o.fechaEstimadaObjetivo == null ? null : '≈ ${Fmt.dateShort(o.fechaEstimadaObjetivo!)}',
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.unit, this.color, this.footer});
  final String label;
  final String value;
  final String? unit;
  final Color? color;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    return FormioCard(
      padding: const EdgeInsets.all(FormioSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: FormioColors.textSecondary, fontSize: 12)),
          const SizedBox(height: 4),
          FittedBox(child: MonoValue(value, unit: unit, size: 20, color: color)),
          if (footer != null) ...[
            const SizedBox(height: 2),
            Text(footer!, style: FormioText.mono(size: 10, color: FormioColors.textDisabled)),
          ],
        ],
      ),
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
            Text(t, style: const TextStyle(fontSize: 11, color: FormioColors.textSecondary)),
          ],
        );
    return Wrap(
      spacing: FormioSpace.lg,
      children: [
        item(FormioColors.weight, 'Peso diario', dot: true),
        item(FormioColors.weight, 'Media 7 días'),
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
      title: Text(Fmt.weekdayDayMonth(p.fechaHora), style: const TextStyle(fontSize: 14)),
      subtitle: Text(
        [Fmt.time(p.fechaHora), if (p.nota != null && p.nota!.isNotEmpty) p.nota!].join(' · '),
        style: const TextStyle(color: FormioColors.textSecondary, fontSize: 12),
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
            icon: const Icon(Icons.delete_outline, size: 20, color: FormioColors.textDisabled),
            onPressed: () => _delete(context, ref),
          ),
        ],
      ),
    );
  }
}
