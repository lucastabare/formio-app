import 'package:flutter/material.dart';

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

  static const success = Color(0xFF22C55E);
}

/// Los tres pilares de Formio, con su color e ícono fijos.
enum Pillar {
  training(FormioColors.training, Icons.fitness_center_rounded, 'Entrenamiento'),
  weight(FormioColors.weight, Icons.monitor_weight_outlined, 'Peso y medidas'),
  meals(FormioColors.meals, Icons.restaurant_rounded, 'Comidas');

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
