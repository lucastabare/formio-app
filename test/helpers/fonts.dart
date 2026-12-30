import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

bool _loaded = false;

/// Carga las tipografías reales de la app (Space Grotesk, Inter, JetBrains
/// Mono y los íconos FormioSymbols). Sin esto los tests dibujan con "Ahem"
/// (cuadrados de ancho fijo) y ni los goldens ni las mediciones de texto se
/// parecen al teléfono.
Future<void> loadAppFonts() async {
  if (_loaded) return;
  TestWidgetsFlutterBinding.ensureInitialized();
  const families = {
    'SpaceGrotesk': ['500', '600', '700'],
    'Inter': ['400', '500', '600', '700'],
    'JetBrainsMono': ['400', '500', '700'],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final w in e.value) {
      loader.addFont(rootBundle.load('assets/fonts/${e.key}-$w.ttf'));
    }
    await loader.load();
  }
  // Íconos: las mismas fuentes estáticas que el APK (contorno y relleno).
  for (final (family, file) in [('FormioSymbols', 'Outline'), ('FormioSymbolsFilled', 'Filled')]) {
    await (FontLoader(family)..addFont(rootBundle.load('assets/fonts/FormioSymbols-$file.ttf'))).load();
  }
  // Íconos de Material que dibuja el propio Flutter (flecha de volver, de
  // los desplegables y de ExpansionTile): vienen con el SDK, no con la app.
  final material = _materialIconsFont();
  if (material != null) {
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(material.readAsBytesSync())))).load();
  }
  _loaded = true;
}

/// `<flutter>/bin/cache/artifacts/material_fonts/materialicons-regular.otf`,
/// buscado desde FLUTTER_ROOT o desde el flutter_tester que corre el test
/// (`<flutter>/bin/cache/artifacts/engine/<plataforma>/flutter_tester`).
File? _materialIconsFont() {
  final roots = <String>[
    if (Platform.environment['FLUTTER_ROOT'] case final r?) '$r/bin/cache/artifacts',
    File(Platform.resolvedExecutable).parent.parent.parent.path,
  ];
  for (final r in roots) {
    for (final name in ['materialicons-regular.otf', 'MaterialIcons-Regular.otf']) {
      final f = File('$r/material_fonts/$name');
      if (f.existsSync()) return f;
    }
  }
  return null;
}
