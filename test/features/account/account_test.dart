import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formio/features/account/domain/account.dart';
import 'package:formio/features/account/presentation/account_providers.dart';
import 'package:formio/features/account/presentation/account_screen.dart';
import 'package:formio/features/account/presentation/profile_edit_screen.dart';
import 'package:formio/features/gym/domain/gym.dart';
import 'package:formio/features/gym/presentation/gym_providers.dart';
import 'package:formio/features/weight/domain/weight.dart';
import 'package:formio/features/weight/presentation/weight_providers.dart';

import '../../helpers/pump.dart';

final perfilJson = {
  'edad': 38,
  'sexo': 'masculino',
  'alturaCm': 178,
  'nivelActividad': 'ligero',
  'pesoObjetivoKg': 85,
  'ritmoObjetivoKgSemana': 0.5,
  'diasGym': ['viernes', 'lunes', 'miércoles'],
  'horaGym': '19:00:00',
  'diaCardio': 'sabado',
  'horaLimitePeso': '10:00',
  'calculados': {
    'pesoActualKg': 105.2,
    'pesoInicialKg': 110,
    'pesoMinimoKg': 105.2,
    'imc': 33.2,
    'categoriaImc': 'Obesidad I',
    'tmbKcal': 2010,
    'tdeeKcal': 2764,
    'kcalObjetivo': 2210,
    'proteinaObjetivoG': 136,
    'porcentajeGrasa': 31.4,
    'kgBajados': 4.8,
    'kgParaObjetivo': 20.2,
    'progresoObjetivoPct': 19.2,
  },
};

class FakeAccountRepository implements AccountRepository {
  Perfil? saved;
  List<AlimentoNoConsumido>? savedFoods;

  @override
  Future<Perfil> profile() async => Perfil.fromJson(perfilJson);
  @override
  Future<Perfil> updateProfile(Perfil p) async => saved = p;
  @override
  Future<List<AlimentoNoConsumido>> excludedFoods() async => const [
        AlimentoNoConsumido(nombre: 'Palta'),
        AlimentoNoConsumido(nombre: 'Pescados', excepciones: ['merluza', 'salmón']),
      ];
  @override
  Future<List<AlimentoNoConsumido>> updateExcludedFoods(List<AlimentoNoConsumido> items) async => savedFoods = items;
  @override
  Future<List<Logro>> achievements() async => [
        Logro(id: 'l1', tipo: 'kgBajado', titulo: '¡4 kg menos!', fecha: DateTime(2026, 12, 10)),
      ];
}

void main() {
  test('Perfil.fromJson normaliza días, horas y enums', () {
    final p = Perfil.fromJson(perfilJson);
    expect(p.sexo, Sexo.masculino);
    expect(p.nivelActividad, NivelActividad.ligero);
    expect(p.diasGym, [Dia.lunes, Dia.miercoles, Dia.viernes]);
    expect(p.horaGym, '19:00');
    expect(p.diaCardio, Dia.sabado);
    expect(p.calculados.imc, 33.2);
  });

  test('toUpdateJson respeta el contrato de PUT /api/perfil', () {
    final j = Perfil.fromJson(perfilJson).toUpdateJson();
    expect(j, {
      'edad': 38,
      'sexo': 'masculino',
      'alturaCm': 178.0,
      'nivelActividad': 'ligero',
      'pesoObjetivoKg': 85.0,
      'ritmoObjetivoKgSemana': 0.5,
      'diasGym': ['lunes', 'miercoles', 'viernes'],
      'horaGym': '19:00',
      'diaCardio': 'sabado',
      'horaLimitePeso': '10:00',
    });
    expect(NivelActividad.parse('muyActivo'), NivelActividad.muyActivo);
  });

  testWidgets('Cuenta: datos, calculados, progreso, logros y alimentos', (tester) async {
    await pumpScreen(tester, const AccountScreen(), overrides: [
      accountRepositoryProvider.overrideWithValue(FakeAccountRepository()),
      streakProvider.overrideWith((ref) async => const Racha(actual: 4, mejor: 6)),
      planProvider.overrideWith((ref) async => null),
      weightOverviewProvider.overrideWith((ref) async => const WeightOverview(pesos: [], diario: [])),
      measurementsProvider.overrideWith((ref) async => const <Medicion>[]),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('33,2'), findsOneWidget); // IMC
    expect(find.text('2.210'), findsOneWidget); // kcal objetivo
    expect(find.text('Lun Mié Vie · 19:00'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('account.logout')), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('¡4 kg menos!'), findsOneWidget);
    expect(find.text('Pescados (salvo merluza, salmón)'), findsOneWidget);
  });

  testWidgets('editar perfil valida rangos y guarda', (tester) async {
    final repo = FakeAccountRepository();
    await pumpScreen(tester, ProfileForm(initial: Perfil.fromJson(perfilJson)), overrides: [
      accountRepositoryProvider.overrideWithValue(repo),
    ]);
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('profile.edad')), '12');
    await tester.scrollUntilVisible(find.byKey(const Key('profile.save')), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const Key('profile.save')));
    await tester.pumpAndSettle();
    expect(repo.saved, isNull);

    await tester.scrollUntilVisible(find.byKey(const Key('profile.edad')), -300, scrollable: find.byType(Scrollable).first);
    await tester.enterText(find.byKey(const Key('profile.edad')), '39');
    await tester.scrollUntilVisible(find.byKey(const Key('profile.save')), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const Key('profile.save')));
    await tester.pumpAndSettle();
    expect(repo.saved?.edad, 39);
    expect(repo.saved?.diasGym, [Dia.lunes, Dia.miercoles, Dia.viernes]);
  });
}
