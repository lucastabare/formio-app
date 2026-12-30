import 'package:formio/features/treadmill/presentation/treadmill_providers.dart';

/// Wakelock sin plugin, para montar la sesión de cinta en tests.
class NoopScreenAwake implements ScreenAwake {
  @override
  Future<void> enable() async {}
  @override
  Future<void> disable() async {}
}
