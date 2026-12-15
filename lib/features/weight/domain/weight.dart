import '../../../core/utils/json.dart';

class Pesaje {
  const Pesaje({required this.id, required this.fechaHora, required this.pesoKg, this.nota});
  final String id;
  final DateTime fechaHora;
  final double pesoKg;
  final String? nota;

  factory Pesaje.fromJson(Json j) => Pesaje(
        id: '${j['id']}',
        fechaHora: asDateTime(j['fechaHora']) ?? DateTime.now(),
        pesoKg: asDouble(j['pesoKg']) ?? 0,
        nota: asString(j['nota']),
      );
}

/// Último peso de cada día con su media móvil de 7 días.
class PesoDiario {
  const PesoDiario({required this.fecha, required this.pesoKg, this.mediaMovil7});
  final DateTime fecha;
  final double pesoKg;
  final double? mediaMovil7;

  factory PesoDiario.fromJson(Json j) => PesoDiario(
        fecha: asDate(j['fecha']) ?? DateTime.now(),
        pesoKg: asDouble(j['pesoKg']) ?? 0,
        mediaMovil7: asDouble(j['mediaMovil7']),
      );
}

/// Un punto por día calendario de `GET /api/pesos/progreso` (`pesoKg` null si no hubo pesaje).
class PuntoProgreso {
  const PuntoProgreso({required this.fecha, this.pesoKg, this.mediaMovil7});
  final DateTime fecha;
  final double? pesoKg;
  final double? mediaMovil7;

  factory PuntoProgreso.fromJson(Json j) => PuntoProgreso(
        fecha: asDate(j['fecha']) ?? DateTime.now(),
        pesoKg: asDouble(j['pesoKg']),
        mediaMovil7: asDouble(j['mediaMovil7']),
      );
}

/// `GET /api/pesos/progreso`: el descenso desde el peso inicial efectivo.
class ProgresoPeso {
  const ProgresoPeso({
    required this.serie,
    this.desde,
    this.hasta,
    this.pesoInicialKg,
    this.fechaPesoInicial,
    this.origenPesoInicial,
    this.pesoActualKg,
    this.pesoObjetivoKg,
    this.kgBajados,
    this.kgParaObjetivo,
    this.progresoObjetivoPct,
    this.ritmoSemanalKg,
    this.fechaEstimadaObjetivo,
  });

  final List<PuntoProgreso> serie;
  final DateTime? desde;
  final DateTime? hasta;
  final double? pesoInicialKg;
  final DateTime? fechaPesoInicial;

  /// `manual` (cargado en Cuenta) · `primerPesaje` · null
  final String? origenPesoInicial;
  final double? pesoActualKg;
  final double? pesoObjetivoKg;
  final double? kgBajados;
  final double? kgParaObjetivo;
  final double? progresoObjetivoPct;

  /// kg por semana; negativo = baja.
  final double? ritmoSemanalKg;
  final DateTime? fechaEstimadaObjetivo;

  factory ProgresoPeso.fromJson(Json j) => ProgresoPeso(
        serie: asJsonList(j['serie']).map(PuntoProgreso.fromJson).toList()..sort((a, b) => a.fecha.compareTo(b.fecha)),
        desde: asDate(j['desde']),
        hasta: asDate(j['hasta']),
        pesoInicialKg: asDouble(j['pesoInicialKg']),
        fechaPesoInicial: asDate(j['fechaPesoInicial']),
        origenPesoInicial: asString(j['origenPesoInicial']),
        pesoActualKg: asDouble(j['pesoActualKg']),
        pesoObjetivoKg: asDouble(j['pesoObjetivoKg']),
        kgBajados: asDouble(j['kgBajados']),
        kgParaObjetivo: asDouble(j['kgParaObjetivo']),
        progresoObjetivoPct: asDouble(j['progresoObjetivoPct']),
        ritmoSemanalKg: asDouble(j['ritmoSemanalKg']),
        fechaEstimadaObjetivo: asDate(j['fechaEstimadaObjetivo']),
      );
}

/// `GET /api/pesos`.
class WeightOverview {
  const WeightOverview({
    required this.pesos,
    required this.diario,
    this.tendenciaSemanalKg,
    this.pesoInicialKg,
    this.pesoActualKg,
    this.pesoObjetivoKg,
    this.kgBajados,
    this.kgParaObjetivo,
    this.progresoObjetivoPct,
    this.fechaEstimadaObjetivo,
  });

  final List<Pesaje> pesos;
  final List<PesoDiario> diario;
  final double? tendenciaSemanalKg;
  final double? pesoInicialKg;
  final double? pesoActualKg;
  final double? pesoObjetivoKg;
  final double? kgBajados;
  final double? kgParaObjetivo;
  final double? progresoObjetivoPct;
  final DateTime? fechaEstimadaObjetivo;

  factory WeightOverview.fromJson(Json j) {
    final pesos = asJsonList(j['pesos']).map(Pesaje.fromJson).toList()
      ..sort((a, b) => b.fechaHora.compareTo(a.fechaHora));
    final diario = asJsonList(j['diario']).map(PesoDiario.fromJson).toList()
      ..sort((a, b) => a.fecha.compareTo(b.fecha));
    return WeightOverview(
      pesos: pesos,
      diario: diario,
      tendenciaSemanalKg: asDouble(j['tendenciaSemanalKg']),
      pesoInicialKg: asDouble(j['pesoInicialKg']),
      pesoActualKg: asDouble(j['pesoActualKg']),
      pesoObjetivoKg: asDouble(j['pesoObjetivoKg']),
      kgBajados: asDouble(j['kgBajados']),
      kgParaObjetivo: asDouble(j['kgParaObjetivo']),
      progresoObjetivoPct: asDouble(j['progresoObjetivoPct']),
      fechaEstimadaObjetivo: asDate(j['fechaEstimadaObjetivo']),
    );
  }
}

/// Medición corporal; `porcentajeGrasa` lo calcula la API (US Navy).
class Medicion {
  const Medicion({
    required this.id,
    required this.fecha,
    this.cinturaCm,
    this.cuelloCm,
    this.caderaCm,
    this.pechoCm,
    this.brazoCm,
    this.musloCm,
    this.porcentajeGrasa,
    this.nota,
  });

  final String id;
  final DateTime fecha;
  final double? cinturaCm;
  final double? cuelloCm;
  final double? caderaCm;
  final double? pechoCm;
  final double? brazoCm;
  final double? musloCm;
  final double? porcentajeGrasa;
  final String? nota;

  factory Medicion.fromJson(Json j) => Medicion(
        id: '${j['id']}',
        fecha: asDate(j['fecha']) ?? DateTime.now(),
        cinturaCm: asDouble(j['cinturaCm']),
        cuelloCm: asDouble(j['cuelloCm']),
        caderaCm: asDouble(j['caderaCm']),
        pechoCm: asDouble(j['pechoCm']),
        brazoCm: asDouble(j['brazoCm']),
        musloCm: asDouble(j['musloCm']),
        porcentajeGrasa: asDouble(j['porcentajeGrasa']),
        nota: asString(j['nota']),
      );
}

/// Las seis medidas, en el orden de la pantalla.
enum Medida {
  cintura('Cintura', 'cinturaCm'),
  cuello('Cuello', 'cuelloCm'),
  cadera('Cadera', 'caderaCm'),
  pecho('Pecho', 'pechoCm'),
  brazo('Brazo', 'brazoCm'),
  muslo('Muslo', 'musloCm');

  const Medida(this.label, this.field);
  final String label;
  final String field;

  double? of(Medicion m) => switch (this) {
        Medida.cintura => m.cinturaCm,
        Medida.cuello => m.cuelloCm,
        Medida.cadera => m.caderaCm,
        Medida.pecho => m.pechoCm,
        Medida.brazo => m.brazoCm,
        Medida.muslo => m.musloCm,
      };
}

abstract interface class WeightRepository {
  Future<WeightOverview> overview({DateTime? desde, DateTime? hasta});

  /// Sin [desde], la API arranca en la fecha del peso inicial.
  Future<ProgresoPeso> progress({DateTime? desde, DateTime? hasta});
  Future<Pesaje> add({required double pesoKg, DateTime? fechaHora, String? nota});

  /// `PUT /api/pesos/{id}`. Sin [fechaHora] conserva la que tenía; [nota] reemplaza
  /// la anterior (null la borra).
  Future<Pesaje> update(String id, {required double pesoKg, DateTime? fechaHora, String? nota});
  Future<void> delete(String id);

  Future<List<Medicion>> measurements({DateTime? desde, DateTime? hasta});
  Future<Medicion> addMeasurement({DateTime? fecha, required Map<Medida, double> valores, String? nota});
  Future<void> deleteMeasurement(String id);
}
