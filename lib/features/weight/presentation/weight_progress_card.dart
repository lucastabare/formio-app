import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../domain/weight.dart';

/// Progreso del descenso: inicial → actual → objetivo, kg bajados, barra de %
/// con el degradado rojo, ritmo semanal y fecha estimada.
class WeightProgressCard extends StatelessWidget {
  const WeightProgressCard(this.o, {super.key});
  final ProgresoPeso o;

  @override
  Widget build(BuildContext context) {
    final pct = (o.progresoObjetivoPct ?? 0).clamp(0, 100).toDouble();
    final ritmo = o.ritmoSemanalKg;
    return FormioCard(
      key: const Key('weight.progress'),
      accent: Pillar.weight.color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: _Point(
                  label: o.fechaPesoInicial == null ? 'Inicial' : 'Inicial · ${Fmt.dateShort(o.fechaPesoInicial!)}',
                  kg: o.pesoInicialKg,
                  color: FormioColors.textSecondary,
                ),
              ),
              const _Arrow(),
              Expanded(
                child: _Point(label: 'Actual', kg: o.pesoActualKg, color: FormioColors.weight, big: true, center: true),
              ),
              const _Arrow(),
              Expanded(
                child: _Point(label: 'Objetivo', kg: o.pesoObjetivoKg, color: FormioColors.redHighlight, end: true),
              ),
            ],
          ),
          const SizedBox(height: FormioSpace.md),
          GradientProgressBar(value: pct / 100),
          const SizedBox(height: FormioSpace.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('${Fmt.integer(pct)} % del objetivo',
                      style: FormioText.mono(size: 12, color: FormioColors.textSecondary)),
                ),
              ),
              if (o.kgParaObjetivo != null) ...[
                const SizedBox(width: FormioSpace.sm),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('faltan ${Fmt.kg(o.kgParaObjetivo)} kg',
                        style: FormioText.mono(size: 12, color: FormioColors.textSecondary)),
                  ),
                ),
              ],
            ],
          ),
          const Divider(height: FormioSpace.xl),
          Row(
            children: [
              Expanded(child: _Fact(label: 'Bajados', value: Fmt.kg(o.kgBajados), unit: 'kg', color: FormioColors.success)),
              Expanded(
                child: _Fact(
                  label: 'Ritmo',
                  value: Fmt.delta(ritmo),
                  unit: 'kg/sem',
                  color: ritmo == null ? null : (ritmo <= 0 ? FormioColors.success : FormioColors.redHighlight),
                ),
              ),
              Expanded(
                child: _Fact(
                  label: 'Llegás',
                  value: o.fechaEstimadaObjetivo == null ? '—' : Fmt.dateShort(o.fechaEstimadaObjetivo!),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow();
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.only(bottom: 6),
        child: Icon(Symbols.arrow_forward_rounded, size: 16, color: FormioColors.textDisabled),
      );
}

class _Point extends StatelessWidget {
  const _Point({required this.label, required this.kg, required this.color, this.big = false, this.center = false, this.end = false});
  final String label;
  final double? kg;
  final Color color;
  final bool big;
  final bool center;
  final bool end;

  @override
  Widget build(BuildContext context) {
    final align = center ? CrossAxisAlignment.center : (end ? CrossAxisAlignment.end : CrossAxisAlignment.start);
    return Column(
      crossAxisAlignment: align,
      children: [
        FittedBox(child: Text(label, style: const TextStyle(color: FormioColors.textSecondary, fontSize: 12))),
        const SizedBox(height: 2),
        FittedBox(child: MonoValue(Fmt.kg(kg), unit: 'kg', size: big ? 26 : 17, color: color)),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value, this.unit, this.color});
  final String label;
  final String value;
  final String? unit;
  final Color? color;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: FormioColors.textSecondary, fontSize: 12)),
          const SizedBox(height: 2),
          FittedBox(child: MonoValue(value, unit: unit, size: 16, color: color)),
        ],
      );
}
