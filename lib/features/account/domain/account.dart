import '../../../core/utils/json.dart';

enum Sexo {
  masculino('Hombre'),
  femenino('Mujer');

  const Sexo(this.label);
  final String label;

  static Sexo? parse(String? v) => Sexo.values.where((s) => s.name == v?.toLowerCase()).firstOrNull;
}

enum NivelActividad {
  sedentario('Sedentario', 'Poco o nada de ejercicio'),
  ligero('Ligero', '1–3 días por semana'),
  moderado('Moderado', '3–5 días por semana'),
  activo('Activo', '6–7 días por semana'),
  muyActivo('Muy activo', 'Trabajo físico o doble turno');

  const NivelActividad(this.label, this.detalle);
  final String label;
  final String detalle;

  static NivelActividad? parse(String? v) =>
      NivelActividad.values.where((n) => n.name.toLowerCase() == v?.toLowerCase()).firstOrNull;
}

/// Días de la semana como viajan en la API (minúscula, sin tilde).
enum Dia {
  lunes('Lun', 'Lunes'),
  martes('Mar', 'Martes'),
  miercoles('Mié', 'Miércoles'),
  jueves('Jue', 'Jueves'),
  viernes('Vie', 'Viernes'),
  sabado('Sáb', 'Sábado'),
  domingo('Dom', 'Domingo');

  const Dia(this.corto, this.label);
  final String corto;
  final String label;

  static Dia? parse(String? v) {
    final s = (v ?? '').toLowerCase().replaceAll('é', 'e').replaceAll('á', 'a');
    return Dia.values.where((d) => d.name == s).firstOrNull;
  }
}

/// "19:00:00" → "19:00".
String? horaCorta(String? v) => v == null || v.length < 5 ? v : v.substring(0, 5);

class Calculados {
  const Calculados({
    this.pesoActualKg,
    this.pesoInicialKg,
    this.pesoMinimoKg,
    this.imc,
    this.categoriaImc,
    this.tmbKcal,
    this.tdeeKcal,
    this.kcalObjetivo,
    this.proteinaObjetivoG,
    this.porcentajeGrasa,
    this.kgBajados,
    this.kgParaObjetivo,
    this.progresoObjetivoPct,
    this.fechaCalculo,
    this.fechaPesoInicial,
    this.origenPesoInicial,
  });

  final double? pesoActualKg;

  /// Peso inicial efectivo: el manual si está cargado, si no el primer pesaje.
  final double? pesoInicialKg;
  final DateTime? fechaPesoInicial;

  /// `manual` · `primerPesaje` · null
  final String? origenPesoInicial;
  bool get pesoInicialManual => origenPesoInicial == 'manual';
  final double? pesoMinimoKg;
  final double? imc;
  final String? categoriaImc;
  final double? tmbKcal;
  final double? tdeeKcal;
  final double? kcalObjetivo;
  final double? proteinaObjetivoG;
  final double? porcentajeGrasa;
  final double? kgBajados;
  final double? kgParaObjetivo;
  final double? progresoObjetivoPct;
  final DateTime? fechaCalculo;

  factory Calculados.fromJson(Json j) => Calculados(
        pesoActualKg: asDouble(j['pesoActualKg']),
        pesoInicialKg: asDouble(j['pesoInicialKg']),
        pesoMinimoKg: asDouble(j['pesoMinimoKg']),
        imc: asDouble(j['imc']),
        categoriaImc: asString(j['categoriaImc']),
        tmbKcal: asDouble(j['tmbKcal']),
        tdeeKcal: asDouble(j['tdeeKcal']),
        kcalObjetivo: asDouble(j['kcalObjetivo']),
        proteinaObjetivoG: asDouble(j['proteinaObjetivoG']),
        porcentajeGrasa: asDouble(j['porcentajeGrasa']),
        kgBajados: asDouble(j['kgBajados']),
        kgParaObjetivo: asDouble(j['kgParaObjetivo']),
        progresoObjetivoPct: asDouble(j['progresoObjetivoPct']),
        fechaCalculo: asDateTime(j['fechaCalculo']),
        fechaPesoInicial: asDate(j['fechaPesoInicial']),
        origenPesoInicial: asString(j['origenPesoInicial']),
      );
}

/// `PerfilDto`.
class Perfil {
  const Perfil({
    this.edad,
    this.sexo,
    this.alturaCm,
    this.nivelActividad,
    this.pesoObjetivoKg,
    this.ritmoObjetivoKgSemana,
    this.diasGym = const [Dia.lunes, Dia.miercoles, Dia.viernes],
    this.horaGym,
    this.diaCardio,
    this.horaLimitePeso,
    this.horaDaily = '09:30',
    this.diasDaily = const [Dia.lunes, Dia.martes, Dia.miercoles, Dia.jueves, Dia.viernes],
    this.tieneCinta = true,
    this.calculados = const Calculados(),
  });

  final int? edad;
  final Sexo? sexo;
  final double? alturaCm;
  final NivelActividad? nivelActividad;
  final double? pesoObjetivoKg;
  final double? ritmoObjetivoKgSemana;
  final List<Dia> diasGym;
  final String? horaGym;
  final Dia? diaCardio;
  final String? horaLimitePeso;

  /// Cinta en casa: se camina durante las dailys.
  final String horaDaily;
  final List<Dia> diasDaily;
  final bool tieneCinta;
  final Calculados calculados;

  factory Perfil.fromJson(Json j) => Perfil(
        edad: asInt(j['edad']),
        sexo: Sexo.parse(asString(j['sexo'])),
        alturaCm: asDouble(j['alturaCm']),
        nivelActividad: NivelActividad.parse(asString(j['nivelActividad'])),
        pesoObjetivoKg: asDouble(j['pesoObjetivoKg']),
        ritmoObjetivoKgSemana: asDouble(j['ritmoObjetivoKgSemana']),
        diasGym: asStringList(j['diasGym']).map(Dia.parse).whereType<Dia>().toList()
          ..sort((a, b) => a.index.compareTo(b.index)),
        horaGym: horaCorta(asString(j['horaGym'])),
        diaCardio: Dia.parse(asString(j['diaCardio'])),
        horaLimitePeso: horaCorta(asString(j['horaLimitePeso'])),
        horaDaily: horaCorta(asString(j['horaDaily'])) ?? '09:30',
        diasDaily: j['diasDaily'] == null
            ? const [Dia.lunes, Dia.martes, Dia.miercoles, Dia.jueves, Dia.viernes]
            : (asStringList(j['diasDaily']).map(Dia.parse).whereType<Dia>().toList()
              ..sort((a, b) => a.index.compareTo(b.index))),
        tieneCinta: j['tieneCinta'] == null || asBool(j['tieneCinta']),
        calculados: Calculados.fromJson(asJson(j['calculados'])),
      );

  /// Body de `PUT /api/perfil`.
  Json toUpdateJson() => {
        'edad': edad,
        'sexo': sexo?.name,
        'alturaCm': alturaCm,
        'nivelActividad': nivelActividad?.name,
        'pesoObjetivoKg': pesoObjetivoKg,
        'ritmoObjetivoKgSemana': ritmoObjetivoKgSemana,
        'diasGym': [for (final d in diasGym) d.name],
        'horaGym': horaGym,
        'diaCardio': diaCardio?.name,
        'horaLimitePeso': horaLimitePeso,
        'horaDaily': horaDaily,
        'diasDaily': [for (final d in diasDaily) d.name],
        'tieneCinta': tieneCinta,
      };

  Perfil copyWith({
    int? edad,
    Sexo? sexo,
    double? alturaCm,
    NivelActividad? nivelActividad,
    double? pesoObjetivoKg,
    double? ritmoObjetivoKgSemana,
    List<Dia>? diasGym,
    String? horaGym,
    Dia? diaCardio,
    String? horaLimitePeso,
    String? horaDaily,
    List<Dia>? diasDaily,
    bool? tieneCinta,
  }) =>
      Perfil(
        edad: edad ?? this.edad,
        sexo: sexo ?? this.sexo,
        alturaCm: alturaCm ?? this.alturaCm,
        nivelActividad: nivelActividad ?? this.nivelActividad,
        pesoObjetivoKg: pesoObjetivoKg ?? this.pesoObjetivoKg,
        ritmoObjetivoKgSemana: ritmoObjetivoKgSemana ?? this.ritmoObjetivoKgSemana,
        diasGym: diasGym ?? this.diasGym,
        horaGym: horaGym ?? this.horaGym,
        diaCardio: diaCardio ?? this.diaCardio,
        horaLimitePeso: horaLimitePeso ?? this.horaLimitePeso,
        horaDaily: horaDaily ?? this.horaDaily,
        diasDaily: diasDaily ?? this.diasDaily,
        tieneCinta: tieneCinta ?? this.tieneCinta,
        calculados: calculados,
      );
}

class AlimentoNoConsumido {
  const AlimentoNoConsumido({this.id, required this.nombre, this.excepciones = const []});
  final String? id;
  final String nombre;

  /// Lo único permitido de esa categoría (ej. pescados: merluza, salmón).
  final List<String> excepciones;

  factory AlimentoNoConsumido.fromJson(Json j) => AlimentoNoConsumido(
        id: asString(j['id']),
        nombre: asString(j['nombre']) ?? '',
        excepciones: asStringList(j['excepciones']),
      );

  Json toJson() => {'nombre': nombre, 'excepciones': excepciones};
}

class Logro {
  const Logro({required this.id, required this.tipo, required this.titulo, this.descripcion, this.valor, this.fecha});
  final String id;

  /// kgBajado · nuevoMinimo
  final String tipo;
  final String titulo;
  final String? descripcion;
  final double? valor;
  final DateTime? fecha;

  factory Logro.fromJson(Json j) => Logro(
        id: '${j['id']}',
        tipo: asString(j['tipo']) ?? '',
        titulo: asString(j['titulo']) ?? '',
        descripcion: asString(j['descripcion']),
        valor: asDouble(j['valor']),
        fecha: asDateTime(j['fecha']),
      );
}

abstract interface class AccountRepository {
  Future<Perfil> profile();
  Future<Perfil> updateProfile(Perfil p);

  /// `PUT /api/perfil/peso-inicial`. [pesoKg] null = volver a tomar el primer pesaje.
  Future<Perfil> setInitialWeight({double? pesoKg, DateTime? fecha});
  Future<List<AlimentoNoConsumido>> excludedFoods();
  Future<List<AlimentoNoConsumido>> updateExcludedFoods(List<AlimentoNoConsumido> items);
  Future<List<Logro>> achievements();
}
