import 'package:formio/features/treadmill/domain/treadmill_reminder.dart';

/// Reemplaza a flutter_local_notifications.zonedSchedule en los tests.
class FakeTreadmillReminderScheduler implements TreadmillReminderScheduler {
  final calls = <({List<AvisoCinta> avisos, bool askExact})>[];

  @override
  Future<void> schedule(List<AvisoCinta> avisos, {bool askExact = false}) async =>
      calls.add((avisos: avisos, askExact: askExact));
}
