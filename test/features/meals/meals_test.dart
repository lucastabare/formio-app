import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formio/core/utils/json.dart';
import 'package:formio/features/meals/domain/meals.dart';
import 'package:formio/features/meals/presentation/add_meal_screen.dart';
import 'package:formio/features/meals/presentation/meals_providers.dart';
import 'package:formio/features/meals/presentation/meals_screen.dart';

import '../../helpers/pump.dart';

class FakeMealsRepository implements MealsRepository {
  final created = <({TipoComida tipo, List<ItemDraft> items})>[];
  final requestedDays = <DateTime>[];
  String estimateOrigen = 'ia';

  @override
  Future<List<Comida>> day(DateTime fecha) async {
    requestedDays.add(fecha);
    return [
      Comida.fromJson({
        'id': 'c1',
        'fecha': apiDate(fecha),
        'tipo': 'almuerzo',
        'hora': '13:05:00',
        'kcalTotal': 650,
        'items': [
          {'id': 'i1', 'descripcion': 'Bife de cuadril', 'gramos': 200, 'kcal': 420, 'proteinaG': 52, 'origen': 'ia'},
          {'id': 'i2', 'descripcion': 'Arroz blanco', 'gramos': 180, 'kcal': 230, 'proteinaG': 4.3},
        ],
      }),
    ];
  }

  @override
  Future<ResumenDia> summary(DateTime fecha) async => ResumenDia.fromJson({
        'fecha': apiDate(fecha),
        'consumido': {'kcal': 650, 'proteinaG': 56.3, 'carbohidratosG': 50, 'grasaG': 20},
        'objetivo': {'kcal': 2210, 'proteinaG': 136},
        'restanteKcal': 1560,
        'restanteProteinaG': 79.7,
        'cantidadComidas': 1,
      });

  @override
  Future<List<Alimento>> searchFoods(String query, {int limite = 30}) async => [
        const Alimento(id: 'a1', nombre: 'Huevo', kcalPor100g: 143, proteinaPor100g: 12.6, gramosPorUnidad: 50, nombreUnidad: 'unidad'),
      ];

  @override
  Future<Comida> create({
    required DateTime fecha,
    required TipoComida tipo,
    String? hora,
    String? nota,
    required List<ItemDraft> items,
  }) async {
    created.add((tipo: tipo, items: items));
    return Comida(id: 'n', fecha: fecha, tipo: tipo, kcalTotal: 0);
  }

  @override
  Future<Comida> addItem(String comidaId, ItemDraft item) async => throw UnimplementedError();
  @override
  Future<Comida> removeItem(String comidaId, String itemId) async => throw UnimplementedError();
  @override
  Future<void> delete(String comidaId) async {}

  @override
  Future<Estimacion> estimate(String texto) async => Estimacion.fromJson({
        'origen': estimateOrigen,
        'items': [
          {'descripcion': 'Huevo', 'gramos': 100, 'kcal': 143, 'proteinaG': 12.6, 'carbohidratosG': 0.7, 'grasaG': 9.5},
          {'alimentoId': 'pan', 'descripcion': 'Tostada', 'gramos': 30, 'kcal': 80},
        ],
      });
}

void main() {
  group('dominio', () {
    test('withGrams escala kcal y macros', () {
      const d = ItemDraft(descripcion: 'Arroz', gramos: 100, kcal: 130, proteinaG: 2.7, carbohidratosG: 28, grasaG: 0.3);
      final x = d.withGrams(250);
      expect(x.kcal, closeTo(325, 1e-9));
      expect(x.proteinaG, closeTo(6.75, 1e-9));
      expect(x.grasaG, closeTo(0.75, 1e-9));
    });

    test('Alimento.toDraft usa la unidad y calcula por 100 g', () {
      const a = Alimento(id: 'a', nombre: 'Huevo', kcalPor100g: 143, proteinaPor100g: 12.6, gramosPorUnidad: 50);
      final d = a.toDraft();
      expect(d.gramos, 50);
      expect(d.kcal, closeTo(71.5, 1e-9));
      expect(d.alimentoId, 'a');
    });

    test('ItemDraft.toJson respeta el contrato ItemInput', () {
      const d = ItemDraft(descripcion: 'Libre', gramos: 120.456, kcal: 99.6, proteinaG: 12.34, origen: 'manual');
      expect(d.toJson(), {'descripcion': 'Libre', 'gramos': 120.46, 'kcal': 100, 'proteinaG': 12.3, 'origen': 'manual'});
      expect(d.withGrams(240).origen, 'manual');
    });

    test('Estimacion: cada ítem conserva el origen (propio o el general)', () {
      final e = Estimacion.fromJson({
        'origen': 'ia',
        'items': [
          {'descripcion': 'Huevo', 'gramos': 100, 'kcal': 143},
          {'descripcion': 'Arroz', 'gramos': 150, 'kcal': 195, 'origen': 'catalogo'},
        ],
      });
      expect(e.items.map((i) => i.origen), ['ia', 'catalogo']);
      expect(e.items.first.toJson()['origen'], 'ia');
    });

    test('TipoComida acepta colación con o sin tilde', () {
      expect(TipoComida.parse('colacion'), TipoComida.colacion);
      expect(TipoComida.parse('colación'), TipoComida.colacion);
      expect(TipoComida.colacion.api, 'colacion');
    });
  });

  testWidgets('Comidas: resumen, ítems y navegación entre días', (tester) async {
    final repo = FakeMealsRepository();
    await pumpScreen(tester, const MealsScreen(), overrides: [mealsRepositoryProvider.overrideWithValue(repo)]);
    await tester.pumpAndSettle();

    expect(find.text('Hoy'), findsOneWidget);
    expect(find.text('Te quedan 1.560 kcal'), findsOneWidget);
    expect(find.text('Bife de cuadril'), findsOneWidget);
    expect(find.text('13:05'), findsOneWidget);

    await tester.tap(find.byKey(const Key('meals.prevDay')));
    await tester.pumpAndSettle();
    expect(find.text('Ayer'), findsOneWidget);
    expect(repo.requestedDays.last, dateOnly(DateTime.now()).subtract(const Duration(days: 1)));
  });

  testWidgets('alta por texto libre: estima, se editan gramos y guarda', (tester) async {
    final repo = FakeMealsRepository();
    await pumpScreen(
      tester,
      AddMealScreen(fecha: dateOnly(DateTime.now()), tipo: TipoComida.desayuno, initialText: ''),
      overrides: [mealsRepositoryProvider.overrideWithValue(repo)],
      scaffold: false,
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('meal.text')), '2 huevos y una tostada');
    await tester.tap(find.byKey(const Key('meal.estimate')));
    await tester.pumpAndSettle();
    expect(find.text('Huevo'), findsOneWidget);
    expect(find.text('Tostada'), findsOneWidget);
    expect(find.textContaining('Estimado con IA'), findsOneWidget);

    // Editar gramos del huevo: 100 → 200 escala las kcal.
    await tester.tap(find.byKey(const Key('draft.0')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('item.grams')), '200');
    await tester.tap(find.byKey(const Key('item.ok')));
    await tester.pumpAndSettle();
    expect(find.text('286 kcal'), findsOneWidget);

    await tester.tap(find.byKey(const Key('meal.save')));
    await tester.pumpAndSettle();
    expect(repo.created, hasLength(1));
    expect(repo.created.single.tipo, TipoComida.desayuno);
    expect(repo.created.single.items.first.gramos, 200);
    expect(repo.created.single.items.first.kcal, closeTo(286, 1e-9));
    expect(repo.created.single.items.last.alimentoId, 'pan');
  });

  testWidgets('estimación de respaldo avisa que la IA no está', (tester) async {
    final repo = FakeMealsRepository()..estimateOrigen = 'catalogo';
    await pumpScreen(
      tester,
      AddMealScreen(fecha: dateOnly(DateTime.now()), initialText: 'huevo'),
      overrides: [mealsRepositoryProvider.overrideWithValue(repo)],
      scaffold: false,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('meal.estimate')));
    await tester.pumpAndSettle();
    expect(find.textContaining('estimado con el catálogo'), findsOneWidget);
  });
}
