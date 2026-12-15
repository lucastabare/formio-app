import '../../../core/utils/json.dart';

enum TipoComida {
  desayuno('Desayuno'),
  almuerzo('Almuerzo'),
  merienda('Merienda'),
  cena('Cena'),
  colacion('Colación');

  const TipoComida(this.label);
  final String label;

  /// Valor que viaja en la API (enum camelCase).
  String get api => name;

  static TipoComida parse(String? v) {
    final s = (v ?? '').toLowerCase().replaceAll('ó', 'o');
    return TipoComida.values.firstWhere((t) => t.name == s, orElse: () => TipoComida.colacion);
  }

  /// Sugerencia según la hora.
  static TipoComida forHour(int h) => switch (h) {
        < 11 => TipoComida.desayuno,
        < 15 => TipoComida.almuerzo,
        < 19 => TipoComida.merienda,
        < 23 => TipoComida.cena,
        _ => TipoComida.colacion,
      };
}

class Alimento {
  const Alimento({
    required this.id,
    required this.nombre,
    this.categoria,
    required this.kcalPor100g,
    this.proteinaPor100g = 0,
    this.carbohidratosPor100g = 0,
    this.grasaPor100g = 0,
    this.gramosPorUnidad,
    this.nombreUnidad,
  });

  final String id;
  final String nombre;
  final String? categoria;
  final double kcalPor100g;
  final double proteinaPor100g;
  final double carbohidratosPor100g;
  final double grasaPor100g;
  final double? gramosPorUnidad;
  final String? nombreUnidad;

  factory Alimento.fromJson(Json j) => Alimento(
        id: '${j['id']}',
        nombre: asString(j['nombre']) ?? '',
        categoria: asString(j['categoria']),
        kcalPor100g: asDouble(j['kcalPor100g']) ?? 0,
        proteinaPor100g: asDouble(j['proteinaPor100g']) ?? 0,
        carbohidratosPor100g: asDouble(j['carbohidratosPor100g']) ?? 0,
        grasaPor100g: asDouble(j['grasaPor100g']) ?? 0,
        gramosPorUnidad: asDouble(j['gramosPorUnidad']),
        nombreUnidad: asString(j['nombreUnidad']),
      );

  /// Ítem editable para [gramos] de este alimento.
  ItemDraft toDraft([double? gramos]) {
    final g = gramos ?? gramosPorUnidad ?? 100;
    return ItemDraft(
      alimentoId: id,
      descripcion: nombre,
      gramos: g,
      kcal: kcalPor100g * g / 100,
      proteinaG: proteinaPor100g * g / 100,
      carbohidratosG: carbohidratosPor100g * g / 100,
      grasaG: grasaPor100g * g / 100,
      origen: OrigenItem.catalogo,
    );
  }
}

/// Valores de `origen` de `ItemInput` / `ComidaItemDto`.
abstract final class OrigenItem {
  static const catalogo = 'catalogo';
  static const ia = 'ia';
  static const manual = 'manual';
}

/// `ItemInput` de la API: lo que se revisa y edita antes de guardar.
class ItemDraft {
  const ItemDraft({
    this.alimentoId,
    required this.descripcion,
    required this.gramos,
    this.kcal,
    this.proteinaG,
    this.carbohidratosG,
    this.grasaG,
    this.origen,
  });

  final String? alimentoId;
  final String descripcion;
  final double gramos;
  final double? kcal;
  final double? proteinaG;
  final double? carbohidratosG;
  final double? grasaG;

  /// catalogo · ia · manual. Lo devuelve `/estimar` y se conserva al guardar.
  final String? origen;

  factory ItemDraft.fromJson(Json j, {String? origenPorDefecto}) => ItemDraft(
        alimentoId: asString(j['alimentoId']),
        descripcion: asString(j['descripcion']) ?? '',
        gramos: asDouble(j['gramos']) ?? 100,
        kcal: asDouble(j['kcal']),
        proteinaG: asDouble(j['proteinaG']),
        carbohidratosG: asDouble(j['carbohidratosG']),
        grasaG: asDouble(j['grasaG']),
        origen: asString(j['origen']) ?? origenPorDefecto,
      );

  /// Mismo redondeo que la API: kcal entera, macros con 1 decimal.
  Json toJson() => {
        'alimentoId': ?alimentoId,
        'descripcion': descripcion,
        'gramos': _r(gramos, 2),
        if (kcal != null) 'kcal': kcal!.round(),
        if (proteinaG != null) 'proteinaG': _r(proteinaG!, 1),
        if (carbohidratosG != null) 'carbohidratosG': _r(carbohidratosG!, 1),
        if (grasaG != null) 'grasaG': _r(grasaG!, 1),
        'origen': ?origen,
      };

  static double _r(double v, int decimals) {
    final f = decimals == 1 ? 10 : 100;
    return (v * f).roundToDouble() / f;
  }

  /// Cambia los gramos escalando kcal y macros en proporción.
  ItemDraft withGrams(double g) {
    if (gramos <= 0) return copyWith(gramos: g);
    final f = g / gramos;
    return ItemDraft(
      alimentoId: alimentoId,
      descripcion: descripcion,
      gramos: g,
      kcal: kcal == null ? null : kcal! * f,
      proteinaG: proteinaG == null ? null : proteinaG! * f,
      carbohidratosG: carbohidratosG == null ? null : carbohidratosG! * f,
      grasaG: grasaG == null ? null : grasaG! * f,
      origen: origen,
    );
  }

  ItemDraft copyWith({
    String? descripcion,
    double? gramos,
    double? kcal,
    double? proteinaG,
    double? carbohidratosG,
    double? grasaG,
    bool clearAlimento = false,
  }) =>
      ItemDraft(
        alimentoId: clearAlimento ? null : alimentoId,
        descripcion: descripcion ?? this.descripcion,
        gramos: gramos ?? this.gramos,
        kcal: kcal ?? this.kcal,
        proteinaG: proteinaG ?? this.proteinaG,
        carbohidratosG: carbohidratosG ?? this.carbohidratosG,
        grasaG: grasaG ?? this.grasaG,
        origen: origen,
      );
}

class ComidaItem {
  const ComidaItem({
    required this.id,
    this.alimentoId,
    required this.descripcion,
    required this.gramos,
    required this.kcal,
    this.proteinaG = 0,
    this.carbohidratosG = 0,
    this.grasaG = 0,
    this.origen,
  });

  final String id;
  final String? alimentoId;
  final String descripcion;
  final double gramos;
  final double kcal;
  final double proteinaG;
  final double carbohidratosG;
  final double grasaG;

  /// catalogo · ia · manual
  final String? origen;

  factory ComidaItem.fromJson(Json j) => ComidaItem(
        id: '${j['id']}',
        alimentoId: asString(j['alimentoId']),
        descripcion: asString(j['descripcion']) ?? '',
        gramos: asDouble(j['gramos']) ?? 0,
        kcal: asDouble(j['kcal']) ?? 0,
        proteinaG: asDouble(j['proteinaG']) ?? 0,
        carbohidratosG: asDouble(j['carbohidratosG']) ?? 0,
        grasaG: asDouble(j['grasaG']) ?? 0,
        origen: asString(j['origen']),
      );
}

class Comida {
  const Comida({
    required this.id,
    required this.fecha,
    required this.tipo,
    this.hora,
    this.nota,
    required this.kcalTotal,
    this.proteinaG = 0,
    this.carbohidratosG = 0,
    this.grasaG = 0,
    this.items = const [],
  });

  final String id;
  final DateTime fecha;
  final TipoComida tipo;

  /// "HH:mm" o "HH:mm:ss".
  final String? hora;
  final String? nota;
  final double kcalTotal;
  final double proteinaG;
  final double carbohidratosG;
  final double grasaG;
  final List<ComidaItem> items;

  String? get horaCorta => hora == null || hora!.length < 5 ? hora : hora!.substring(0, 5);

  factory Comida.fromJson(Json j) {
    final items = asJsonList(j['items']).map(ComidaItem.fromJson).toList();
    double sum(double Function(ComidaItem) f) => items.fold(0, (a, i) => a + f(i));
    return Comida(
      id: '${j['id']}',
      fecha: asDate(j['fecha']) ?? DateTime.now(),
      tipo: TipoComida.parse(asString(j['tipo'])),
      hora: asString(j['hora']),
      nota: asString(j['nota']),
      kcalTotal: asDouble(j['kcalTotal']) ?? sum((i) => i.kcal),
      proteinaG: asDouble(j['proteinaG']) ?? sum((i) => i.proteinaG),
      carbohidratosG: asDouble(j['carbohidratosG']) ?? sum((i) => i.carbohidratosG),
      grasaG: asDouble(j['grasaG']) ?? sum((i) => i.grasaG),
      items: items,
    );
  }
}

/// `GET /api/comidas/resumen`.
class ResumenDia {
  const ResumenDia({
    required this.fecha,
    this.kcal = 0,
    this.proteinaG = 0,
    this.carbohidratosG = 0,
    this.grasaG = 0,
    this.kcalObjetivo,
    this.proteinaObjetivoG,
    this.restanteKcal,
    this.restanteProteinaG,
    this.cantidadComidas = 0,
  });

  final DateTime fecha;
  final double kcal;
  final double proteinaG;
  final double carbohidratosG;
  final double grasaG;
  final double? kcalObjetivo;
  final double? proteinaObjetivoG;
  final double? restanteKcal;
  final double? restanteProteinaG;
  final int cantidadComidas;

  factory ResumenDia.fromJson(Json j) {
    final c = asJson(j['consumido']);
    final o = asJson(j['objetivo']);
    return ResumenDia(
      fecha: asDate(j['fecha']) ?? DateTime.now(),
      kcal: asDouble(c['kcal']) ?? 0,
      proteinaG: asDouble(c['proteinaG']) ?? 0,
      carbohidratosG: asDouble(c['carbohidratosG']) ?? 0,
      grasaG: asDouble(c['grasaG']) ?? 0,
      kcalObjetivo: asDouble(o['kcal']),
      proteinaObjetivoG: asDouble(o['proteinaG']),
      restanteKcal: asDouble(j['restanteKcal']),
      restanteProteinaG: asDouble(j['restanteProteinaG']),
      cantidadComidas: asInt(j['cantidadComidas']) ?? 0,
    );
  }
}

/// `POST /api/comidas/estimar`: ítems editables; no guarda nada.
class Estimacion {
  const Estimacion({required this.origen, required this.items});

  /// ia · catalogo
  final String origen;
  final List<ItemDraft> items;

  factory Estimacion.fromJson(Json j) => Estimacion(
        origen: asString(j['origen']) ?? OrigenItem.catalogo,
        items: [
          for (final i in asJsonList(j['items']))
            ItemDraft.fromJson(i, origenPorDefecto: asString(j['origen']) ?? OrigenItem.catalogo),
        ],
      );
}

abstract interface class MealsRepository {
  Future<List<Comida>> day(DateTime fecha);
  Future<ResumenDia> summary(DateTime fecha);
  Future<List<Alimento>> searchFoods(String query, {int limite = 30});
  Future<Comida> create({
    required DateTime fecha,
    required TipoComida tipo,
    String? hora,
    String? nota,
    required List<ItemDraft> items,
  });
  Future<Comida> addItem(String comidaId, ItemDraft item);
  Future<Comida> removeItem(String comidaId, String itemId);
  Future<void> delete(String comidaId);
  Future<Estimacion> estimate(String texto);
}
