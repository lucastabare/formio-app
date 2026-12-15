import 'package:timezone/timezone.dart' as tz;

import '../../account/domain/account.dart';

/// Zona horaria del aviso local de la cinta (la misma que usa la API).
const avisoCintaZona = 'America/Argentina/Cordoba';

/// Minutos antes de la daily en que suena el aviso (igual que el recordatorio
/// `cinta` de la API: HoraDaily − 5 min).
const avisoCintaAnticipacionMin = 5;

/// Un aviso semanal: día de la semana ([DateTime.monday]…[DateTime.sunday]) y hora.
class AvisoCinta {
  const AvisoCinta({required this.weekday, required this.hour, required this.minute});

  final int weekday;
  final int hour;
  final int minute;

  /// Id fijo de la notificación programada (uno por día de la semana).
  int get notificationId => avisoCintaIdBase + weekday;

  @override
  bool operator ==(Object other) =>
      other is AvisoCinta && other.weekday == weekday && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(weekday, hour, minute);

  @override
  String toString() => 'AvisoCinta($weekday ${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')})';
}

/// Ids 7301…7307 (lunes…domingo): fuera del rango de los ids de los
/// recordatorios del polling, que son hashes de 31 bits.
const avisoCintaIdBase = 7300;
final avisoCintaIds = [for (var d = DateTime.monday; d <= DateTime.sunday; d++) avisoCintaIdBase + d];

/// Avisos a programar según el perfil: HoraDaily − 5 min en cada día de daily.
/// Si la daily es antes de las 00:05, el aviso cae el día anterior.
/// Sin cinta, sin días o con una hora inválida: ninguno.
List<AvisoCinta> avisosCinta({required bool tieneCinta, required String horaDaily, required List<Dia> dias}) {
  if (!tieneCinta || dias.isEmpty) return const [];
  final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(horaDaily);
  if (m == null) return const [];
  final h = int.parse(m.group(1)!), min = int.parse(m.group(2)!);
  if (h > 23 || min > 59) return const [];

  var total = h * 60 + min - avisoCintaAnticipacionMin;
  var shift = 0;
  if (total < 0) {
    total += 24 * 60;
    shift = -1;
  }
  final avisos = {
    for (final d in dias)
      AvisoCinta(
        weekday: (d.index + shift) % 7 + 1, // Dia.lunes.index = 0 → DateTime.monday = 1
        hour: total ~/ 60,
        minute: total % 60,
      ),
  }.toList()
    ..sort((a, b) => a.weekday.compareTo(b.weekday));
  return avisos;
}

List<AvisoCinta> avisosCintaDePerfil(Perfil p) =>
    avisosCinta(tieneCinta: p.tieneCinta, horaDaily: p.horaDaily, dias: p.diasDaily);

/// Próxima vez (estrictamente después de [now]) que toca [aviso], en la zona de [now].
tz.TZDateTime proximoAvisoCinta(AvisoCinta aviso, tz.TZDateTime now) {
  for (var i = 0; i <= 7; i++) {
    final t = tz.TZDateTime(now.location, now.year, now.month, now.day + i, aviso.hour, aviso.minute);
    if (t.weekday == aviso.weekday && t.isAfter(now)) return t;
  }
  // Inalcanzable: en 8 días siempre hay un día de la semana pedido después de `now`.
  throw StateError('Sin próxima fecha para $aviso');
}

/// Programa (o borra) los avisos locales de la cinta.
abstract interface class TreadmillReminderScheduler {
  /// Reemplaza los avisos programados por [avisos] (lista vacía = cancelarlos).
  /// [askExact]: si no hay permiso de alarmas exactas, volver a pedirlo aunque
  /// ya se haya pedido antes (el usuario acaba de cambiar la daily en Cuenta).
  Future<void> schedule(List<AvisoCinta> avisos, {bool askExact = false});
}
