import '../../../core/utils/json.dart';
import '../../treadmill/domain/treadmill.dart';

class TendenciaDia {
  const TendenciaDia({required this.fecha, this.pesoKg, this.mediaMovil7, this.kcal});
  final DateTime fecha;
  final double? pesoKg;
  final double? mediaMovil7;
  final double? kcal;

  factory TendenciaDia.fromJson(Json j) => TendenciaDia(
        fecha: asDate(j['fecha']) ?? DateTime.now(),
        pesoKg: asDouble(j['pesoKg']),
        mediaMovil7: asDouble(j['mediaMovil7']),
        kcal: asDouble(j['kcal']),
      );
}

class RutinaHoy {
  const RutinaHoy({required this.tipoDia, this.codigo, this.nombre, this.completada = false});

  /// fuerza · cardio · descanso
  final String tipoDia;
  final String? codigo;
  final String? nombre;
  final bool completada;

  bool get esDescanso => tipoDia == 'descanso';

  factory RutinaHoy.fromJson(Json j) => RutinaHoy(
        tipoDia: asString(j['tipoDia']) ?? 'descanso',
        codigo: asString(j['codigo']),
        nombre: asString(j['nombre']),
        completada: asBool(j['completada']),
      );
}

/// `GET /api/dashboard`.
class Dashboard {
  const Dashboard({
    required this.fecha,
    this.pesoKg,
    this.pesoCargadoHoy = false,
    this.kcalConsumidas,
    this.kcalObjetivo,
    this.proteinaG,
    this.proteinaObjetivoG,
    required this.rutina,
    this.rachaActual = 0,
    this.rachaMejor = 0,
    this.notificacionesNoLeidas = 0,
    this.kgBajados,
    this.kgParaObjetivo,
    this.progresoObjetivoPct,
    this.tendenciaSemanalKg,
    this.tendencia30Dias = const [],
    this.kcalQuemadas,
    this.cinta,
  });

  final DateTime fecha;
  final double? pesoKg;
  final bool pesoCargadoHoy;
  final double? kcalConsumidas;
  final double? kcalObjetivo;
  final double? proteinaG;
  final double? proteinaObjetivoG;
  final RutinaHoy rutina;
  final int rachaActual;
  final int rachaMejor;
  final int notificacionesNoLeidas;
  final double? kgBajados;
  final double? kgParaObjetivo;
  final double? progresoObjetivoPct;
  final double? tendenciaSemanalKg;
  final List<TendenciaDia> tendencia30Dias;

  /// Cinta + gym de hoy.
  final double? kcalQuemadas;

  /// Cinta en la daily (null si la API no la manda).
  final CintaDashboard? cinta;

  /// Peso de hoy − último peso de un día anterior.
  double? get deltaVsAyer => _delta(1);

  /// Peso de hoy − peso de hace 7 días (o el más cercano anterior).
  double? get deltaVsSemana => _delta(7);

  double? _delta(int days) {
    final actual = pesoKg;
    if (actual == null) return null;
    final ref = dateOnly(fecha).subtract(Duration(days: days));
    final candidatos = tendencia30Dias.where((t) => t.pesoKg != null && !t.fecha.isAfter(ref)).toList()
      ..sort((a, b) => b.fecha.compareTo(a.fecha));
    if (candidatos.isEmpty) return null;
    return actual - candidatos.first.pesoKg!;
  }

  factory Dashboard.fromJson(Json j) {
    final hoy = asJson(j['hoy']);
    final progreso = asJson(j['progreso']);
    final racha = asJson(hoy['racha']);
    return Dashboard(
      fecha: asDate(hoy['fecha']) ?? dateOnly(DateTime.now()),
      pesoKg: asDouble(hoy['pesoKg']),
      pesoCargadoHoy: asBool(hoy['pesoCargadoHoy']),
      kcalConsumidas: asDouble(hoy['kcalConsumidas']),
      kcalObjetivo: asDouble(hoy['kcalObjetivo']),
      proteinaG: asDouble(hoy['proteinaG']),
      proteinaObjetivoG: asDouble(hoy['proteinaObjetivoG']),
      rutina: RutinaHoy.fromJson(asJson(hoy['rutina'])),
      rachaActual: asInt(racha['actual']) ?? 0,
      rachaMejor: asInt(racha['mejor']) ?? 0,
      notificacionesNoLeidas: asInt(hoy['notificacionesNoLeidas']) ?? 0,
      kgBajados: asDouble(progreso['kgBajados']),
      kgParaObjetivo: asDouble(progreso['kgParaObjetivo']),
      progresoObjetivoPct: asDouble(progreso['progresoObjetivoPct']),
      tendenciaSemanalKg: asDouble(progreso['tendenciaSemanalKg']),
      tendencia30Dias: asJsonList(j['tendencia30Dias']).map(TendenciaDia.fromJson).toList()
        ..sort((a, b) => a.fecha.compareTo(b.fecha)),
      kcalQuemadas: asDouble(asJson(hoy['kcalQuemadas'])['total']),
      cinta: CintaDashboard.tryParse(hoy['cinta']),
    );
  }
}

abstract interface class DashboardRepository {
  Future<Dashboard> get();
}
