import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formio/app.dart';
import 'package:formio/core/providers.dart';
import 'package:formio/features/auth/domain/auth_repository.dart';
import 'package:formio/features/account/domain/account.dart';
import 'package:formio/features/account/presentation/account_providers.dart';
import 'package:formio/features/notifications/presentation/notifications_providers.dart';
import 'package:formio/features/treadmill/presentation/treadmill_providers.dart';

import '../../helpers/fake_reminders.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.session = false});
  bool session;
  String? lastEmail;

  @override
  Future<bool> hasSession() async => session;

  @override
  Future<void> login({required String email, required String password}) async {
    lastEmail = email;
    if (password != 'correcta') throw const AuthFailure('Email o contraseña incorrectos.');
    session = true;
  }

  @override
  Future<void> logout() async => session = false;
}

Widget app(FakeAuthRepository repo, {FakeTreadmillReminderScheduler? reminders}) => ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        unreadCountProvider.overrideWith((ref) async => 3),
        profileProvider.overrideWith((ref) async => const Perfil()),
        treadmillReminderSchedulerProvider.overrideWithValue(reminders ?? FakeTreadmillReminderScheduler()),
      ],
      child: const FormioApp(),
    );

void main() {
  testWidgets('sin sesión muestra el login y valida campos', (tester) async {
    await tester.pumpWidget(app(FakeAuthRepository()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login.submit')), findsOneWidget);
    await tester.tap(find.byKey(const Key('login.submit')));
    await tester.pumpAndSettle();
    expect(find.text('Ingresá tu email'), findsOneWidget);
    expect(find.text('Ingresá tu contraseña'), findsOneWidget);
  });

  testWidgets('credenciales inválidas muestran el error', (tester) async {
    final repo = FakeAuthRepository();
    await tester.pumpWidget(app(repo));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('login.email')), 'yo@formio.app');
    await tester.enterText(find.byKey(const Key('login.password')), 'mal');
    await tester.tap(find.byKey(const Key('login.submit')));
    await tester.pumpAndSettle();

    expect(find.text('Email o contraseña incorrectos.'), findsOneWidget);
    expect(repo.lastEmail, 'yo@formio.app');
  });

  testWidgets('login correcto entra al shell con las 5 secciones y la campanita', (tester) async {
    final reminders = FakeTreadmillReminderScheduler();
    await tester.pumpWidget(app(FakeAuthRepository(), reminders: reminders));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('login.email')), 'yo@formio.app');
    await tester.enterText(find.byKey(const Key('login.password')), 'correcta');
    await tester.tap(find.byKey(const Key('login.submit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    for (final label in ['Inicio', 'Peso', 'Comidas', 'Gym', 'Cuenta']) {
      expect(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)), findsOneWidget);
    }
    expect(find.byTooltip('Coach'), findsOneWidget);
    expect(find.text('3'), findsOneWidget); // badge de no leídas
    // Con la sesión abierta se programa el aviso local de la cinta (daily 09:30 → 09:25, lun–vie).
    await tester.pump();
    expect(reminders.calls.last.avisos.map((a) => (a.weekday, a.hour, a.minute)), [
      for (var d = DateTime.monday; d <= DateTime.friday; d++) (d, 9, 25),
    ]);
  });
}
