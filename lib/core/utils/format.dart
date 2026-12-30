import 'package:intl/intl.dart';

/// Formatos de número y fecha en es-AR.
abstract final class Fmt {
  static final _kg = NumberFormat('0.0', 'es_AR');
  static final _kg2 = NumberFormat('0.0#', 'es_AR');
  static final _int = NumberFormat('#,##0', 'es_AR');
  static final _dec1 = NumberFormat('0.#', 'es_AR');

  static String kg(double? v) => v == null ? '—' : _kg.format(v);
  static String kgPrecise(double? v) => v == null ? '—' : _kg2.format(v);
  static String integer(num? v) => v == null ? '—' : _int.format(v.round());
  static String dec(num? v) => v == null ? '—' : _dec1.format(v);

  /// Diferencia con signo: "−0,4" / "+1,2" / "0,0".
  static String delta(double? v) {
    if (v == null) return '—';
    final s = _kg.format(v.abs());
    if (v.abs() < 0.05) return '0,0';
    return v < 0 ? '−$s' : '+$s';
  }

  static String dayMonth(DateTime d) => DateFormat("d MMM", 'es_AR').format(d);

  /// Fecha corta de los ejes de gráficos: "15/12".
  static String axisDate(DateTime d) => '${d.day}/${d.month}';
  static String weekdayDayMonth(DateTime d) => _cap(DateFormat("EEEE d 'de' MMMM", 'es_AR').format(d));
  /// "Dom 13 dic": fecha corta para listas, siempre en una línea.
  static String weekdayShort(DateTime d) =>
      _cap(DateFormat('EEE d MMM', 'es_AR').format(d).replaceAll('.', ''));
  static String shortWeekday(DateTime d) => _cap(DateFormat('EEE', 'es_AR').format(d).replaceAll('.', ''));
  static String dateShort(DateTime d) => DateFormat('dd/MM/yy', 'es_AR').format(d);
  static String time(DateTime d) => DateFormat('HH:mm', 'es_AR').format(d);
  static String dateTime(DateTime d) => DateFormat("dd/MM HH:mm", 'es_AR').format(d);

  /// mm:ss para cronómetros.
  static String clock(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
  }

  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  /// Hace relativo: "hace 5 min", "ayer 21:00"...
  static String relative(DateTime d, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final diff = n.difference(d);
    if (diff.inMinutes < 1) return 'recién';
    if (diff.inMinutes < 60) return 'hace ${diff.inMinutes} min';
    final today = DateTime(n.year, n.month, n.day);
    final day = DateTime(d.year, d.month, d.day);
    if (day == today) return 'hoy ${time(d)}';
    if (today.difference(day).inDays == 1) return 'ayer ${time(d)}';
    return dateTime(d);
  }
}
