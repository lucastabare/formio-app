import 'package:flutter/material.dart';
import '../../../core/theme/formio_symbols.dart';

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
          // Tres columnas iguales (etiqueta / valor / detalle) con las flechas
          // centradas en la fila de los valores.
          _Triple(
            const [
              Text('Inicial', style: _label),
              Text('Actual', style: _label),
              Text('Objetivo', style: _label),
            ],
          ),
          const SizedBox(height: FormioSpace.xs),
          _Triple(
            [
              _Kg(o.pesoInicialKg, color: FormioColors.textSecondary),
              _Kg(o.pesoActualKg, color: FormioColors.weight),
              _Kg(o.pesoObjetivoKg, color: FormioColors.redHighlight),
            ],
            arrows: true,
          ),
          if (o.fechaPesoInicial != null) ...[
            const SizedBox(height: 2),
            _Triple([
              Text(Fmt.dateShort(o.fechaPesoInicial!), key: const Key('weight.progress.initialDate'), style: _detail),
              const SizedBox.shrink(),
              const SizedBox.shrink(),
            ]),
          ],
          const SizedBox(height: FormioSpace.md),
          GradientProgressBar(value: pct / 100),
          const SizedBox(height: FormioSpace.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: ScaleDown(
                  child: Text('${Fmt.integer(pct)} % del objetivo',
                      style: FormioText.mono(size: 12, color: FormioColors.textSecondary)),
                ),
              ),
              if (o.kgParaObjetivo != null) ...[
                const SizedBox(width: FormioSpace.sm),
                Flexible(
                  child: ScaleDown(
                    alignment: Alignment.centerRight,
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

const _label = TextStyle(color: FormioColors.textSecondary, fontSize: 12);
final _detail = FormioText.mono(size: 11, color: FormioColors.textDisabled);

/// Fila de tres celdas de igual ancho; con [arrows], flechas entre celdas
/// (en las otras filas se deja el mismo hueco para que todo quede alineado).
class _Triple extends StatelessWidget {
  const _Triple(this.cells, {this.arrows = false});
  final List<Widget> cells;
  final bool arrows;

  static const _gap = 20.0;

  @override
  Widget build(BuildContext context) {
    Widget cell(int i) => Expanded(
          child: Align(
            alignment: const [Alignment.centerLeft, Alignment.center, Alignment.centerRight][i],
            child: ScaleDown(alignment: Alignment.center, child: cells[i]),
          ),
        );
    Widget sep() => SizedBox(
          width: _gap,
          child: arrows ? const Icon(Sym.arrowForward, size: 16, color: FormioColors.textDisabled) : null,
        );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [cell(0), sep(), cell(1), sep(), cell(2)],
    );
  }
}

class _Kg extends StatelessWidget {
  const _Kg(this.kg, {required this.color});
  final double? kg;
  final Color color;

  @override
  Widget build(BuildContext context) => MonoValue(Fmt.kg(kg), unit: 'kg', size: 20, color: color);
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
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: _label),
          const SizedBox(height: 2),
          ScaleDown(child: MonoValue(value, unit: unit, size: 16, color: color)),
        ],
      );
}
