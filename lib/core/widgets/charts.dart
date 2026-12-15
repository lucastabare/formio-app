import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../theme/formio_tokens.dart';
import '../utils/format.dart';

/// Punto de serie temporal.
class DayValue {
  const DayValue(this.date, this.value);
  final DateTime date;
  final double? value;
}

double _x(DateTime d, DateTime origin) => DateTime(d.year, d.month, d.day).difference(origin).inDays.toDouble();

FlTitlesData _titles({
  required DateTime origin,
  required double spanDays,
  String Function(double)? left,
  double leftReserved = 40,
}) {
  final step = math.max(1.0, (spanDays / 4).roundToDouble());
  return FlTitlesData(
    topTitles: const AxisTitles(),
    rightTitles: const AxisTitles(),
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
        interval: step,
        getTitlesWidget: (v, meta) {
          if (v != v.roundToDouble()) return const SizedBox.shrink();
          final d = origin.add(Duration(days: v.round()));
          return SideTitleWidget(
            meta: meta,
            child: Text(Fmt.dayMonth(d), style: const TextStyle(fontSize: 10, color: FormioColors.textDisabled)),
          );
        },
      ),
    ),
  );
}

FlGridData _grid() => FlGridData(
      drawVerticalLine: false,
      getDrawingHorizontalLine: (_) => const FlLine(color: FormioColors.border, strokeWidth: 1, dashArray: [3, 4]),
    );

/// Peso diario (puntos), media móvil de 7 días (línea) y línea de objetivo.
class WeightChart extends StatelessWidget {
  const WeightChart({
    super.key,
    required this.daily,
    required this.movingAverage,
    this.goalKg,
    this.height = 220,
  });

  final List<DayValue> daily;
  final List<DayValue> movingAverage;
  final double? goalKg;
  final double height;

  @override
  Widget build(BuildContext context) {
    final pts = daily.where((d) => d.value != null).toList();
    if (pts.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(child: Text('Todavía no hay pesos cargados.', style: TextStyle(color: FormioColors.textSecondary))),
      );
    }
    final origin = DateTime(pts.first.date.year, pts.first.date.month, pts.first.date.day);
    final values = [
      ...pts.map((e) => e.value!),
      ...movingAverage.where((e) => e.value != null).map((e) => e.value!),
    ];
    // La línea de objetivo solo entra en escala si no aplasta el gráfico.
    var minY = values.reduce(math.min);
    var maxY = values.reduce(math.max);
    final goal = goalKg;
    final showGoal = goal != null && goal >= minY - 8;
    if (showGoal) {
      minY = math.min(minY, goal);
      maxY = math.max(maxY, goal);
    }
    minY = (minY - 1).floorToDouble();
    maxY = (maxY + 1).ceilToDouble();
    final span = math.max(1.0, _x(pts.last.date, origin));

    const color = FormioColors.weight;
    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minY: minY,
          maxY: maxY,
          minX: 0,
          maxX: span,
          gridData: _grid(),
          borderData: FlBorderData(show: false),
          titlesData: _titles(origin: origin, spanDays: span, left: (v) => v.toStringAsFixed(0)),
          extraLinesData: ExtraLinesData(horizontalLines: [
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
                        '${s.barIndex == 0 ? 'peso' : 'media 7d'} ${Fmt.kg(s.y)}',
                        FormioText.mono(size: 11, color: s.barIndex == 0 ? color : FormioColors.textSecondary),
                      ))
                  .toList(),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [for (final p in pts) FlSpot(_x(p.date, origin), p.value!)],
              color: color.withValues(alpha: 0.35),
              barWidth: 1,
              dotData: FlDotData(
                getDotPainter: (_, _, _, _) =>
                    FlDotCirclePainter(radius: 2.5, color: color, strokeWidth: 0, strokeColor: Colors.transparent),
              ),
            ),
            LineChartBarData(
              spots: [
                for (final p in movingAverage)
                  if (p.value != null) FlSpot(_x(p.date, origin), p.value!),
              ],
              color: color,
              barWidth: 2.5,
              isCurved: true,
              preventCurveOverShooting: true,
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
          ],
        ),
      ),
    );
  }
}

/// Barras de kcal por día con línea de objetivo (color del pilar comidas).
class KcalBarChart extends StatelessWidget {
  const KcalBarChart({super.key, required this.days, this.goal, this.height = 120});
  final List<DayValue> days;
  final double? goal;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) return SizedBox(height: height);
    final origin = DateTime(days.first.date.year, days.first.date.month, days.first.date.day);
    final maxV = [...days.map((d) => d.value ?? 0), goal ?? 0].reduce(math.max);
    final span = _x(days.last.date, origin);
    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          maxY: maxV <= 0 ? 100 : maxV * 1.15,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: _titles(origin: origin, spanDays: span, left: (v) => '${(v / 1000).toStringAsFixed(1)}k'),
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
      return SizedBox(
        height: height,
        child: const Center(
            child: Text('Hacen falta al menos 2 registros para el gráfico.', style: TextStyle(color: FormioColors.textSecondary))),
      );
    }
    final origin = DateTime(pts.first.date.year, pts.first.date.month, pts.first.date.day);
    final vals = pts.map((e) => e.value!);
    final minY = vals.reduce(math.min);
    final maxY = vals.reduce(math.max);
    final pad = math.max(1.0, (maxY - minY) * 0.15);
    final span = math.max(1.0, _x(pts.last.date, origin));
    return SizedBox(
      height: height,
      child: LineChart(LineChartData(
        minY: (minY - pad).floorToDouble(),
        maxY: (maxY + pad).ceilToDouble(),
        minX: 0,
        maxX: span,
        gridData: _grid(),
        borderData: FlBorderData(show: false),
        titlesData: _titles(origin: origin, spanDays: span, left: (v) => v.toStringAsFixed(0)),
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
