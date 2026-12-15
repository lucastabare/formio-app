import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formio/core/network/api_client.dart';
import 'package:formio/features/coach/domain/coach.dart';
import 'package:formio/features/coach/domain/recipe_parser.dart';
import 'package:formio/features/coach/presentation/coach_controller.dart';
import 'package:formio/features/coach/presentation/coach_screen.dart';

import '../../helpers/pump.dart';

const markdownRecipe = '''
¡Dale! Con lo que te queda hoy (unas 900 kcal) te propongo esto:

**Pollo al horno con calabaza**

Ingredientes:
- 200 g de pechuga de pollo
- 250 g de calabaza
- 1 cda de aceite de oliva

Preparación:
1. Precalentá el horno a 200 °C.
2. Cortá la calabaza en cubos y condimentá.
3. Horneá todo 35 minutos.

Aporte aproximado: 520 kcal y 48 g de proteína.

¿Querés otra opción sin horno?''';

const jsonRecipe = '''
Te paso una opción rápida:
```json
{"titulo": "Omelette de claras", "ingredientes": [{"cantidad": "4", "nombre": "claras"}, "50 g de queso magro"], "pasos": ["Batí", "Cociná"], "kcal": 210, "proteinaG": 26}
```
Avisame si la hacés.''';

class FakeCoachRepository implements CoachRepository {
  bool fail = false;
  final sent = <(String, String?)>[];

  @override
  Future<List<Conversacion>> conversations() async => [];
  @override
  Future<(Conversacion, List<MensajeCoach>)> conversation(String id) async => throw UnimplementedError();
  @override
  Future<RespuestaCoach> send(String texto, {String? conversacionId}) async {
    sent.add((texto, conversacionId));
    if (fail) {
      throw const ApiException(code: 'IA_NO_DISPONIBLE', message: 'IA caída', statusCode: 503);
    }
    return const RespuestaCoach(conversacionId: 'c1', mensajeId: 'm1', respuesta: markdownRecipe);
  }
}

void main() {
  group('parser de recetas', () {
    test('markdown: título, ingredientes, pasos, kcal, proteína y texto alrededor', () {
      final segs = parseCoachResponse(markdownRecipe);
      expect(segs, hasLength(3));
      expect((segs[0] as TextSegment).text, contains('te propongo esto'));
      final r = (segs[1] as RecipeSegment).receta;
      expect(r.titulo, 'Pollo al horno con calabaza');
      expect(r.ingredientes, ['200 g de pechuga de pollo', '250 g de calabaza', '1 cda de aceite de oliva']);
      expect(r.pasos, hasLength(3));
      expect(r.pasos.first, 'Precalentá el horno a 200 °C.');
      expect(r.kcal, 520);
      expect(r.proteinaG, 48);
      expect(r.gramosEstimados, 450);
      expect((segs[2] as TextSegment).text, '¿Querés otra opción sin horno?');
    });

    test('bloque JSON', () {
      final segs = parseCoachResponse(jsonRecipe);
      final r = segs.whereType<RecipeSegment>().single.receta;
      expect(r.titulo, 'Omelette de claras');
      expect(r.ingredientes, ['4 claras', '50 g de queso magro']);
      expect(r.kcal, 210);
      expect(r.proteinaG, 26);
      expect(segs.whereType<TextSegment>().map((t) => t.text.trim()), ['Te paso una opción rápida:', 'Avisame si la hacés.']);
    });

    test('objeto receta de la IA (si la API lo reenvía)', () {
      final r = RespuestaCoach.fromJson({
        'conversacionId': 'c',
        'mensajeId': 'm',
        'respuesta': 'Te quedan unas 1000 kcal: te propongo...',
        'receta': {
          'nombre': 'Pollo al horno con calabaza',
          'ingredientes': [
            {'nombre': 'pechuga de pollo', 'cantidad': '200 g'},
            {'nombre': 'calabaza', 'cantidad': '250 g'},
          ],
          'pasos': ['Precalentar el horno.'],
          'kcalAprox': 520,
          'proteinaAprox': 48.5,
        },
      });
      final segs = parseCoachResponse(r.respuesta, receta: r.receta);
      expect(segs.first, isA<TextSegment>());
      final receta = (segs.last as RecipeSegment).receta;
      expect(receta.titulo, 'Pollo al horno con calabaza');
      expect(receta.ingredientes, ['200 g pechuga de pollo', '250 g calabaza']);
      expect(receta.kcal, 520);
      expect(receta.proteinaG, 48.5);
    });

    test('texto sin receta queda igual', () {
      final segs = parseCoachResponse('Vas muy bien: bajaste 0,6 kg esta semana.');
      expect(segs.single, isA<TextSegment>());
    });
  });

  testWidgets('chat: envía, muestra la receta como card', (tester) async {
    final repo = FakeCoachRepository();
    await pumpScreen(tester, const CoachScreen(),
        scaffold: false, overrides: [coachRepositoryProvider.overrideWithValue(repo)]);
    await tester.pumpAndSettle();
    expect(find.text('Tu coach conoce tu día'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('coach.input')), '¿Qué ceno?');
    await tester.tap(find.byKey(const Key('coach.send')));
    await tester.pumpAndSettle();

    expect(repo.sent.single, ('¿Qué ceno?', null));
    expect(find.text('¿Qué ceno?'), findsOneWidget);
    expect(find.byKey(const Key('coach.recipe')), findsOneWidget);
    expect(find.text('≈ 520 kcal'), findsOneWidget);
    expect(find.byKey(const Key('coach.registerRecipe')), findsOneWidget);
  });

  testWidgets('IA no disponible: avisa y devuelve el texto al input', (tester) async {
    final repo = FakeCoachRepository()..fail = true;
    await pumpScreen(tester, const CoachScreen(),
        scaffold: false, overrides: [coachRepositoryProvider.overrideWithValue(repo)]);
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('coach.input')), 'hola');
    await tester.tap(find.byKey(const Key('coach.send')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('coach.error')), findsOneWidget);
    expect(find.text('hola'), findsOneWidget); // vuelve al input, no queda como mensaje
  });
}
