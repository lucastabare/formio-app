import '../../../core/utils/json.dart';

/// Receta que propone el coach: el campo `receta` de `POST /api/coach/mensaje`
/// y de cada mensaje de `GET /api/coach/conversaciones/{id}`, con la forma de
/// la IA `{ nombre, ingredientes: [{ nombre, cantidad }], pasos, kcalAprox, proteinaAprox }`.
class Receta {
  const Receta({
    required this.titulo,
    this.ingredientes = const [],
    this.pasos = const [],
    this.kcal,
    this.proteinaG,
  });

  final String titulo;

  /// "cantidad nombre", por ejemplo "200 g pechuga de pollo".
  final List<String> ingredientes;
  final List<String> pasos;

  /// Por porción (`kcalAprox`, entero).
  final double? kcal;

  /// Por porción (`proteinaAprox`, gramos con un decimal).
  final double? proteinaG;

  /// null si no vino receta (o vino vacía).
  static Receta? tryParse(dynamic v) {
    if (v is! Map || v.isEmpty) return null;
    final r = Receta.fromJson(asJson(v));
    return r.ingredientes.isEmpty && r.pasos.isEmpty ? null : r;
  }

  factory Receta.fromJson(Json j) {
    List<String> texts(dynamic v) => v is List
        ? v
            .map((e) => e is Map ? [e['cantidad'], e['nombre']].where((x) => x != null && '$x'.trim().isNotEmpty).join(' ') : '$e')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList()
        : const [];
    return Receta(
      titulo: asString(j['nombre']) ?? 'Receta',
      ingredientes: texts(j['ingredientes']),
      pasos: texts(j['pasos']),
      kcal: asDouble(j['kcalAprox']),
      proteinaG: asDouble(j['proteinaAprox']),
    );
  }

  /// Suma de los gramos que aparecen en los ingredientes ("200 g ..."), para
  /// proponer los gramos del ítem al registrarla como comida.
  double? get gramosEstimados {
    var total = 0.0;
    for (final i in ingredientes) {
      final m = RegExp(r'(\d+(?:[.,]\d+)?)\s*(g|gr|gramos|ml)\b', caseSensitive: false).firstMatch(i);
      if (m != null) total += double.parse(m.group(1)!.replaceAll(',', '.'));
    }
    return total > 0 ? total : null;
  }
}
