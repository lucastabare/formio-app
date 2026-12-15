import 'dart:convert';

import '../../../core/utils/json.dart';

/// Receta detectada en una respuesta del coach.
class Receta {
  const Receta({
    required this.titulo,
    this.ingredientes = const [],
    this.pasos = const [],
    this.kcal,
    this.proteinaG,
  });

  final String titulo;
  final List<String> ingredientes;
  final List<String> pasos;
  final double? kcal;
  final double? proteinaG;

  /// Suma de los gramos que aparecen en los ingredientes ("200 g de pollo").
  double? get gramosEstimados {
    var total = 0.0;
    for (final i in ingredientes) {
      final m = RegExp(r'(\d+(?:[.,]\d+)?)\s*(g|gr|gramos|ml)\b', caseSensitive: false).firstMatch(i);
      if (m != null) total += double.parse(m.group(1)!.replaceAll(',', '.'));
    }
    return total > 0 ? total : null;
  }

  factory Receta.fromJson(Json j) {
    List<String> list(dynamic v) => v is List
        ? v
            .map((e) => e is Map
                ? [e['cantidad'], e['nombre'] ?? e['ingrediente'] ?? e['descripcion']].where((x) => x != null).join(' ')
                : '$e')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList()
        : const [];
    return Receta(
      titulo: asString(j['titulo']) ?? asString(j['nombre']) ?? 'Receta',
      ingredientes: list(j['ingredientes']),
      pasos: list(j['pasos'] ?? j['preparacion']),
      kcal: asDouble(j['kcal'] ?? j['kcalAprox'] ?? j['calorias']),
      proteinaG: asDouble(j['proteinaG'] ?? j['proteinaAprox'] ?? j['proteina']),
    );
  }
}

/// Trozo de una respuesta: texto o receta.
sealed class CoachSegment {
  const CoachSegment();
}

class TextSegment extends CoachSegment {
  const TextSegment(this.text);
  final String text;
}

class RecipeSegment extends CoachSegment {
  const RecipeSegment(this.receta);
  final Receta receta;
}

/// Separa una respuesta en texto y recetas. Reconoce, en este orden:
/// 0. [receta] estructurada (el objeto `receta` de la IA, si la API lo reenvía):
///    el texto se muestra tal cual y la receta va en una card al final.
/// 1. Bloques ```json / ```receta con `{ titulo|nombre, ingredientes, pasos, kcal|kcalAprox, proteinaG|proteinaAprox }`.
/// 2. Markdown con un encabezado "Ingredientes" y otro "Pasos"/"Preparación",
///    con kcal y proteína aproximadas en las líneas cercanas.
List<CoachSegment> parseCoachResponse(String text, {Map<String, dynamic>? receta}) {
  if (receta != null && (receta['ingredientes'] is List || receta['pasos'] is List)) {
    return [
      if (text.trim().isNotEmpty) TextSegment(text),
      RecipeSegment(Receta.fromJson(receta)),
    ];
  }
  final fenced = RegExp(r'```(?:json|receta)?\s*\n?([\s\S]*?)```');
  final out = <CoachSegment>[];
  var cursor = 0;
  for (final m in fenced.allMatches(text)) {
    Receta? r;
    try {
      final j = jsonDecode(m.group(1)!.trim());
      if (j is Map && (j['ingredientes'] is List || j['pasos'] is List)) r = Receta.fromJson(j.cast());
    } catch (_) {}
    if (r == null) continue;
    out.addAll(_parseMarkdown(text.substring(cursor, m.start)));
    out.add(RecipeSegment(r));
    cursor = m.end;
  }
  out.addAll(_parseMarkdown(text.substring(cursor)));
  return out.where((s) => s is! TextSegment || s.text.trim().isNotEmpty).toList();
}

final _hdr = r'^\s*(?:#{1,6}\s*)?(?:\*\*|__)?\s*';
final _ingRe = RegExp('${_hdr}ingredientes\\b', caseSensitive: false);
final _stepsRe = RegExp(
    '$_hdr(?:pasos|preparaci[oó]n|procedimiento|instrucciones|modo de preparaci[oó]n|c[oó]mo (?:se )?hace(?:rlo)?)\\b',
    caseSensitive: false);
final _bulletRe = RegExp(r'^\s*(?:[-*•·]|\d+[.)])\s+');
final _kcalRe = RegExp(r'(\d+(?:[.,]\d+)?)\s*(?:kcal|calor[ií]as)', caseSensitive: false);
final _protRe = RegExp(
    r'(?:(\d+(?:[.,]\d+)?)\s*g(?:r|ramos)?\s*(?:de\s+)?prote[ií]na)|(?:prote[ií]nas?[^\d\n]{0,20}(\d+(?:[.,]\d+)?)\s*g)',
    caseSensitive: false);
final _anyHeaderRe = RegExp(r'^\s*(?:#{1,6}\s+\S|\*\*[^*]+\*\*\s*:?\s*$)');

String _clean(String s) =>
    s.replaceAll(_bulletRe, '').replaceAll(RegExp(r'\*\*|__'), '').replaceAll(RegExp(r'^\s*#+\s*'), '').trim();

List<CoachSegment> _parseMarkdown(String text) {
  final lines = text.split('\n');
  final iIng = lines.indexWhere(_ingRe.hasMatch);
  if (iIng < 0) return [TextSegment(text)];

  // Título: línea no vacía previa si parece encabezado o "Receta: ...".
  var start = iIng;
  var titulo = 'Receta';
  for (var k = iIng - 1; k >= 0 && k >= iIng - 3; k--) {
    final l = lines[k].trim();
    if (l.isEmpty) continue;
    final looksTitle = l.startsWith('#') ||
        RegExp(r'^\*\*.+\*\*:?$').hasMatch(l) ||
        RegExp(r'^receta\b', caseSensitive: false).hasMatch(l) ||
        (l.length <= 60 && !l.endsWith('.') && !l.endsWith('?') && !l.endsWith(':'));
    if (looksTitle) {
      titulo = _clean(l).replaceFirst(RegExp(r'^receta\s*:\s*', caseSensitive: false), '');
      if (titulo.isEmpty) titulo = 'Receta';
      start = k;
    }
    break;
  }

  final ingredientes = <String>[];
  final pasos = <String>[];
  var i = iIng + 1;
  // Ingredientes en la misma línea: "Ingredientes: pollo, arroz".
  final inline = lines[iIng].split(':');
  if (inline.length > 1 && _clean(inline.sublist(1).join(':')).isNotEmpty) {
    ingredientes.addAll(_clean(inline.sublist(1).join(':')).split(',').map((s) => s.trim()).where((s) => s.isNotEmpty));
  }
  for (; i < lines.length; i++) {
    final l = lines[i];
    if (_stepsRe.hasMatch(l)) break;
    if (l.trim().isEmpty) {
      if (ingredientes.isNotEmpty && i + 1 < lines.length && !_bulletRe.hasMatch(lines[i + 1]) && !_stepsRe.hasMatch(lines[i + 1])) {
        break;
      }
      continue;
    }
    if (_anyHeaderRe.hasMatch(l) && !_bulletRe.hasMatch(l)) break;
    ingredientes.add(_clean(l));
  }
  var end = i;
  if (i < lines.length && _stepsRe.hasMatch(lines[i])) {
    for (i = i + 1; i < lines.length; i++) {
      final l = lines[i];
      if (l.trim().isEmpty) {
        if (pasos.isNotEmpty && (i + 1 >= lines.length || !_bulletRe.hasMatch(lines[i + 1]))) break;
        continue;
      }
      if (_anyHeaderRe.hasMatch(l) && !_bulletRe.hasMatch(l)) break;
      if (pasos.isNotEmpty && !_bulletRe.hasMatch(l) && (_kcalRe.hasMatch(l) || _protRe.hasMatch(l))) break;
      pasos.add(_clean(l));
    }
    end = i;
  }

  // Macros: en el bloque o en las 4 líneas siguientes.
  double? kcal;
  double? prot;
  final scanEnd = (end + 4).clamp(0, lines.length);
  for (var k = start; k < scanEnd; k++) {
    final l = lines[k];
    final isMacroLine = _kcalRe.hasMatch(l) || _protRe.hasMatch(l);
    kcal ??= double.tryParse(_kcalRe.firstMatch(l)?.group(1)?.replaceAll(',', '.') ?? '');
    final pm = _protRe.firstMatch(l);
    prot ??= double.tryParse((pm?.group(1) ?? pm?.group(2) ?? '').replaceAll(',', '.'));
    if (k >= end && isMacroLine) end = k + 1;
  }

  if (ingredientes.isEmpty) return [TextSegment(text)];
  return [
    TextSegment(lines.sublist(0, start).join('\n').trim()),
    RecipeSegment(Receta(titulo: titulo, ingredientes: ingredientes, pasos: pasos, kcal: kcal, proteinaG: prot)),
    ..._parseMarkdown(lines.sublist(end).join('\n').trim()),
  ];
}
