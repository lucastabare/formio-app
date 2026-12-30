import '../../../core/utils/json.dart';

/// Ejercicio prescripto en la rutina del día.
class EjercicioPrescrito {
  const EjercicioPrescrito({
    required this.rutinaEjercicioId,
    required this.clave,
    required this.nombre,
    this.ejercicioId,
    required this.tipo,
    this.series = 0,
    this.repsMin,
    this.repsMax,
    this.duracionSeg,
    this.duracionMin,
    this.descansoSeg,
    this.pesoSugeridoKg,
    this.indicacion,
    this.notas,
    this.imagenes = const [],
  });

  final String rutinaEjercicioId;
  final String clave;
  final String nombre;
  final String? ejercicioId;

  /// fuerza · core · cardio
  final String tipo;
  final int series;
  final int? repsMin;
  final int? repsMax;
  final int? duracionSeg;
  final int? duracionMin;
  final int? descansoSeg;
  final double? pesoSugeridoKg;
  final String? indicacion;
  final String? notas;

  /// URLs públicas de las 2 imágenes (vienen en rutina-del-dia y plan-semanal).
  final List<String> imagenes;

  bool get esFuerza => tipo == 'fuerza';
  bool get esCardio => tipo == 'cardio';
  bool get esCore => tipo == 'core';

  /// "3 × 10–12", "2 × 30 s", "35 min".
  String get prescripcion {
    if (esCardio) return '${duracionMin ?? ((duracionSeg ?? 0) ~/ 60)} min';
    final n = series > 0 ? '$series × ' : '';
    if (duracionSeg != null && (repsMin == null || esCore)) return '$n$duracionSeg s';
    if (repsMin != null && repsMax != null && repsMin != repsMax) return '$n$repsMin–$repsMax';
    return '$n${repsMax ?? repsMin ?? ''}';
  }

  factory EjercicioPrescrito.fromJson(Json j) => EjercicioPrescrito(
        rutinaEjercicioId: '${j['rutinaEjercicioId']}',
        clave: asString(j['clave']) ?? '',
        nombre: asString(j['nombre']) ?? '',
        ejercicioId: asString(j['ejercicioId']),
        tipo: asString(j['tipo']) ?? 'fuerza',
        series: asInt(j['series']) ?? 0,
        repsMin: asInt(j['repsMin']),
        repsMax: asInt(j['repsMax']),
        duracionSeg: asInt(j['duracionSeg']),
        duracionMin: asInt(j['duracionMin']),
        descansoSeg: asInt(j['descansoSeg']),
        pesoSugeridoKg: asDouble(j['pesoSugeridoKg']),
        indicacion: asString(j['indicacion']),
        notas: asString(j['notas']),
        imagenes: asStringList(j['imagenes']),
      );

  /// "4 series × 10–12 reps", "3 × 45 s", "20 min".
  String get prescripcionLarga {
    if (esCardio) return prescripcion;
    final reps = duracionSeg != null && (repsMin == null || esCore)
        ? '$duracionSeg s'
        : (repsMin != null && repsMax != null && repsMin != repsMax ? '$repsMin–$repsMax reps' : '${repsMax ?? repsMin ?? '—'} reps');
    return series > 0 ? '$series ${series == 1 ? 'serie' : 'series'} × $reps' : reps;
  }
}

/// `plan` de `rutina-del-dia`: el plan activo (asignado por el profe o el
/// generado automático) con la semana vigente.
class PlanVigente {
  const PlanVigente({required this.nombre, required this.semanaVigente, this.origen, this.cantidadSemanas, this.terminado = false});

  final String nombre;
  final String? origen;
  final int semanaVigente;

  /// null en el plan generado (no tiene un final fijo).
  final int? cantidadSemanas;

  /// Pasó la última semana: se repite la última.
  final bool terminado;

  String get semanaLabel =>
      cantidadSemanas == null ? 'Semana $semanaVigente' : 'Semana ${semanaVigente.clamp(1, cantidadSemanas!)} de $cantidadSemanas';

  static PlanVigente? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final j = asJson(raw);
    final semana = asInt(j['semanaVigente']);
    final nombre = asString(j['nombre']);
    if (semana == null || nombre == null || nombre.isEmpty) return null;
    return PlanVigente(
      nombre: nombre,
      origen: asString(j['origen']),
      semanaVigente: semana,
      cantidadSemanas: asInt(j['cantidadSemanas']),
      terminado: j['terminado'] == true,
    );
  }
}

/// `GET /api/plan/rutina-del-dia`.
class RutinaDelDia {
  const RutinaDelDia({
    required this.fecha,
    required this.tipoDia,
    this.semana,
    this.fase,
    this.codigo,
    this.nombre,
    this.ejercicios = const [],
    this.sesionId,
    this.plan,
  });

  final DateTime fecha;

  /// fuerza · cardio · descanso
  final String tipoDia;
  final int? semana;

  /// tecnica · progresion · consolidacion
  final String? fase;
  final String? codigo;
  final String? nombre;
  final List<EjercicioPrescrito> ejercicios;
  final String? sesionId;
  final PlanVigente? plan;

  bool get esDescanso => tipoDia == 'descanso';

  String get titulo => esDescanso ? 'Descanso' : (nombre ?? (tipoDia == 'cardio' ? 'Cardio' : 'Rutina ${codigo ?? ''}'));

  /// Letra corta para el plan semanal: A, B, C (cardio) o –.
  String get sigla => esDescanso ? '–' : (tipoDia == 'cardio' ? 'C' : (codigo ?? 'F'));

  String? get faseLabel => switch (fase) {
        'tecnica' => 'Técnica',
        'progresion' => 'Progresión',
        'consolidacion' => 'Consolidación',
        _ => fase,
      };

  factory RutinaDelDia.fromJson(Json j) {
    final r = asJson(j['rutina']);
    return RutinaDelDia(
      fecha: asDate(j['fecha']) ?? dateOnly(DateTime.now()),
      tipoDia: asString(j['tipoDia']) ?? 'descanso',
      semana: asInt(j['semana']),
      fase: asString(j['fase']),
      codigo: asString(r['codigo']),
      nombre: asString(r['nombre']),
      ejercicios: asJsonList(j['ejercicios']).map(EjercicioPrescrito.fromJson).toList(),
      sesionId: asString(j['sesionId']),
      plan: PlanVigente.fromJson(j['plan']),
    );
  }
}

class Serie {
  const Serie({
    required this.id,
    required this.rutinaEjercicioId,
    this.clave,
    this.numeroSerie = 1,
    this.pesoKg,
    this.reps,
    this.duracionSeg,
    this.fechaHora,
  });

  final String id;
  final String rutinaEjercicioId;
  final String? clave;
  final int numeroSerie;
  final double? pesoKg;
  final int? reps;
  final int? duracionSeg;
  final DateTime? fechaHora;

  factory Serie.fromJson(Json j) => Serie(
        id: '${j['id']}',
        rutinaEjercicioId: '${j['rutinaEjercicioId']}',
        clave: asString(j['clave']),
        numeroSerie: asInt(j['numeroSerie']) ?? 1,
        pesoKg: asDouble(j['pesoKg']),
        reps: asInt(j['reps']),
        duracionSeg: asInt(j['duracionSeg']),
        fechaHora: asDateTime(j['fechaHora']),
      );
}

/// `SesionDto` / `SesionResumenDto`.
/// "prensa-piernas" → "Prensa piernas".
String claveLegible(String clave) {
  final t = clave.replaceAll(RegExp(r'[-_]+'), ' ').trim();
  return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
}

class Sesion {
  const Sesion({
    required this.id,
    required this.fecha,
    this.codigoRutina,
    this.semana,
    this.inicio,
    this.fin,
    required this.estado,
    this.nota,
    this.series = const [],
    this.cantidadSeries,
    this.volumenKg,
  });

  final String id;
  final DateTime fecha;
  final String? codigoRutina;
  final int? semana;
  final DateTime? inicio;
  final DateTime? fin;

  /// enCurso · completada · cancelada
  final String estado;
  final String? nota;
  final List<Serie> series;
  final int? cantidadSeries;
  final double? volumenKg;

  bool get enCurso => estado == 'enCurso';
  bool get completada => estado == 'completada';

  Duration? get duracion => inicio == null ? null : (fin ?? DateTime.now()).difference(inicio!);

  List<Serie> seriesDe(String rutinaEjercicioId) =>
      series.where((s) => s.rutinaEjercicioId == rutinaEjercicioId).toList()
        ..sort((a, b) => a.numeroSerie.compareTo(b.numeroSerie));

  int get totalSeries => cantidadSeries ?? series.length;

  double get volumen =>
      volumenKg ?? series.fold<double>(0, (a, s) => a + (s.pesoKg ?? 0) * (s.reps ?? 0));

  factory Sesion.fromJson(Json j) => Sesion(
        id: '${j['id']}',
        fecha: asDate(j['fecha']) ?? dateOnly(DateTime.now()),
        codigoRutina: asString(j['codigoRutina']),
        semana: asInt(j['semana']),
        inicio: asDateTime(j['fechaHoraInicio']),
        fin: asDateTime(j['fechaHoraFin']),
        estado: asString(j['estado']) ?? 'enCurso',
        nota: asString(j['nota']),
        series: asJsonList(j['series']).map(Serie.fromJson).toList(),
        cantidadSeries: asInt(j['cantidadSeries']),
        volumenKg: asDouble(j['volumenKg']),
      );
}

class Ejercicio {
  const Ejercicio({
    required this.id,
    required this.nombre,
    this.grupoMuscular,
    this.equipamiento,
    this.nivel,
    this.musculosSecundarios = const [],
    this.instrucciones = const [],
    this.instruccionesTraducidas = true,
    this.imagenes = const [],
  });

  final String id;
  final String nombre;

  /// Músculo principal (en español si la API lo tiene traducido).
  final String? grupoMuscular;
  final List<String> musculosSecundarios;
  final String? equipamiento;
  final String? nivel;

  /// Pasos (en español si `instruccionesTraducidas`).
  final List<String> instrucciones;
  final bool instruccionesTraducidas;

  /// Las 2 URLs públicas (`https://…/media/<fuente>/<id>/0.jpg` y `1.jpg`),
  /// sin headers. Vacía si el ejercicio no tiene imágenes.
  final List<String> imagenes;

  factory Ejercicio.fromJson(Json j) {
    final id = '${j['id']}';
    // Instrucciones en español si están; pueden venir como lista o texto.
    List<String> instr(dynamic v) {
      if (v is List) return v.map((e) => '$e'.trim()).where((s) => s.isNotEmpty).toList();
      if (v is String && v.trim().isNotEmpty) {
        return v.split(RegExp(r'\n+')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
      }
      return const [];
    }

    final es = instr(j['instruccionesEs']);
    return Ejercicio(
      id: id,
      nombre: asString(j['nombreEs']) ?? asString(j['nombre']) ?? '',
      grupoMuscular: asString(j['grupoMuscularEs']) ?? asString(j['grupoMuscular']),
      equipamiento: asString(j['equipamientoEs']) ?? asString(j['equipamiento']),
      nivel: asString(j['nivel']),
      musculosSecundarios: asStringList(j['musculosSecundarios']),
      instrucciones: es.isNotEmpty ? es : instr(j['instrucciones']),
      instruccionesTraducidas: es.isNotEmpty || j['instruccionesTraducidas'] != false,
      imagenes: asStringList(j['imagenes']),
    );
  }
}

class HistorialSesion {
  const HistorialSesion({required this.fecha, this.mejorPesoKg, this.repsTotales, this.volumenKg, this.series});
  final DateTime fecha;
  final double? mejorPesoKg;
  final int? repsTotales;
  final double? volumenKg;
  final int? series;

  factory HistorialSesion.fromJson(Json j) => HistorialSesion(
        fecha: asDate(j['fecha']) ?? DateTime.now(),
        mejorPesoKg: asDouble(j['mejorPesoKg']),
        repsTotales: asInt(j['repsTotales']),
        volumenKg: asDouble(j['volumenKg']),
        series: j['series'] is List ? (j['series'] as List).length : asInt(j['series']),
      );
}

class Racha {
  const Racha({this.actual = 0, this.mejor = 0, this.ultimaFecha});
  final int actual;
  final int mejor;
  final DateTime? ultimaFecha;

  factory Racha.fromJson(Json j) =>
      Racha(actual: asInt(j['actual']) ?? 0, mejor: asInt(j['mejor']) ?? 0, ultimaFecha: asDate(j['ultimaFecha']));
}

class RutinaPlanEjercicio {
  const RutinaPlanEjercicio({required this.clave, required this.nombre, this.ejercicioId, this.tipo});
  final String clave;
  final String nombre;
  final String? ejercicioId;
  final String? tipo;

  factory RutinaPlanEjercicio.fromJson(Json j) => RutinaPlanEjercicio(
        clave: asString(j['clave']) ?? '',
        nombre: asString(j['nombre']) ?? '',
        ejercicioId: asString(j['ejercicioId']),
        tipo: asString(j['tipo']),
      );
}

class RutinaPlan {
  const RutinaPlan({required this.codigo, required this.nombre, this.ejercicios = const []});
  final String codigo;
  final String nombre;
  final List<RutinaPlanEjercicio> ejercicios;

  factory RutinaPlan.fromJson(Json j) => RutinaPlan(
        codigo: asString(j['codigo']) ?? '',
        nombre: asString(j['nombre']) ?? '',
        ejercicios: asJsonList(j['ejercicios']).map(RutinaPlanEjercicio.fromJson).toList(),
      );
}

/// `PlanDto`.
class Plan {
  const Plan({required this.id, this.fechaInicio, this.descripcion, this.rutinas = const []});
  final String id;
  final DateTime? fechaInicio;
  final String? descripcion;
  final List<RutinaPlan> rutinas;

  /// Ejercicios con id de catálogo, sin repetir (para progreso de cargas).
  List<RutinaPlanEjercicio> get ejerciciosConCatalogo {
    final seen = <String>{};
    return [
      for (final r in rutinas)
        for (final e in r.ejercicios)
          if (e.ejercicioId != null && e.tipo != 'cardio' && seen.add(e.ejercicioId!)) e,
    ];
  }

  factory Plan.fromJson(Json j) => Plan(
        id: '${j['id']}',
        fechaInicio: asDate(j['fechaInicio']),
        descripcion: asString(j['descripcion']),
        rutinas: asJsonList(j['rutinas']).map(RutinaPlan.fromJson).toList(),
      );
}

/// `GET /api/gym/plan-semanal`: lunes a domingo de la semana que contiene la fecha.
class PlanSemanal {
  const PlanSemanal({required this.desde, required this.hasta, required this.tienePlan, required this.dias});
  final DateTime desde;
  final DateTime hasta;
  final bool tienePlan;

  /// 7 días, lunes a domingo, con la forma de `rutina-del-dia`.
  final List<RutinaDelDia> dias;

  factory PlanSemanal.fromJson(Json j) {
    final dias = asJsonList(j['dias']).map(RutinaDelDia.fromJson).toList()..sort((a, b) => a.fecha.compareTo(b.fecha));
    return PlanSemanal(
      desde: asDate(j['desde']) ?? (dias.isEmpty ? dateOnly(DateTime.now()) : dias.first.fecha),
      hasta: asDate(j['hasta']) ?? (dias.isEmpty ? dateOnly(DateTime.now()) : dias.last.fecha),
      tienePlan: j['tienePlan'] == null ? dias.isNotEmpty : asBool(j['tienePlan']),
      dias: dias,
    );
  }
}

abstract interface class GymRepository {
  Future<RutinaDelDia> routineOfDay([DateTime? fecha]);

  /// La semana (lunes a domingo) que contiene [fecha]; por defecto, la actual.
  Future<PlanSemanal> weekPlan([DateTime? fecha]);

  /// null si no hay plan activo (404 PLAN_NO_ENCONTRADO).
  Future<Plan?> plan();
  Future<Plan> generatePlan({DateTime? fechaInicio});

  Future<Sesion> startSession({DateTime? fecha});
  Future<Sesion> session(String id);
  Future<Sesion> addSet(String sesionId, {required String rutinaEjercicioId, double? pesoKg, int? reps, int? duracionSeg});
  Future<Sesion> finish(String sesionId, {String? nota});
  Future<List<Sesion>> sessions({DateTime? desde, DateTime? hasta});

  Future<Ejercicio> exercise(String id);
  Future<List<HistorialSesion>> exerciseHistory(String id);
  Future<Racha> streak();
}
