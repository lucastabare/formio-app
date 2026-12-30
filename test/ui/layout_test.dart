// Cada pantalla principal, a 360x800 y 320x640, con datos vacíos y con datos
// de ejemplo pensados para estirar el layout (nombres largos, números de 4-5
// cifras, 30 días de serie). Un RenderFlex overflow o cualquier otra excepción
// de layout hace fallar el test: flutter_test los reporta como error, y además
// se verifica tester.takeException().
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';
import '../helpers/fake_backend.dart';
import '../helpers/fonts.dart';

/// Pantalla → ruta.
const screens = {
  'Inicio': '/inicio',
  'Peso': '/peso',
  'Peso › Mediciones': '/peso?tab=mediciones',
  'Comidas › Día': '/comidas',
  'Comidas › Historial': '/comidas?tab=historial',
  'Comidas › Agregar': '/comidas/agregar',
  'Gym › Plan': '/gym',
  'Gym › Cinta': '/gym?tab=cinta',
  'Gym › Historial': '/gym/historial',
  'Gym › Sesión': '/gym/sesion?start=1',
  'Gym › Ejercicio': '/gym/ejercicio/e1',
  'Cinta › Sesión': '/cinta/sesion',
  'Cuenta': '/cuenta',
  'Cuenta › Mis datos': '/cuenta/datos',
  'Coach': '/coach',
  'Notificaciones': '/notificaciones',
};

/// Listas principales del shell: su padding inferior deja libre el FAB.
const shellLists = {
  '/inicio': 'home.list',
  '/peso': 'weight.list',
  '/peso?tab=mediciones': 'measurements.list',
  '/comidas': 'meals.list',
  '/comidas?tab=historial': 'calories.list',
  '/gym': 'gym.planList',
  '/gym?tab=cinta': 'treadmill.list',
  '/cuenta': 'account.list',
};

void main() {
  setUpAll(loadAppFonts);

  for (final size in phoneSizes.entries) {
    for (final backend in [FakeBackend.empty, FakeBackend.sample]) {
      final dataName = backend().name;
      group('${size.key} · $dataName', () {
        for (final s in screens.entries) {
          testWidgets(s.key, (tester) async {
            await pumpFormio(tester, backend: backend(), size: size.value, location: s.value);
            await scrollThroughAll(tester);
            expect(tester.takeException(), isNull);

            final listKey = shellLists[s.value];
            if (listKey != null) {
              final list = find.byKey(Key(listKey));
              if (list.evaluate().isNotEmpty) expectBottomClearance(tester, list);
            }
          });
        }
      });
    }
  }
}
