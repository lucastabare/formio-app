// Regresiones de UI concretas: íconos de la barra inferior, FAB del Coach,
// etiquetas de los ejes, estados vacíos, gráfico de peso con pocos pesajes y
// miniaturas/detalle de ejercicios.
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formio/core/theme/app_theme.dart';
import 'package:formio/core/theme/formio_tokens.dart';
import 'package:formio/core/widgets/app_shell.dart';
import 'package:formio/core/widgets/charts.dart';
import 'package:formio/features/gym/presentation/exercise_animation.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../helpers/app_harness.dart';
import '../helpers/fake_backend.dart';
import '../helpers/fonts.dart';

final _axisDate = RegExp(r'^\d{1,2}/\d{1,2}$');

/// Monta [child] solo, con el tema de la app, en un ancho de [width].
Future<void> pumpAlone(WidgetTester tester, Widget child, {double width = 328}) async {
  await initializeDateFormatting('es_AR');
  tester.view.physicalSize = const Size(360, 800) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.dark,
    home: Scaffold(body: Center(child: SizedBox(width: width, child: child))),
  ));
  await tester.pump();
}

/// Fechas del eje X dibujadas: ninguna se encima con otra.
List<Rect> expectAxisLabelsApart(WidgetTester tester, {int max = kMaxAxisLabels}) {
  final rects = [
    for (final e in find.byType(Text).evaluate())
      if (_axisDate.hasMatch((e.widget as Text).data ?? '')) tester.getRect(find.byWidget(e.widget)),
  ]..sort((a, b) => a.left.compareTo(b.left));
  expect(rects.length, inInclusiveRange(2, max), reason: 'entre 2 y $max fechas en el eje');
  for (var i = 1; i < rects.length; i++) {
    expect(rects[i].left, greaterThan(rects[i - 1].right + 4),
        reason: 'la fecha ${i + 1} se encima con la anterior (${rects[i - 1]} / ${rects[i]})');
  }
  return rects;
}

List<DayValue> days(int n, double Function(int i) v) =>
    [for (var i = 0; i < n; i++) DayValue(DateTime(2026, 11, 15).add(Duration(days: i)), v(i))];

void main() {
  setUpAll(loadAppFonts);

  group('barra inferior', () {
    testWidgets('inactivas en contorno gris y activa rellena en blanco sobre el indicador', (tester) async {
      await pumpFormio(tester, backend: FakeBackend.sample(), size: phoneSizes['360x800']!, location: '/peso');
      final bar = find.byType(NavigationBar);
      expect(tester.widget<NavigationBar>(bar).selectedIndex, 1);

      final icons = tester.widgetList<Icon>(find.descendant(of: bar, matching: find.byType(Icon))).toList();
      expect(icons, hasLength(AppShell.tabs.length));
      for (final (i, icon) in icons.indexed) {
        if (i == 1) {
          expect(icon.icon!.fontFamily, 'FormioSymbolsFilled');
          expect(icon.color, FormioColors.textPrimary);
        } else {
          expect(icon.icon!.fontFamily, 'FormioSymbols', reason: 'pestaña $i en contorno');
          expect(icon.color, FormioColors.textSecondary, reason: 'pestaña $i visible en gris');
        }
      }
      final theme = Theme.of(tester.element(bar)).navigationBarTheme;
      expect(theme.indicatorColor, FormioColors.navIndicator);
    });

    test('contraste de los íconos contra el fondo de la barra (≥ 4.5:1)', () {
      double ratio(Color a, Color b) {
        final (la, lb) = (a.computeLuminance(), b.computeLuminance());
        return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
      }

      final barBg = AppTheme.dark.navigationBarTheme.backgroundColor ?? FormioColors.card;
      expect(ratio(FormioColors.textSecondary, barBg), greaterThanOrEqualTo(4.5));
      expect(ratio(FormioColors.textPrimary, FormioColors.navIndicator), greaterThanOrEqualTo(4.5));
    });
  });

  group('FAB del Coach', () {
    testWidgets('circular de 48 dp, solo ícono, encima de la barra', (tester) async {
      await pumpFormio(tester, backend: FakeBackend.sample(), size: phoneSizes['360x800']!, location: '/inicio');
      final fab = find.byKey(const Key('coach.fab'));
      expect(tester.getSize(fab), const Size(48, 48));
      expect(find.descendant(of: fab, matching: find.byType(Text)), findsNothing);
      expect(tester.getRect(fab).bottom, lessThanOrEqualTo(tester.getRect(find.byType(NavigationBar)).top));
      expect(tester.getRect(fab).right, greaterThan(360 - 48 - 24));
    });

    testWidgets('se oculta al bajar y vuelve al subir', (tester) async {
      await pumpFormio(tester, backend: FakeBackend.sample(), size: phoneSizes['360x800']!, location: '/inicio');
      bool visible() => tester.widget<CoachFab>(find.byType(CoachFab)).visible;
      expect(visible(), isTrue);

      await tester.drag(find.byKey(const Key('home.list')), const Offset(0, -300));
      await settle(tester, frames: 4);
      expect(visible(), isFalse);
      expect(tester.widget<IgnorePointer>(
        find.ancestor(of: find.byKey(const Key('coach.fab')), matching: find.byType(IgnorePointer)).first,
      ).ignoring, isTrue);

      await tester.drag(find.byKey(const Key('home.list')), const Offset(0, 150));
      await settle(tester, frames: 4);
      expect(visible(), isTrue);
    });
  });

  group('ejes de fechas', () {
    test('paso: como máximo 6 etiquetas y al menos 44 px entre ellas', () {
      expect(axisLabelStep(7), 2);
      expect(axisLabelStep(30), 5);
      expect(axisLabelStep(90), 15);
      // 30 días en 260 px: 5 días darían 43 px → paso 6.
      expect(axisLabelStepFor(30, 260), 6);
      expect(axisLabelStepFor(7, 1000), 2);
      for (final n in [2, 7, 14, 30, 60, 90, 365]) {
        for (final w in [180.0, 240.0, 276.0, 400.0]) {
          final step = axisLabelStepFor(n, w);
          expect((n / step).ceil(), lessThanOrEqualTo(kMaxAxisLabels), reason: '$n días en $w px');
          if (n > 1) expect(w * step / n, greaterThanOrEqualTo(kMinAxisLabelGap - 0.01));
        }
      }
    });

    for (final n in [7, 30]) {
      for (final width in [328.0, 288.0]) {
        testWidgets('kcal por día, $n días en $width px: fechas cortas sin encimarse', (tester) async {
          await pumpAlone(tester, KcalBarChart(days: days(n, (i) => 1800.0 + i * 10), goal: 2200), width: width);
          final rects = expectAxisLabelsApart(tester);
          expect(rects.length, greaterThanOrEqualTo(3));
        });

        testWidgets('historial de calorías, $n días en $width px', (tester) async {
          await pumpAlone(
            tester,
            CaloriesHistoryChart(
              days: [for (final d in days(n, (i) => 2000)) CaloriesDay(d.date, consumed: 2100, burned: 300)],
              goal: 2200,
            ),
            width: width,
          );
          expectAxisLabelsApart(tester);
        });
      }
    }

    for (final n in [5, 30, 90]) {
      testWidgets('peso, $n días: fechas sin encimarse', (tester) async {
        await pumpAlone(
          tester,
          WeightChart(daily: days(n, (i) => 110 - i * 0.1), movingAverage: days(n, (i) => 110 - i * 0.1), goalKg: 100),
          width: 288,
        );
        expectAxisLabelsApart(tester);
      });
    }
  });

  group('estados vacíos', () {
    testWidgets('kcal por día sin datos', (tester) async {
      await pumpAlone(tester, KcalBarChart(days: days(30, (_) => 0), goal: 2200));
      expect(find.byKey(const Key('chart.kcal.empty')), findsOneWidget);
      expect(find.text('Todavía no cargaste comidas. Registrá la primera'), findsOneWidget);
      expect(find.byType(BarChart), findsNothing);
    });

    testWidgets('historial de calorías sin datos', (tester) async {
      await pumpAlone(tester, CaloriesHistoryChart(days: [
        for (final d in days(7, (_) => 0)) CaloriesDay(d.date, consumed: 0, burned: 0),
      ]));
      expect(find.byKey(const Key('chart.calories.empty')), findsOneWidget);
      expect(find.byType(BarChart), findsNothing);
    });

    testWidgets('peso sin pesajes', (tester) async {
      await pumpAlone(tester, const WeightChart(daily: [], movingAverage: []));
      expect(find.byKey(const Key('chart.weight.empty')), findsOneWidget);
      expect(find.byType(LineChart), findsNothing);
    });
  });

  group('gráfico de peso', () {
    LineChartData data(WidgetTester tester) => tester.widget<LineChart>(find.byType(LineChart)).data;

    testWidgets('con menos de 3 pesajes: solo puntos, sin media móvil, con aviso', (tester) async {
      await pumpAlone(
        tester,
        WeightChart(daily: days(2, (i) => 105.0 - i), movingAverage: days(2, (i) => 105.0 - i), goalKg: 95),
      );
      expect(find.byKey(const Key('chart.weight.fewPoints')), findsOneWidget);
      expect(find.text('Cargá algunos días más para ver la tendencia'), findsOneWidget);
      final bars = data(tester).lineBarsData;
      expect(bars, hasLength(1), reason: 'sin media móvil');
      expect(bars.single.barWidth, 0, reason: 'sin línea entre puntos');
      expect(bars.single.dotData.show, isTrue);
    });

    testWidgets('con 3 o más: media móvil y ninguna curva suavizada', (tester) async {
      await pumpAlone(
        tester,
        WeightChart(daily: days(10, (i) => 105.0 - i * 0.2), movingAverage: days(10, (i) => 105.0 - i * 0.1), goalKg: 95),
      );
      expect(find.byKey(const Key('chart.weight.fewPoints')), findsNothing);
      final bars = data(tester).lineBarsData;
      expect(bars.length, greaterThanOrEqualTo(2));
      expect(bars.every((b) => !b.isCurved), isTrue);
    });
  });

  group('ejercicios del plan', () {
    testWidgets('cada ítem con miniatura de 56 dp y el detalle completo al tocarlo', (tester) async {
      await pumpFormio(tester, backend: FakeBackend.sample(), size: phoneSizes['360x800']!, location: '/gym');
      final row = find.byKey(const Key('exercise.row.prensa'));
      expect(row, findsOneWidget);
      final thumb = find.descendant(of: row, matching: find.byType(ExerciseThumbnail));
      expect(tester.getSize(thumb), const Size(56, 56));
      expect(find.descendant(of: thumb, matching: find.byKey(const ValueKey('img:https://formio.test/media/ej/1/0.jpg'))),
          findsOneWidget, reason: 'la miniatura es la primera imagen');

      await tester.tap(row);
      await settle(tester);
      expect(find.byKey(const Key('exercise.detail')), findsOneWidget);
      expect(find.byKey(const Key('exercise.prescription')), findsOneWidget);
      expect(find.text('4 × 10–12'), findsOneWidget);
      expect(find.byKey(const Key('exercise.muscles')), findsOneWidget);
      expect(find.byKey(const Key('exercise.equipment')), findsOneWidget);

      // Las 2 imágenes alternan cada 600 ms.
      double opacity(int i) => tester.widget<Opacity>(find.byKey(Key('exercise.frame$i'))).opacity;
      final first = opacity(0);
      await tester.pump(const Duration(milliseconds: 600));
      expect(opacity(0), isNot(first));
      expect(opacity(0) + opacity(1), 1);
      await tester.pump(const Duration(milliseconds: 600));
      expect(opacity(0), first);
    });

    testWidgets('sin imagen: placeholder con ícono y el detalle igual', (tester) async {
      await pumpFormio(tester, backend: FakeBackend.sample(), size: phoneSizes['360x800']!, location: '/gym');
      final row = find.byKey(const Key('exercise.row.remo'));
      expect(find.descendant(of: row, matching: find.byType(Icon)), findsWidgets);
      await tester.tap(row);
      await settle(tester);
      expect(find.byKey(const Key('exercise.noImage')), findsOneWidget);
      expect(find.byKey(const Key('exercise.prescription')), findsOneWidget);
    });
  });

  testWidgets('áreas táctiles de 48 dp en la barra superior y el FAB', (tester) async {
    await pumpFormio(tester, backend: FakeBackend.sample(), size: phoneSizes['320x640']!, location: '/inicio');
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  });
}
