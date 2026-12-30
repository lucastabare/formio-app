import 'package:flutter/material.dart';

import 'formio_symbols.dart';

/// Tokens de diseño "Carbon & Crimson". Única fuente de colores, tipografías,
/// radios y espaciados de la app: ninguna pantalla define colores sueltos.
abstract final class FormioColors {
  // Fondos
  static const background = Color(0xFF09090B);
  static const card = Color(0xFF121215);
  static const surface = Color(0xFF1C1C21);
  static const border = Color(0xFF27272A);

  // Rojo
  static const red = Color(0xFFDC2626);
  static const redHighlight = Color(0xFFF87171);
  static const redDeep = Color(0xFF991B1B);

  // Degradado metálico (botón "+ Registrar" y logo)
  static const metal1 = Color(0xFFEF4444);
  static const metal2 = Color(0xFFB91C1C);
  static const metal3 = Color(0xFF7F1D1D);

  // Textos
  static const textPrimary = Color(0xFFF4F4F5);
  static const textSecondary = Color(0xFFA1A1AA);
  static const textDisabled = Color(0xFF52525B);

  // Pilares
  static const training = Color(0xFFEF4444);
  static const weight = Color(0xFFE4E4E7);
  static const meals = Color(0xFFF59E0B);
  static const treadmill = training;

  /// Plata del wordmark.
  static const silver = Color(0xFFE4E4E7);

  static const success = Color(0xFF22C55E);

  /// Indicador del tab activo de la bottom bar: rojo muy oscuro sobre la card.
  static const navIndicator = Color(0xFF2A1215);
}

/// Set único de íconos: Material Symbols Rounded, en dos fuentes estáticas
/// propias ([Sym] contorno, [SymFilled] relleno; ver tool/icons/generate_icons.py).
/// No se usa la fuente variable del paquete porque el tree-shaking del build
/// release le rompe las variaciones y los íconos sin relleno no se veían.
abstract final class FormioIcons {
  static const home = Sym.home;
  static const weight = Sym.monitorWeight;
  static const meals = Sym.restaurant;
  static const gym = Sym.fitnessCenter;
  static const treadmill = Sym.directionsWalk;
  static const account = Sym.person;
  static const coach = Sym.autoAwesome;
  static const bell = Sym.notifications;
  static const measurements = Sym.straighten;
  static const history = Sym.history;
  static const burned = Sym.localFireDepartment;
  static const streak = Sym.localFireDepartment;
}

/// Ícono del set: contorno o relleno (estado activo).
class FormioIcon extends StatelessWidget {
  const FormioIcon(this.icon, {super.key, this.filled = false, this.color, this.size});
  final IconData icon;
  final bool filled;
  final Color? color;
  final double? size;

  @override
  Widget build(BuildContext context) =>
      Icon(filled ? (symFilledByCodePoint[icon.codePoint] ?? icon) : icon, color: color, size: size);
}

enum Pillar {
  training(FormioColors.training, FormioIcons.gym, 'Entrenamiento'),
  weight(FormioColors.weight, FormioIcons.weight, 'Peso y medidas'),
  meals(FormioColors.meals, FormioIcons.meals, 'Comidas'),
  treadmill(FormioColors.treadmill, FormioIcons.treadmill, 'Cinta');

  const Pillar(this.color, this.icon, this.label);
  final Color color;
  final IconData icon;
  final String label;
}

abstract final class FormioGradients {
  /// Degradado metálico a 135°: de arriba-izquierda a abajo-derecha.
  static const metallic = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [FormioColors.metal1, FormioColors.metal2, FormioColors.metal3],
  );

  /// El mismo degradado a lo largo (barras de progreso): del rojo profundo al brillante.
  static const metallicHorizontal = LinearGradient(
    colors: [FormioColors.metal3, FormioColors.metal2, FormioColors.metal1],
  );
}

abstract final class FormioFonts {
  static const display = 'SpaceGrotesk';
  static const body = 'Inter';
  static const mono = 'JetBrainsMono';
}

abstract final class FormioRadii {
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
}

/// Espaciado: múltiplos de 4. Márgenes laterales [page] (16), separación
/// entre tarjetas [gap] (12), padding interno de tarjeta [card] (16).
abstract final class FormioSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;

  static const page = lg;
  static const gap = md;
  static const card = lg;

  /// Botón flotante "Coach": círculo de 48 dp a 16 dp del borde.
  static const fabSize = 48.0;

  /// Padding inferior de toda pantalla scrolleable dentro del shell: alto del
  /// FAB + su margen (16) + 16 de aire, para que el último elemento nunca
  /// quede tapado.
  static const scrollBottom = fabSize + lg + lg;

  /// Área táctil mínima.
  static const minTouch = 48.0;
}

/// Padding estándar de una pantalla scrolleable del shell.
const kPagePadding = EdgeInsets.fromLTRB(FormioSpace.page, FormioSpace.lg, FormioSpace.page, FormioSpace.scrollBottom);

/// Estilos de texto con nombre propio. Los números (peso, kcal, reps,
/// cronómetro) van siempre en mono.
abstract final class FormioText {
  static const logo = TextStyle(
    fontFamily: FormioFonts.display,
    fontWeight: FontWeight.w700,
    fontSize: 22,
    letterSpacing: -0.5,
  );

  static TextStyle mono({
    double size = 16,
    FontWeight weight = FontWeight.w500,
    Color color = FormioColors.textPrimary,
  }) =>
      TextStyle(
        fontFamily: FormioFonts.mono,
        fontSize: size,
        fontWeight: weight,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}
