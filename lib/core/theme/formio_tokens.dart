import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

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
}

/// Los tres pilares de Formio, con su color e ícono fijos.
/// Set único de íconos: Material Symbols Rounded (fuente incluida en el
/// paquete, sin descargas). Contorno por defecto y relleno (`fill: 1`) para el
/// estado activo; ver [FormioIcon].
abstract final class FormioIcons {
  static const home = Symbols.home_rounded;
  static const weight = Symbols.monitor_weight_rounded;
  static const meals = Symbols.restaurant_rounded;
  static const gym = Symbols.fitness_center_rounded;
  static const treadmill = Symbols.directions_walk_rounded;
  static const account = Symbols.person_rounded;
  static const coach = Symbols.auto_awesome_rounded;
  static const bell = Symbols.notifications_rounded;
  static const measurements = Symbols.straighten_rounded;
  static const history = Symbols.history_rounded;
  static const burned = Symbols.local_fire_department_rounded;
  static const streak = Symbols.local_fire_department_rounded;
}

/// Ícono del set con relleno opcional (Material Symbols es una fuente variable).
class FormioIcon extends StatelessWidget {
  const FormioIcon(this.icon, {super.key, this.filled = false, this.color, this.size});
  final IconData icon;
  final bool filled;
  final Color? color;
  final double? size;

  @override
  Widget build(BuildContext context) =>
      Icon(icon, fill: filled ? 1 : 0, weight: filled ? 500 : 400, color: color, size: size);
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

abstract final class FormioSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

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
