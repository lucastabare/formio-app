import '../../../core/utils/json.dart';

/// Kcal de caminata con la ecuación ACSM (la misma que usa la API):
/// v = km/h × 1000 / 60 (m/min), g = inclinación / 100,
/// VO2 = 0,1·v + 1,8·v·g + 3,5 (ml/kg/min), kcal/min = VO2 · peso / 1000 · 5.
double acsmKcalPerMinute({required double velocidadKmh, required double inclinacionPct, required double pesoKg}) {
  final v = velocidadKmh * 1000 / 60;
  final g = inclinacionPct / 100;
  final vo2 = 0.1 * v + 1.8 * v * g + 3.5;
  return vo2 * pesoKg / 1000 * 5;
}

double acsmKcal({
  required double velocidadKmh,
  required double inclinacionPct,
  required double pesoKg,
  required double minutos,
}) =>
    acsmKcalPerMinute(velocidadKmh: velocidadKmh, inclinacionPct: inclinacionPct, pesoKg: pesoKg) * minutos;

/// Límites de `POST /api/cinta/sesiones` (caminata, sin correr).
abstract final class TreadmillLimits {
  static const minVelocidad = 0.5;
  static const maxVelocidad = 4.5;
  static const pasoVelocidad = 0.1;
  static const minInclinacion = 0.0;
  static const maxInclinacion = 15.0;
  static const pasoInclinacion = 0.5;
  static const maxMinutos = 180;
}

/// `ObjetivoCintaDto`: el objetivo del nivel de la semana.
class ObjetivoCinta {
  const ObjetivoCinta({
    required this.nivel,
    required this.minutos,
    required this.velocidadMinKmh,
    required this.velocidadMaxKmh,
    required this.inclinacionMinPct,
    required this.inclinacionMaxPct,
    this.kcalEstimadas,
  });

  final int nivel;
  final int minutos;
  final double velocidadMinKmh;
  final double velocidadMaxKmh;
  final double inclinacionMinPct;
  final double inclinacionMaxPct;
  final double? kcalEstimadas;

  /// Punto de partida de la sesión: el medio del rango.
  double get velocidadSugerida => _round((velocidadMinKmh + velocidadMaxKmh) / 2, 10);
  double get inclinacionSugerida => _round((inclinacionMinPct + inclinacionMaxPct) / 2, 2);

  static double _round(double v, int f) => (v * f).roundToDouble() / f;

  factory ObjetivoCinta.fromJson(Json j) => ObjetivoCinta(
        nivel: asInt(j['nivel']) ?? 1,
        minutos: asInt(j['minutos']) ?? 15,
        velocidadMinKmh: asDouble(j['velocidadMinKmh']) ?? 3,
        velocidadMaxKmh: asDouble(j['velocidadMaxKmh']) ?? asDouble(j['velocidadMinKmh']) ?? 3,
        inclinacionMinPct: asDouble(j['inclinacionMinPct']) ?? 0,
        inclinacionMaxPct: asDouble(j['inclinacionMaxPct']) ?? asDouble(j['inclinacionMinPct']) ?? 0,
        kcalEstimadas: asDouble(j['kcalEstimadas']),
      );

  static ObjetivoCinta? tryParse(dynamic v) => v is Map && v.isNotEmpty ? ObjetivoCinta.fromJson(asJson(v)) : null;
}

/// `SesionCintaDto`.
class SesionCinta {
  const SesionCinta({
    required this.id,
    required this.fecha,
    required this.fechaHoraInicio,
    required this.minutos,
    required this.velocidadKmh,
    required this.inclinacionPct,
    this.pesoKgUsado,
    required this.kcalEstimadas,
    this.nota,
  });

  final String id;
  final DateTime fecha;
  final DateTime fechaHoraInicio;
  final double minutos;
  final double velocidadKmh;
  final double inclinacionPct;
  final double? pesoKgUsado;
  final double kcalEstimadas;
  final String? nota;

  factory SesionCinta.fromJson(Json j) {
    final inicio = asDateTime(j['fechaHoraInicio']) ?? DateTime.now();
    return SesionCinta(
      id: '${j['id']}',
      fecha: asDate(j['fecha']) ?? dateOnly(inicio),
      fechaHoraInicio: inicio,
      minutos: asDouble(j['minutos']) ?? 0,
      velocidadKmh: asDouble(j['velocidadKmh']) ?? 0,
      inclinacionPct: asDouble(j['inclinacionPct']) ?? 0,
      pesoKgUsado: asDouble(j['pesoKgUsado']),
      kcalEstimadas: asDouble(j['kcalEstimadas']) ?? 0,
      nota: asString(j['nota']),
    );
  }
}

/// `GET /api/cinta/hoy`.
class CintaHoy {
  const CintaHoy({
    required this.fecha,
    this.tieneCinta = true,
    this.esDiaDaily = false,
    this.horaDaily,
    this.objetivo,
    this.semanaNumero,
    this.semanaDiasCompletos = 0,
    this.diasParaAvanzar = 3,
    this.sesiones = const [],
    this.minutosHechos = 0,
    this.kcalHechas = 0,
    this.cumplido = false,
  });

  final DateTime fecha;
  final bool tieneCinta;
  final bool esDiaDaily;
  final String? horaDaily;
  final ObjetivoCinta? objetivo;
  final int? semanaNumero;
  final int semanaDiasCompletos;
  final int diasParaAvanzar;
  final List<SesionCinta> sesiones;
  final double minutosHechos;
  final double kcalHechas;
  final bool cumplido;

  factory CintaHoy.fromJson(Json j) {
    final semana = asJson(j['semana']);
    final hecho = asJson(j['hecho']);
    return CintaHoy(
      fecha: asDate(j['fecha']) ?? dateOnly(DateTime.now()),
      tieneCinta: j['tieneCinta'] == null || asBool(j['tieneCinta']),
      esDiaDaily: asBool(j['esDiaDaily']),
      horaDaily: _hora(asString(j['horaDaily'])),
      objetivo: ObjetivoCinta.tryParse(j['objetivo']),
      semanaNumero: asInt(semana['numero']),
      semanaDiasCompletos: asInt(semana['diasCompletos']) ?? 0,
      diasParaAvanzar: asInt(semana['diasParaAvanzar']) ?? 3,
      sesiones: asJsonList(hecho['sesiones']).map(SesionCinta.fromJson).toList(),
      minutosHechos: asDouble(hecho['minutos']) ?? 0,
      kcalHechas: asDouble(hecho['kcal']) ?? 0,
      cumplido: asBool(hecho['cumplido']),
    );
  }
}

/// La parte `cinta` de `GET /api/dashboard` (hoy).
class CintaDashboard {
  const CintaDashboard({
    this.tieneCinta = false,
    this.esDiaDaily = false,
    this.horaDaily,
    this.objetivo,
    this.minutosHechos = 0,
    this.kcal = 0,
    this.cumplido = false,
  });

  final bool tieneCinta;
  final bool esDiaDaily;
  final String? horaDaily;
  final ObjetivoCinta? objetivo;
  final double minutosHechos;
  final double kcal;
  final bool cumplido;

  static CintaDashboard? tryParse(dynamic v) {
    if (v is! Map || v.isEmpty) return null;
    final j = asJson(v);
    return CintaDashboard(
      tieneCinta: asBool(j['tieneCinta']),
      esDiaDaily: asBool(j['esDiaDaily']),
      horaDaily: _hora(asString(j['horaDaily'])),
      objetivo: ObjetivoCinta.tryParse(j['objetivo']),
      minutosHechos: asDouble(j['minutosHechos']) ?? 0,
      kcal: asDouble(j['kcal']) ?? 0,
      cumplido: asBool(j['cumplido']),
    );
  }
}

class SemanaCinta {
  const SemanaCinta({
    required this.inicio,
    required this.nivel,
    required this.diasCompletos,
    required this.completa,
    required this.minutos,
    required this.kcal,
  });

  final DateTime inicio;
  final int nivel;
  final int diasCompletos;
  final bool completa;
  final double minutos;
  final double kcal;

  factory SemanaCinta.fromJson(Json j) => SemanaCinta(
        inicio: asDate(j['inicio']) ?? dateOnly(DateTime.now()),
        nivel: asInt(j['nivel']) ?? 1,
        diasCompletos: asInt(j['diasCompletos']) ?? 0,
        completa: asBool(j['completa']),
        minutos: asDouble(j['minutos']) ?? 0,
        kcal: asDouble(j['kcal']) ?? 0,
      );
}

/// `GET /api/cinta/historial`.
class HistorialCinta {
  const HistorialCinta({
    this.sesiones = const [],
    this.semanas = const [],
    this.totalMinutos = 0,
    this.totalKcal = 0,
  });

  /// Más nuevas primero.
  final List<SesionCinta> sesiones;

  /// Más nuevas primero (lunes a domingo).
  final List<SemanaCinta> semanas;
  final double totalMinutos;
  final double totalKcal;

  factory HistorialCinta.fromJson(Json j) => HistorialCinta(
        sesiones: asJsonList(j['sesiones']).map(SesionCinta.fromJson).toList()
          ..sort((a, b) => b.fechaHoraInicio.compareTo(a.fechaHoraInicio)),
        semanas: asJsonList(j['semanas']).map(SemanaCinta.fromJson).toList()
          ..sort((a, b) => b.inicio.compareTo(a.inicio)),
        totalMinutos: asDouble(j['totalMinutos']) ?? 0,
        totalKcal: asDouble(j['totalKcal']) ?? 0,
      );
}

/// Lo que se manda al terminar (`POST /api/cinta/sesiones`).
class NuevaSesionCinta {
  const NuevaSesionCinta({
    required this.fechaHoraInicio,
    required this.minutos,
    required this.velocidadKmh,
    required this.inclinacionPct,
    this.nota,
  });

  final DateTime fechaHoraInicio;
  final int minutos;
  final double velocidadKmh;
  final double inclinacionPct;
  final String? nota;

  Json toJson() => {
        'fechaHoraInicio': apiDateTime(fechaHoraInicio),
        'minutos': minutos,
        'velocidadKmh': velocidadKmh,
        'inclinacionPct': inclinacionPct,
        if (nota != null && nota!.isNotEmpty) 'nota': nota,
      };
}

/// Un tramo de la sesión con la misma velocidad e inclinación.
class TramoCinta {
  const TramoCinta({required this.duracion, required this.velocidadKmh, required this.inclinacionPct});
  final Duration duracion;
  final double velocidadKmh;
  final double inclinacionPct;

  double get minutos => duracion.inMilliseconds / 60000;
}

/// Combina los tramos en la única velocidad e inclinación que guarda la API,
/// sin cambiar las kcal: la ecuación es lineal en v y en v·g, así que
/// v = media de v por tiempo y g = media de v·g por tiempo / v. Así las kcal
/// que recalcula la API coinciden con las que se vieron en vivo.
({double velocidadKmh, double inclinacionPct}) mezclarTramos(List<TramoCinta> tramos) {
  final total = tramos.fold<double>(0, (a, t) => a + t.minutos);
  if (total <= 0) {
    final last = tramos.isEmpty ? null : tramos.last;
    return (velocidadKmh: last?.velocidadKmh ?? 0, inclinacionPct: last?.inclinacionPct ?? 0);
  }
  final v = tramos.fold<double>(0, (a, t) => a + t.velocidadKmh * t.minutos) / total;
  final vg = tramos.fold<double>(0, (a, t) => a + t.velocidadKmh * t.inclinacionPct * t.minutos) / total;
  final g = v <= 0 ? 0.0 : vg / v;
  return (velocidadKmh: (v * 10).roundToDouble() / 10, inclinacionPct: (g * 10).roundToDouble() / 10);
}

String? _hora(String? v) {
  if (v == null) return null;
  final p = v.split(':');
  return p.length >= 2 ? '${p[0].padLeft(2, '0')}:${p[1].padLeft(2, '0')}' : v;
}

abstract interface class TreadmillRepository {
  Future<CintaHoy> today();
  Future<SesionCinta> save(NuevaSesionCinta s);
  Future<HistorialCinta> history({DateTime? desde, DateTime? hasta});
}
