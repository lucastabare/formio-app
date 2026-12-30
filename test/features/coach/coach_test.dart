import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formio/core/network/api_client.dart';
import 'package:formio/features/coach/domain/coach.dart';
import 'package:formio/features/coach/domain/receta.dart';
import 'package:formio/features/coach/presentation/coach_controller.dart';
import 'package:formio/features/coach/presentation/coach_screen.dart';

import '../../helpers/pump.dart';

const recetaJson = {
  'nombre': 'Pollo al horno con calabaza',
  'ingredientes': [
    {'nombre': 'pechuga de pollo', 'cantidad': '200 g'},
    {'nombre': 'calabaza', 'cantidad': '250 g'},
    {'nombre': 'aceite de oliva', 'cantidad': '1 cda'},
  ],
  'pasos': ['Precalentá el horno a 200 °C.', 'Cortá la calabaza en cubos.', 'Horneá todo 35 minutos.'],
  'kcalAprox': 520,
  'proteinaAprox': 48.5,
};

/// Texto con forma de receta pero sin el campo `receta`: ya no se detecta.
const textoConIngredientes = '''
Ingredientes:
- 200 g de pollo

Preparación:
1. Horneá.''';

class FakeCoachRepository implements CoachRepository {
  bool fail = false;
  bool limit = false;
  bool withRecipe = true;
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
    if (limit) {
      throw const ApiException(code: 'LIMITE_COACH', message: 'Límite diario', statusCode: 429);
    }
    return RespuestaCoach.fromJson({
      'conversacionId': 'c1',
      'mensajeId': 'm1',
      'respuesta': withRecipe ? 'Te quedan unas 900 kcal: te propongo esto.' : textoConIngredientes,
      'fechaHora': '2026-12-15T20:30:00',
      'receta': withRecipe ? recetaJson : null,
    });
  }
}

void main() {
  group('receta', () {
    test('POST /api/coach/mensaje: receta con la forma de la IA', () {
      final r = RespuestaCoach.fromJson({
        'conversacionId': 'c',
        'mensajeId': 'm',
        'respuesta': 'Te propongo...',
        'fechaHora': '2026-12-15T20:30:00',
        'receta': recetaJson,
      });
      final receta = r.receta!;
      expect(receta.titulo, 'Pollo al horno con calabaza');
      expect(receta.ingredientes, ['200 g pechuga de pollo', '250 g calabaza', '1 cda aceite de oliva']);
      expect(receta.pasos, hasLength(3));
      expect(receta.kcal, 520);
      expect(receta.proteinaG, 48.5);
      expect(receta.gramosEstimados, 450);
    });

    test('mensajes de la conversación: receta solo donde viene', () {
      final usuario = MensajeCoach.fromJson({'id': '1', 'rol': 'usuario', 'texto': '¿Qué ceno?', 'receta': null});
      final coach = MensajeCoach.fromJson({'id': '2', 'rol': 'coach', 'texto': 'Esto:', 'receta': recetaJson});
      final sinReceta = MensajeCoach.fromJson({'id': '3', 'rol': 'coach', 'texto': textoConIngredientes});
      expect(usuario.receta, isNull);
      expect(coach.receta?.titulo, 'Pollo al horno con calabaza');
      expect(sinReceta.receta, isNull);
      expect(Receta.tryParse(<String, dynamic>{}), isNull);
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
    expect(find.text('~520 kcal'), findsOneWidget);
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

  testWidgets('429 LIMITE_COACH: muestra el límite del día sin perder lo escrito', (tester) async {
    final repo = FakeCoachRepository()..limit = true;
    await pumpScreen(tester, const CoachScreen(),
        scaffold: false, overrides: [coachRepositoryProvider.overrideWithValue(repo)]);
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('coach.input')), '¿Qué desayuno mañana?');
    await tester.tap(find.byKey(const Key('coach.send')));
    await tester.pumpAndSettle();

    expect(find.text('Llegaste al límite de mensajes de hoy. Mañana seguimos.'), findsOneWidget);
    expect(find.text('¿Qué desayuno mañana?'), findsOneWidget);
    expect(repo.sent, hasLength(1));
  });

  testWidgets('respuesta sin campo receta: solo texto, sin card', (tester) async {
    final repo = FakeCoachRepository()..withRecipe = false;
    await pumpScreen(tester, const CoachScreen(),
        scaffold: false, overrides: [coachRepositoryProvider.overrideWithValue(repo)]);
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('coach.input')), '¿Qué ceno?');
    await tester.tap(find.byKey(const Key('coach.send')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Horneá'), findsOneWidget);
    expect(find.byKey(const Key('coach.recipe')), findsNothing);
  });
}
