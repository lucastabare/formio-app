import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../theme/formio_symbols.dart';

import '../theme/formio_tokens.dart';
import '../utils/format.dart';
import 'formio_widgets.dart';

/// Punto de serie temporal.
class DayValue {
  const DayValue(this.date, this.value);
  final DateTime date;
  final double? value;
}

double _x(DateTime d, DateTime origin) => DateTime(d.year, d.month, d.day).difference(origin).inDays.toDouble();

/// Máximo de fechas en el eje X: con "15/12" en 10 sp entran sin encimarse
/// hasta en un teléfono de 320 dp.
const kMaxAxisLabels = 6;

/// Cada cuántos días va una etiqueta del eje X para [days] días de datos
/// (de 0 a days − 1), de modo que haya como máximo [maxLabels].
int axisLabelStep(int days, {int maxLabels = kMaxAxisLabels}) => math.max(1, (days / maxLabels).ceil());

/// Distancia mínima en px entre los centros de dos fechas del eje: "15/12" en
/// mono 10 mide ~32 px, así que quedan al menos ~12 px libres entre etiquetas.
const kMinAxisLabelGap = 44.0;

/// Paso del eje X para [days] días dibujados en [plotWidth] px: el mayor entre
/// el de [kMaxAxisLabels] etiquetas y el que deja [kMinAxisLabelGap] entre ellas.
int axisLabelStepFor(int days, double plotWidth) {
  final base = axisLabelStep(days);
  if (!plotWidth.isFinite || plotWidth <= 0 || days <= 1) return base;
  final byWidth = (kMinAxisLabelGap * days / plotWidth).ceil();
  return math.max(base, byWidth);
}

/// Construye un gráfico conociendo su ancho, para elegir el paso del eje X.
class _Sized extends StatelessWidget {
  const _Sized({required this.height, required this.builder});
  final double height;
  final Widget Function(double width) builder;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: LayoutBuilder(builder: (context, c) => builder(c.maxWidth)),
      );
}

/// Etiqueta del eje X en [x] (días desde [origin]) o nada si no le toca.
Widget _dateLabel(double x, TitleMeta meta, DateTime origin, int step) {
  final i = x.round();
  if ((x - i).abs() > 0.001 || i < 0 || i % step != 0) return const SizedBox.shrink();
  // Sin fitInside: correr las de los extremos hacia adentro las encimaba con
  // la vecina. La primera cae sobre el espacio del eje Y y la última sobre el
  // padding de la tarjeta.
  return SideTitleWidget(
    meta: meta,
    child: Text(Fmt.axisDate(origin.add(Duration(days: i))), style: FormioText.mono(size: 10, color: FormioColors.textDisabled)),
  );
}

const _leftReserved = 36.0;
const _rightReserved = 16.0;

FlTitlesData _titles({
  required DateTime origin,
  required int step,
  String Function(double)? left,
  double leftReserved = _leftReserved,
}) {
  return FlTitlesData(
    topTitles: const AxisTitles(),
    // Margen a la derecha para que la última fecha (centrada en el borde) no
    // se salga de la tarjeta.
    rightTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: _rightReserved,
        getTitlesWidget: (_, _) => const SizedBox.shrink(),
      ),
    ),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: left != null,
        reservedSize: leftReserved,
        getTitlesWidget: (v, meta) {
          if (v == meta.max || v == meta.min) return const SizedBox.shrink();
          return SideTitleWidget(
            meta: meta,
            child: Text(left!(v), style: FormioText.mono(size: 10, color: FormioColors.textDisabled)),
          );
        },
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 24,
        interval: step.toDouble(),
        getTitlesWidget: (v, meta) => _dateLabel(v, meta, origin, step),
      ),
    ),
  );
}

/// Ejes de los gráficos de barras: fl_chart pide una etiqueta por barra, así
/// que acá se filtran para dejar una cada [step] días.
FlTitlesData _barTitles({required DateTime origin, required int step, required String Function(double) left}) {
  final base = _titles(origin: origin, step: step, left: left);
  return base.copyWith(
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 24,
        getTitlesWidget: (v, meta) => _dateLabel(v, meta, origin, step),
      ),
    ),
  );
}

FlGridData _grid() => FlGridData(
      drawVerticalLine: false,
      getDrawingHorizontalLine: (_) => const FlLine(color: FormioColors.border, strokeWidth: 1, dashArray: [3, 4]),
    );

/// Mínimo de pesajes para dibujar tendencia (línea y media móvil).
const kMinWeighingsForTrend = 3;

/// Peso diario (puntos), media móvil de 7 días (línea), línea punteada del
/// objetivo y marca del peso inicial. Sin curvas suavizadas: se dibuja lo que
/// hay, sin inventar tendencia. Con menos de [kMinWeighingsForTrend] pesajes
/// solo van los puntos y un aviso.
class WeightChart extends StatelessWidget {
  const WeightChart({
    super.key,
    required this.daily,
    required this.movingAverage,
    this.goalKg,
    this.initialKg,
    this.initialDate,
    this.height = 220,
  });

  final List<DayValue> daily;
  final List<DayValue> movingAverage;
  final double? goalKg;

  /// Peso inicial: línea punteada y, si [initialDate] cae en el rango, un punto marcado.
  final double? initialKg;
  final DateTime? initialDate;
  final double height;

  @override
  Widget build(BuildContext context) {
    final pts = daily.where((d) => d.value != null).toList()..sort((a, b) => a.date.compareTo(b.date));
    if (pts.isEmpty) {
      return EmptyHint(
        key: const Key('chart.weight.empty'),
        height: height,
        icon: FormioIcons.weight,
        message: 'Todavía no cargaste pesos. Registrá el primero.',
      );
    }
    final trend = pts.length >= kMinWeighingsForTrend;
    final avg = trend ? movingAverage.where((e) => e.value != null).toList() : const <DayValue>[];
    final origin = DateTime(pts.first.date.year, pts.first.date.month, pts.first.date.day);
    final values = [...pts.map((e) => e.value!), ...avg.map((e) => e.value!)];
    // La línea de objetivo solo entra en escala si no aplasta el gráfico.
    var minY = values.reduce(math.min);
    var maxY = values.reduce(math.max);
    final goal = goalKg;
    final showGoal = goal != null && goal >= minY - 8;
    if (showGoal) {
      minY = math.min(minY, goal);
      maxY = math.max(maxY, goal);
    }
    final initial = initialKg;
    final showInitial = initial != null && initial <= maxY + 8;
    if (showInitial) maxY = math.max(maxY, initial);
    minY = (minY - 1).floorToDouble();
    maxY = (maxY + 1).ceilToDouble();
    final span = _x(pts.last.date, origin);
    // Un solo día: margen a los costados para que el punto no quede pegado al borde.
    final minX = span == 0 ? -1.0 : 0.0;
    final maxX = span == 0 ? 1.0 : span;
    final initialX = initialDate == null ? null : _x(initialDate!, origin);
    final initialSpot = (showInitial && initialX != null && initialX >= 0 && initialX <= span)
        ? FlSpot(initialX, initial)
        : null;

    const color = FormioColors.weight;
    final days = span.round() + 1;
    final chart = _Sized(
      height: trend ? height : height - 28,
      builder: (w) => LineChart(
        LineChartData(
          minY: minY,
          maxY: maxY,
          minX: minX,
          maxX: maxX,
          gridData: _grid(),
          borderData: FlBorderData(show: false),
          titlesData: _titles(
            origin: origin,
            step: axisLabelStepFor(days, w - _leftReserved - _rightReserved),
            left: (v) => v.toStringAsFixed(0),
          ),
          extraLinesData: ExtraLinesData(horizontalLines: [
            if (showInitial)
              HorizontalLine(
                y: initial,
                color: FormioColors.textDisabled,
                strokeWidth: 1,
                dashArray: [2, 4],
                label: HorizontalLineLabel(
                  show: true,
                  alignment: Alignment.topLeft,
                  style: FormioText.mono(size: 10, color: FormioColors.textSecondary),
                  labelResolver: (l) => 'inicial ${Fmt.kg(l.y)}',
                ),
              ),
            if (showGoal)
              HorizontalLine(
                y: goal,
                color: FormioColors.redHighlight,
                strokeWidth: 1.5,
                dashArray: [6, 4],
                label: HorizontalLineLabel(
                  show: true,
                  alignment: Alignment.topRight,
                  style: FormioText.mono(size: 10, color: FormioColors.redHighlight),
                  labelResolver: (l) => 'objetivo ${Fmt.kg(l.y)}',
                ),
              ),
          ]),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => FormioColors.surface,
              getTooltipItems: (spots) => spots
                  .map((s) => LineTooltipItem(
                        '${const ['peso', 'media 7d', 'inicial'][s.barIndex.clamp(0, 2)]} ${Fmt.kg(s.y)}',
                        FormioText.mono(size: 11, color: s.barIndex == 0 ? color : FormioColors.textSecondary),
                      ))
                  .toList(),
            ),
          ),
          lineBarsData: [
            // Pesajes reales: puntos (y una línea fina y recta entre ellos si hay tendencia).
            LineChartBarData(
              spots: [for (final p in pts) FlSpot(_x(p.date, origin), p.value!)],
              color: trend ? color.withValues(alpha: 0.35) : Colors.transparent,
              barWidth: trend ? 1 : 0,
              isCurved: false,
              dotData: FlDotData(
                getDotPainter: (_, _, _, _) =>
                    FlDotCirclePainter(radius: trend ? 2.5 : 4, color: color, strokeWidth: 0, strokeColor: Colors.transparent),
              ),
            ),
            if (avg.isNotEmpty)
              LineChartBarData(
                spots: [for (final p in avg) FlSpot(_x(p.date, origin), p.value!)],
                color: color,
                barWidth: 2.5,
                isCurved: false,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [color.withValues(alpha: 0.12), color.withValues(alpha: 0)],
                  ),
                ),
              ),
            if (initialSpot != null)
              LineChartBarData(
                spots: [initialSpot],
                barWidth: 0,
                color: Colors.transparent,
                dotData: FlDotData(
                  getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                    radius: 5,
                    color: FormioColors.background,
                    strokeWidth: 2,
                    strokeColor: FormioColors.redHighlight,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (trend) return chart;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        chart,
        const SizedBox(height: FormioSpace.sm),
        const Row(
          key: Key('chart.weight.fewPoints'),
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Sym.info, size: 16, color: FormioColors.textSecondary),
            SizedBox(width: FormioSpace.xs),
            Flexible(
              child: Text('Cargá algunos días más para ver la tendencia',
                  maxLines: 2, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
            ),
          ],
        ),
      ],
    );
  }
}

const _noMealsMessage = 'Todavía no cargaste comidas. Registrá la primera';

/// Barras de kcal por día con línea de objetivo (color del pilar comidas).
class KcalBarChart extends StatelessWidget {
  const KcalBarChart({super.key, required this.days, this.goal, this.height = 120});
  final List<DayValue> days;
  final double? goal;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (!days.any((d) => (d.value ?? 0) > 0)) {
      return EmptyHint(key: const Key('chart.kcal.empty'), height: height, icon: FormioIcons.meals, message: _noMealsMessage);
    }
    final origin = DateTime(days.first.date.year, days.first.date.month, days.first.date.day);
    final maxV = [...days.map((d) => d.value ?? 0), goal ?? 0].reduce(math.max);
    final span = _x(days.last.date, origin);
    final n = span.round() + 1;
    return _Sized(
      height: height,
      builder: (w) => BarChart(
        BarChartData(
          maxY: maxV <= 0 ? 100 : maxV * 1.15,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: _barTitles(
            origin: origin,
            step: axisLabelStepFor(n, w - _leftReserved - _rightReserved),
            left: (v) => '${(v / 1000).toStringAsFixed(1)}k',
          ),
          extraLinesData: ExtraLinesData(horizontalLines: [
            if (goal != null)
              HorizontalLine(y: goal!, color: FormioColors.meals.withValues(alpha: 0.6), strokeWidth: 1, dashArray: [4, 4]),
          ]),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => FormioColors.surface,
              getTooltipItem: (g, _, r, _) =>
                  BarTooltipItem('${Fmt.integer(r.toY)} kcal', FormioText.mono(size: 11, color: FormioColors.meals)),
            ),
          ),
          barGroups: [
            for (final d in days)
              BarChartGroupData(x: _x(d.date, origin).round(), barRods: [
                BarChartRodData(
                  toY: d.value ?? 0,
                  width: math.max(3, 180 / math.max(days.length, 1)),
                  color: (goal != null && (d.value ?? 0) > goal! * 1.05)
                      ? FormioColors.meals
                      : FormioColors.meals.withValues(alpha: 0.55),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}

/// Un día del historial de calorías: consumidas (ámbar) y quemadas (rojo).
class CaloriesDay {
  const CaloriesDay(this.date, {required this.consumed, required this.burned});
  final DateTime date;
  final double consumed;
  final double burned;
}

/// Barras de kcal consumidas por día (ámbar, pilar comidas), barras más chicas
/// de kcal quemadas (rojo, entrenamiento y cinta) y línea punteada del objetivo.
class CaloriesHistoryChart extends StatelessWidget {
  const CaloriesHistoryChart({super.key, required this.days, this.goal, this.height = 220});
  final List<CaloriesDay> days;
  final double? goal;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (!days.any((d) => d.consumed > 0 || d.burned > 0)) {
      return EmptyHint(key: const Key('chart.calories.empty'), height: height, icon: FormioIcons.meals, message: _noMealsMessage);
    }
    final origin = DateTime(days.first.date.year, days.first.date.month, days.first.date.day);
    final span = _x(days.last.date, origin);
    final n = span.round() + 1;
    final maxV = [...days.map((d) => math.max(d.consumed, d.burned)), goal ?? 0].reduce(math.max);
    // Ancho por día: las quemadas van al lado, más angostas.
    final slot = 260 / math.max(days.length, 1);
    final wide = slot.clamp(3.0, 18.0);
    final narrow = (wide * 0.5).clamp(2.0, 9.0);
    return _Sized(
      height: height,
      builder: (w) => BarChart(
        BarChartData(
          maxY: maxV <= 0 ? 100 : maxV * 1.15,
          gridData: _grid(),
          borderData: FlBorderData(show: false),
          titlesData: _barTitles(
            origin: origin,
            step: axisLabelStepFor(n, w - _leftReserved - _rightReserved),
            left: (v) => v >= 1000 ? '${(v / 1000).toStringAsFixed(1)}k' : v.toStringAsFixed(0),
          ),
          extraLinesData: ExtraLinesData(horizontalLines: [
            if (goal != null)
              HorizontalLine(
                y: goal!,
                color: FormioColors.textSecondary,
                strokeWidth: 1.2,
                dashArray: [6, 4],
              ),
          ]),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => FormioColors.surface,
              getTooltipItem: (g, _, r, i) => BarTooltipItem(
                '${i == 0 ? 'comiste' : 'quemaste'} ${Fmt.integer(r.toY)} kcal',
                FormioText.mono(size: 11, color: i == 0 ? FormioColors.meals : FormioColors.training),
              ),
            ),
          ),
          barGroups: [
            for (final d in days)
              BarChartGroupData(
                x: _x(d.date, origin).round(),
                barsSpace: 1.5,
                barRods: [
                  BarChartRodData(
                    toY: d.consumed,
                    width: wide,
                    color: FormioColors.meals,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
                  ),
                  BarChartRodData(
                    toY: d.burned,
                    width: narrow,
                    color: FormioColors.training,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Serie simple (medidas, cargas por ejercicio).
class SimpleLineChart extends StatelessWidget {
  const SimpleLineChart({super.key, required this.points, required this.color, this.unit = '', this.height = 180});
  final List<DayValue> points;
  final Color color;
  final String unit;
  final double height;

  @override
  Widget build(BuildContext context) {
    final pts = points.where((p) => p.value != null).toList()..sort((a, b) => a.date.compareTo(b.date));
    if (pts.length < 2) {
      return EmptyHint(
        height: height,
        icon: Sym.showChart,
        message: pts.isEmpty ? 'Todavía no hay registros.' : 'Hace falta un registro más para el gráfico.',
      );
    }
    final origin = DateTime(pts.first.date.year, pts.first.date.month, pts.first.date.day);
    final vals = pts.map((e) => e.value!);
    final minY = vals.reduce(math.min);
    final maxY = vals.reduce(math.max);
    final pad = math.max(1.0, (maxY - minY) * 0.15);
    final span = math.max(1.0, _x(pts.last.date, origin));
    final days = span.round() + 1;
    return _Sized(
      height: height,
      builder: (w) => LineChart(LineChartData(
        minY: (minY - pad).floorToDouble(),
        maxY: (maxY + pad).ceilToDouble(),
        minX: 0,
        maxX: span,
        gridData: _grid(),
        borderData: FlBorderData(show: false),
        titlesData: _titles(
          origin: origin,
          step: axisLabelStepFor(days, w - _leftReserved - _rightReserved),
          left: (v) => v.toStringAsFixed(0),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => FormioColors.surface,
            getTooltipItems: (s) =>
                s.map((e) => LineTooltipItem('${Fmt.dec(e.y)} $unit', FormioText.mono(size: 11, color: color))).toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [for (final p in pts) FlSpot(_x(p.date, origin), p.value!)],
            color: color,
            barWidth: 2.5,
            isCurved: false,
            dotData: FlDotData(
              getDotPainter: (_, _, _, _) => FlDotCirclePainter(radius: 3, color: color, strokeWidth: 0),
            ),
          ),
        ],
      )),
    );
  }
}

/// Anillo de progreso (kcal consumidas vs objetivo).
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    required this.max,
    required this.color,
    this.size = 120,
    this.stroke = 10,
    this.child,
  });

  final double value;
  final double max;
  final Color color;
  final double size;
  final double stroke;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final pct = max <= 0 ? 0.0 : value / max;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _RingPainter(pct: pct, color: color, stroke: stroke),
        child: Center(child: child),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.pct, required this.color, required this.stroke});
  final double pct;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset(stroke / 2, stroke / 2) & Size(size.width - stroke, size.height - stroke);
    final track = Paint()
      ..color = FormioColors.surface
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    final main = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * pct.clamp(0, 1), false, main);
    if (pct > 1) {
      // Exceso por encima del objetivo, en rojo.
      final over = Paint()
        ..color = FormioColors.red
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke;
      canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * (pct - 1).clamp(0, 1), false, over);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.pct != pct || old.color != color;
}
