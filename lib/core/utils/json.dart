/// Lectura tolerante de JSON: la API serializa decimales como número, pero
/// por las dudas también se aceptan strings; fechas sin offset son hora local
/// de Córdoba (= hora del teléfono).
typedef Json = Map<String, dynamic>;

Json asJson(dynamic v) => v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};

List<Json> asJsonList(dynamic v) => v is List ? v.whereType<Map>().map((m) => m.cast<String, dynamic>()).toList() : [];

double? asDouble(dynamic v) => switch (v) {
      num n => n.toDouble(),
      String s => double.tryParse(s.replaceAll(',', '.')),
      _ => null,
    };

int? asInt(dynamic v) => switch (v) {
      int n => n,
      num n => n.round(),
      String s => int.tryParse(s) ?? double.tryParse(s)?.round(),
      _ => null,
    };

String? asString(dynamic v) => v?.toString();

bool asBool(dynamic v) => v == true || v == 'true' || v == 1;

DateTime? asDateTime(dynamic v) {
  if (v is! String || v.isEmpty) return null;
  final d = DateTime.tryParse(v);
  return d?.isUtc == true ? d!.toLocal() : d;
}

/// "2026-12-14" → DateTime local a medianoche.
DateTime? asDate(dynamic v) {
  final d = asDateTime(v);
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

List<String> asStringList(dynamic v) => v is List ? v.map((e) => '$e').toList() : const [];

/// Formato de fecha que espera la API (`yyyy-MM-dd`).
String apiDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Fecha y hora local sin offset (`yyyy-MM-ddTHH:mm:ss`).
String apiDateTime(DateTime d) =>
    '${apiDate(d)}T${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
