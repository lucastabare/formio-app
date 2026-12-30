// Goldens de Inicio, Peso y Gym a 360x800 con datos de ejemplo.
//
// Regenerar después de un cambio visual buscado:
//   flutter test test/ui/golden_test.dart --update-goldens
//
// Llevan el tag "golden": el texto se rasteriza distinto en cada sistema
// operativo, así que el CI (Linux) los saltea y se corren en la máquina donde
// se generaron (`flutter test` local los incluye).
@Tags(['golden'])
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formio/app.dart';

import '../helpers/app_harness.dart';
import '../helpers/fake_backend.dart';
import '../helpers/fonts.dart';

/// Tolera diferencias mínimas de antialiasing (hasta 0,5 % de píxeles).
class _TolerantComparator extends LocalFileComparator {
  _TolerantComparator(super.testFile);

  static const tolerance = 0.005;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(imageBytes, await getGoldenBytes(golden));
    if (result.passed || result.diffPercent <= tolerance) {
      result.dispose();
      return true;
    }
    final error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }
}

const screens = {'inicio': '/inicio', 'peso': '/peso', 'gym': '/gym'};

void main() {
  setUpAll(() async {
    await loadAppFonts();
    final current = goldenFileComparator;
    if (current is LocalFileComparator) {
      goldenFileComparator = _TolerantComparator(Uri.parse('${current.basedir}golden_test.dart'));
    }
  });

  for (final s in screens.entries) {
    testWidgets('golden ${s.key} 360x800', (tester) async {
      await pumpFormio(tester, backend: FakeBackend.sample(), size: phoneSizes['360x800']!, location: s.value);
      await expectLater(find.byType(FormioApp), matchesGoldenFile('goldens/${s.key}_360x800.png'));
    });
  }
}
