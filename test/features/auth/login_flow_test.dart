import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formio/app.dart';
import 'package:formio/core/providers.dart';
import 'package:formio/features/auth/domain/auth_repository.dart';
import 'package:formio/features/auth/presentation/session_controller.dart';
import 'package:formio/features/account/domain/account.dart';
import 'package:formio/features/account/presentation/account_providers.dart';
import 'package:formio/features/notifications/presentation/notifications_providers.dart';
import 'package:formio/features/treadmill/presentation/treadmill_providers.dart';

import '../../helpers/fake_reminders.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.session = false, this.mustChange = false});
  bool session;
  bool mustChange;
  String? lastEmail;
  String? changedTo;

  @override
  Future<bool> hasSession() async => session;

  /// 'correcta' entra; 'temporal' entra con la contraseña temporal.
  @override
  Future<bool> login({required String email, required String password}) async {
    lastEmail = email;
    if (password == 'desactivado') throw const AuthFailure(kMensajeDesactivado);
    if (password != 'correcta' && password != 'temporal') throw const AuthFailure('Email o contraseña incorrectos.');
    session = true;
    mustChange = password == 'temporal';
    return mustChange;
  }

  @override
  Future<void> changePassword({required String current, required String next}) async {
    if (current != 'temporal') {
      throw const AuthFailure('La contraseña actual no es correcta.', fields: {'passwordActual': 'La contraseña actual no es correcta.'});
    }
    changedTo = next;
    mustChange = false;
  }

  @override
  Future<void> logout() async {
    session = false;
    mustChange = false;
  }

  @override
  Future<bool> mustChangePassword() async => mustChange;

  @override
  Future<void> markPasswordChangeRequired() async => mustChange = true;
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

  group('contraseña temporal', () {
    Future<void> loginTemporal(WidgetTester tester, FakeAuthRepository repo) async {
      await tester.pumpWidget(app(repo));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('login.email')), 'alumno@formio.app');
      await tester.enterText(find.byKey(const Key('login.password')), 'temporal');
      await tester.tap(find.byKey(const Key('login.submit')));
      await tester.pumpAndSettle();
    }

    testWidgets('el login con temporal lleva a la pantalla obligatoria, con las reglas visibles', (tester) async {
      final repo = FakeAuthRepository();
      await loginTemporal(tester, repo);

      expect(find.text('Elegí tu contraseña'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      for (final regla in ['Al menos 8 caracteres', 'Al menos una letra', 'Al menos un número']) {
        expect(find.text(regla), findsOneWidget);
      }
      expect(find.bySemanticsLabel('Al menos un número: pendiente'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('password.next')), 'abc1');
      await tester.pump();
      expect(find.bySemanticsLabel('Al menos un número: cumplido'), findsOneWidget);
      expect(find.bySemanticsLabel('Al menos 8 caracteres: pendiente'), findsOneWidget);
    });

    testWidgets('valida antes de mandar y muestra el error de la API en su campo', (tester) async {
      final repo = FakeAuthRepository();
      await loginTemporal(tester, repo);

      await tester.enterText(find.byKey(const Key('password.current')), 'otra');
      await tester.enterText(find.byKey(const Key('password.next')), 'corta1');
      await tester.enterText(find.byKey(const Key('password.confirm')), 'corta1');
      await tester.tap(find.byKey(const Key('password.submit')));
      await tester.pumpAndSettle();
      expect(find.text('Tiene que tener: al menos 8 caracteres'), findsOneWidget);
      expect(repo.changedTo, isNull);

      await tester.enterText(find.byKey(const Key('password.next')), 'nueva12345');
      await tester.enterText(find.byKey(const Key('password.confirm')), 'nueva1234');
      await tester.tap(find.byKey(const Key('password.submit')));
      await tester.pumpAndSettle();
      expect(find.text('Las contraseñas no coinciden'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('password.confirm')), 'nueva12345');
      await tester.tap(find.byKey(const Key('password.submit')));
      await tester.pumpAndSettle();
      expect(find.text('La contraseña actual no es correcta.'), findsWidgets);
      expect(repo.changedTo, isNull);
    });

    testWidgets('al cambiarla entra a la app', (tester) async {
      final repo = FakeAuthRepository();
      await loginTemporal(tester, repo);

      await tester.enterText(find.byKey(const Key('password.current')), 'temporal');
      await tester.enterText(find.byKey(const Key('password.next')), 'nueva12345');
      await tester.enterText(find.byKey(const Key('password.confirm')), 'nueva12345');
      await tester.tap(find.byKey(const Key('password.submit')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(repo.changedTo, 'nueva12345');
      expect(find.byType(NavigationBar), findsOneWidget);
    });

    testWidgets('si se cierra la app sin cambiarla, al volver sigue en la pantalla obligatoria', (tester) async {
      await tester.pumpWidget(app(FakeAuthRepository(session: true, mustChange: true)));
      await tester.pumpAndSettle();
      expect(find.text('Elegí tu contraseña'), findsOneWidget);

      await tester.tap(find.byKey(const Key('password.logout')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('login.submit')), findsOneWidget);
    });

    testWidgets('si la API pide el cambio con la app abierta (contraseña reseteada), va a la pantalla', (tester) async {
      final repo = FakeAuthRepository(session: true);
      await tester.pumpWidget(app(repo));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(NavigationBar), findsOneWidget);

      final container = ProviderScope.containerOf(tester.element(find.byType(NavigationBar)));
      await container.read(sessionControllerProvider.notifier).requirePasswordChange();
      await tester.pumpAndSettle();
      expect(find.text('Elegí tu contraseña'), findsOneWidget);
      expect(repo.mustChange, isTrue);
    });
  });

  testWidgets('usuario desactivado: vuelve al login con el aviso', (tester) async {
    await tester.pumpWidget(app(FakeAuthRepository(session: true)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final container = ProviderScope.containerOf(tester.element(find.byType(NavigationBar)));
    container.read(sessionControllerProvider.notifier).deactivated();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login.notice')), findsOneWidget);
    expect(find.text(kMensajeDesactivado), findsOneWidget);
  });

  testWidgets('el login de un desactivado muestra el mensaje', (tester) async {
    await tester.pumpWidget(app(FakeAuthRepository()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('login.email')), 'yo@formio.app');
    await tester.enterText(find.byKey(const Key('login.password')), 'desactivado');
    await tester.tap(find.byKey(const Key('login.submit')));
    await tester.pumpAndSettle();
    expect(find.text(kMensajeDesactivado), findsOneWidget);
  });
}
