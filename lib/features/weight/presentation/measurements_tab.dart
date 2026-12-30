import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/formio_symbols.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../domain/weight.dart';
import 'weight_providers.dart';

class MeasurementsTab extends ConsumerStatefulWidget {
  const MeasurementsTab({super.key});

  @override
  ConsumerState<MeasurementsTab> createState() => _MeasurementsTabState();
}

class _MeasurementsTabState extends ConsumerState<MeasurementsTab> {
  /// null = % de grasa.
  Medida? _chart = Medida.cintura;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(measurementsProvider);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(measurementsProvider.future),
      child: state.when(
        loading: () => const AsyncStateView.loading(),
        error: (e, _) => ListView(children: [
          const SizedBox(height: 100),
          AsyncStateView.error(message: '$e', onRetry: () => ref.invalidate(measurementsProvider)),
        ]),
        data: (items) {
          final last = items.isEmpty ? null : items.first;
          final prev = items.length > 1 ? items[1] : null;
          return ListView(
            key: const Key('measurements.list'),
            padding: kPagePadding,
            children: [
              MetallicButton(
                key: const Key('measurements.add'),
                icon: Sym.add,
                label: 'Nueva medición',
                onPressed: () => showMeasurementSheet(context, previous: last),
              ),
              const SizedBox(height: FormioSpace.md),
              if (last == null)
                const AsyncStateView.empty(
                    message: 'Cargá cintura y cuello (y cadera si sos mujer) para estimar tu % de grasa.',
                    icon: Sym.straighten)
              else ...[
                _LatestCard(last: last, prev: prev),
                SectionTitle('Evolución'),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _chip(null, '% grasa'),
                      for (final m in Medida.values) _chip(m, m.label),
                    ],
                  ),
                ),
                const SizedBox(height: FormioSpace.sm),
                FormioCard(
                  padding: const EdgeInsets.fromLTRB(FormioSpace.sm, FormioSpace.lg, FormioSpace.lg, FormioSpace.sm),
                  child: SimpleLineChart(
                    color: Pillar.weight.color,
                    unit: _chart == null ? '%' : 'cm',
                    points: [
                      for (final m in items) DayValue(m.fecha, _chart == null ? m.porcentajeGrasa : _chart!.of(m)),
                    ],
                  ),
                ),
                const SectionTitle('Historial'),
                FormioCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0) const Divider(),
                        _MeasurementRow(m: items[i]),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _chip(Medida? m, String label) => Padding(
        padding: const EdgeInsets.only(right: FormioSpace.sm),
        child: ChoiceChip(
          label: Text(label),
          selected: _chart == m,
          selectedColor: FormioColors.weight.withValues(alpha: 0.18),
          onSelected: (_) => setState(() => _chart = m),
        ),
      );
}

class _LatestCard extends StatelessWidget {
  const _LatestCard({required this.last, this.prev});
  final Medicion last;
  final Medicion? prev;

  @override
  Widget build(BuildContext context) {
    final grasaDelta = (last.porcentajeGrasa != null && prev?.porcentajeGrasa != null)
        ? last.porcentajeGrasa! - prev!.porcentajeGrasa!
        : null;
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
                    const Text('% de grasa estimado',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: FormioColors.textSecondary, fontSize: 14)),
                    const SizedBox(height: FormioSpace.xs),
                    ScaleDown(
                      child: MonoValue(
                        last.porcentajeGrasa == null ? '—' : Fmt.dec(last.porcentajeGrasa),
                        unit: '%',
                        size: 34,
                        color: FormioColors.weight,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(Fmt.dateShort(last.fecha), style: FormioText.mono(size: 12, color: FormioColors.textSecondary)),
                  if (grasaDelta != null)
                    Text('${Fmt.delta(grasaDelta)} pts',
                        style: FormioText.mono(
                            size: 12, color: grasaDelta <= 0 ? FormioColors.success : FormioColors.redHighlight)),
                ],
              ),
            ],
          ),
          if (last.porcentajeGrasa == null)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text('Faltan datos (sexo/altura en el perfil, cintura, cuello y cadera si sos mujer).',
                  style: TextStyle(fontSize: 12, color: FormioColors.textDisabled)),
            ),
          const SizedBox(height: FormioSpace.lg),
          EqualGrid(
            children: [
              for (final m in Medida.values)
                Container(
                  padding: const EdgeInsets.all(FormioSpace.sm),
                  decoration: BoxDecoration(
                    color: FormioColors.surface,
                    borderRadius: BorderRadius.circular(FormioRadii.sm),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
                      const SizedBox(height: FormioSpace.xs),
                      // Valor y diferencia en una línea; si no entran, se achican juntos.
                      ScaleDown(
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: Fmt.dec(m.of(last)), style: FormioText.mono(size: 16, weight: FontWeight.w700)),
                            if (m.of(last) != null && prev != null && m.of(prev!) != null)
                              TextSpan(
                                text: ' ${Fmt.delta(m.of(last)! - m.of(prev!)!)}',
                                style: FormioText.mono(size: 10, color: FormioColors.textSecondary),
                              ),
                          ]),
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MeasurementRow extends ConsumerWidget {
  const _MeasurementRow({required this.m});
  final Medicion m;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parts = [
      for (final x in Medida.values)
        if (x.of(m) != null) '${x.label} ${Fmt.dec(x.of(m))}',
    ];
    return ListTile(
      title: Text(Fmt.weekdayShort(m.fecha), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15)),
      subtitle: Text(parts.join(' · '), style: const TextStyle(fontSize: 13, color: FormioColors.textSecondary)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (m.porcentajeGrasa != null)
            Text('${Fmt.dec(m.porcentajeGrasa)}%', style: FormioText.mono(size: 14, weight: FontWeight.w700)),
          IconButton(
            icon: const Icon(Sym.delete, size: 20, color: FormioColors.textDisabled),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Borrar medición'),
                  content: Text('¿Borrar la medición del ${Fmt.dateShort(m.fecha)}?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Borrar')),
                  ],
                ),
              );
              if (ok == true) {
                try {
                  await ref.read(weightActionsProvider).deleteMeasurement(m.id);
                } on ApiException catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.userMessage)));
                  }
                }
              }
            },
          ),
        ],
      ),
    );
  }
}

Future<bool?> showMeasurementSheet(BuildContext context, {Medicion? previous}) => showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => MeasurementSheet(previous: previous),
    );

class MeasurementSheet extends ConsumerStatefulWidget {
  const MeasurementSheet({super.key, this.previous});
  final Medicion? previous;

  @override
  ConsumerState<MeasurementSheet> createState() => _MeasurementSheetState();
}

class _MeasurementSheetState extends ConsumerState<MeasurementSheet> {
  final _ctrls = {for (final m in Medida.values) m: TextEditingController()};
  DateTime _fecha = DateTime.now();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final valores = <Medida, double>{};
    for (final e in _ctrls.entries) {
      final v = double.tryParse(e.value.text.replaceAll(',', '.'));
      if (v != null) valores[e.key] = v;
    }
    if (valores[Medida.cintura] == null || valores[Medida.cuello] == null) {
      setState(() => _error = 'Cintura y cuello son obligatorios.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(weightActionsProvider).addMeasurement(valores, fecha: _fecha);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          FormioSpace.lg, 0, FormioSpace.lg, MediaQuery.viewInsetsOf(context).bottom + FormioSpace.lg),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text('Nueva medición', style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                ActionChip(
                  avatar: const Icon(Sym.event, size: 16),
                  label: Text(Fmt.dateShort(_fecha)),
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _fecha,
                      firstDate: DateTime.now().subtract(const Duration(days: 730)),
                      lastDate: DateTime.now(),
                    );
                    if (d != null) setState(() => _fecha = d);
                  },
                ),
              ],
            ),
            const SizedBox(height: FormioSpace.md),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: FormioSpace.md,
              crossAxisSpacing: FormioSpace.md,
              childAspectRatio: 2.6,
              children: [
                for (final m in Medida.values)
                  TextField(
                    key: Key('measure.${m.name}'),
                    controller: _ctrls[m],
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                    style: FormioText.mono(size: 18),
                    decoration: InputDecoration(
                      labelText: m == Medida.cintura || m == Medida.cuello ? '${m.label} *' : m.label,
                      suffixText: 'cm',
                      hintText: widget.previous == null ? null : Fmt.dec(m.of(widget.previous!)),
                    ),
                  ),
              ],
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: FormioSpace.md),
                child: Text(_error!, style: const TextStyle(color: FormioColors.redHighlight)),
              ),
            const SizedBox(height: FormioSpace.lg),
            MetallicButton(label: 'Guardar', loading: _saving, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
