import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formio/app.dart';
import 'package:formio/core/router/app_router.dart';
import 'package:formio/core/theme/formio_tokens.dart';
import 'package:formio/features/gym/presentation/exercise_animation.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' show Intl;

import 'fake_backend.dart';

/// Tamaños de teléfono que tienen que verse bien (dp lógicos).
const phoneSizes = {'360x800': Size(360, 800), '320x640': Size(320, 640)};

/// Imágenes de ejercicios sin red: un bloque de color por URL.
Widget testImage(String url, {required Widget placeholder, required Widget error}) => ColoredBox(
      key: ValueKey('img:$url'),
      color: url.endsWith('1.jpg') ? const Color(0xFF3F3F46) : const Color(0xFF52525B),
    );

/// Monta la app completa (shell, router, AppBar, bottom bar y FAB reales) con
/// [backend] en un teléfono de [size] y navega a [location].
Future<ProviderContainer> pumpFormio(
  WidgetTester tester, {
  required FakeBackend backend,
  required Size size,
  String? location,
  double devicePixelRatio = 3,
}) async {
  Intl.defaultLocale = 'es_AR';
  await initializeDateFormatting('es_AR');
  tester.view.physicalSize = size * devicePixelRatio;
  tester.view.devicePixelRatio = devicePixelRatio;
  addTearDown(tester.view.reset);

  final container = ProviderContainer(overrides: [
    ...backend.overrides.cast(),
    networkImageBuilderProvider.overrideWithValue(testImage),
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const FormioApp()));
  await settle(tester);
  if (location != null) {
    container.read(routerProvider).go(location);
    await settle(tester);
  }
  return container;
}

/// Como pumpAndSettle pero acotado: hay animaciones infinitas (imágenes de
/// ejercicios cada 600 ms, cronómetros) que nunca "se asientan".
Future<void> settle(WidgetTester tester, {int frames = 12}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Recorre de arriba abajo cada lista vertical visible (también las que
/// aparecen al bajar), para que se construya y se mida todo el contenido: un
/// overflow fuera de pantalla no se detecta si nunca se construye.
Future<void> scrollThroughAll(WidgetTester tester) async {
  final visited = <ScrollableState>{};
  for (var pass = 0; pass < 4; pass++) {
    final pending = tester
        .stateList<ScrollableState>(find.byType(Scrollable))
        .where((s) => s.mounted && s.position.axis == Axis.vertical && !visited.contains(s))
        .toList();
    if (pending.isEmpty) break;
    for (final s in pending) {
      visited.add(s);
      if (!s.mounted || !s.position.hasContentDimensions) continue;
      var guard = 0;
      while (s.mounted && s.position.pixels < s.position.maxScrollExtent - 0.5 && guard++ < 60) {
        final p = s.position;
        p.jumpTo(math.min(p.pixels + p.viewportDimension * 0.7, p.maxScrollExtent));
        await tester.pump(const Duration(milliseconds: 50));
      }
      if (s.mounted) {
        s.position.jumpTo(s.position.minScrollExtent);
        await tester.pump(const Duration(milliseconds: 50));
      }
    }
  }
}

/// El último elemento de la lista principal no queda tapado por el FAB:
/// al final del scroll, el padding inferior de la lista es ≥ alto del FAB + 16.
void expectBottomClearance(WidgetTester tester, Finder list) {
  final w = tester.widget<ScrollView>(list);
  final pad = w is BoxScrollView ? (w.padding?.resolve(TextDirection.ltr).bottom ?? 0) : 0.0;
  expect(pad, greaterThanOrEqualTo(FormioSpace.fabSize + FormioSpace.lg),
      reason: 'La lista necesita padding inferior para que el FAB no tape el último elemento');
}
