import 'package:flutter_test/flutter_test.dart';
import 'package:formio/features/account/domain/account.dart';
import 'package:formio/features/treadmill/domain/treadmill_reminder.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

(int, int, int) _t(AvisoCinta a) => (a.weekday, a.hour, a.minute);

void main() {
  setUpAll(tz_data.initializeTimeZones);

  test('HoraDaily − 5 min en cada día de daily', () {
    final avisos = avisosCintaDePerfil(const Perfil()); // 09:30, lun–vie
    expect(avisos.map(_t), [for (var d = 1; d <= 5; d++) (d, 9, 25)]);
    expect(avisos.map((a) => a.notificationId), [7301, 7302, 7303, 7304, 7305]);
    expect(avisoCintaIds, [7301, 7302, 7303, 7304, 7305, 7306, 7307]);

    expect(
      avisosCinta(tieneCinta: true, horaDaily: '10:00:00', dias: [Dia.domingo, Dia.miercoles]).map(_t),
      [(3, 9, 55), (7, 9, 55)],
    );
  });

  test('una daily antes de las 00:05 avisa el día anterior', () {
    final avisos = avisosCinta(tieneCinta: true, horaDaily: '00:03', dias: [Dia.lunes, Dia.jueves]);
    expect(avisos.map(_t), [(3, 23, 58), (7, 23, 58)]); // lunes → domingo
  });

  test('sin cinta, sin días o con hora inválida no hay avisos', () {
    expect(avisosCintaDePerfil(const Perfil(tieneCinta: false)), isEmpty);
    expect(avisosCinta(tieneCinta: true, horaDaily: '09:30', dias: const []), isEmpty);
    expect(avisosCinta(tieneCinta: true, horaDaily: '25:00', dias: [Dia.lunes]), isEmpty);
    expect(avisosCinta(tieneCinta: true, horaDaily: '', dias: [Dia.lunes]), isEmpty);
  });

  test('próxima fecha en hora de Córdoba', () {
    final cba = tz.getLocation(avisoCintaZona);
    // Lunes 14/12/2026 10:00 en Córdoba (UTC−3).
    final now = tz.TZDateTime(cba, 2026, 12, 14, 10);
    expect(now.weekday, DateTime.monday);

    final hoyYaPaso = proximoAvisoCinta(const AvisoCinta(weekday: 1, hour: 9, minute: 25), now);
    expect(hoyYaPaso, tz.TZDateTime(cba, 2026, 12, 21, 9, 25));

    final manana = proximoAvisoCinta(const AvisoCinta(weekday: 2, hour: 9, minute: 25), now);
    expect(manana, tz.TZDateTime(cba, 2026, 12, 15, 9, 25));
    expect(manana.toUtc(), DateTime.utc(2026, 12, 15, 12, 25));

    final masTarde = proximoAvisoCinta(const AvisoCinta(weekday: 1, hour: 10, minute: 1), now);
    expect(masTarde, tz.TZDateTime(cba, 2026, 12, 14, 10, 1));

    // Cruce de mes/año.
    final fin = proximoAvisoCinta(
      const AvisoCinta(weekday: 5, hour: 9, minute: 25),
      tz.TZDateTime(cba, 2026, 12, 31, 12),
    );
    expect(fin, tz.TZDateTime(cba, 2027, 1, 1, 9, 25));
  });
}
