import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formio/core/theme/app_theme.dart';
import 'package:formio/features/notifications/presentation/notifications_providers.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

/// Monta un widget con el tema, locale es-AR y tamaño de teléfono.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget child, {
  List overrides = const [],
  bool scaffold = true,
}) async {
  Intl.defaultLocale = 'es_AR';
  await initializeDateFormatting('es_AR');
  tester.view.physicalSize = const Size(412 * 3, 915 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      unreadCountProvider.overrideWith((ref) async => 0),
      ...overrides.cast(),
    ],
    child: MaterialApp(
      theme: AppTheme.dark,
      locale: const Locale('es', 'AR'),
      supportedLocales: const [Locale('es', 'AR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: scaffold ? Scaffold(body: child) : child,
    ),
  ));
}
