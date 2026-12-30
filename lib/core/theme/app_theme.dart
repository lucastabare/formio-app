import 'package:flutter/material.dart';

import 'formio_tokens.dart';

/// Tema oscuro único de Formio.
abstract final class AppTheme {
  static ThemeData get dark {
    const scheme = ColorScheme.dark(
      primary: FormioColors.red,
      onPrimary: FormioColors.textPrimary,
      primaryContainer: FormioColors.redDeep,
      onPrimaryContainer: FormioColors.textPrimary,
      secondary: FormioColors.redHighlight,
      onSecondary: FormioColors.background,
      tertiary: FormioColors.meals,
      surface: FormioColors.card,
      onSurface: FormioColors.textPrimary,
      onSurfaceVariant: FormioColors.textSecondary,
      surfaceContainerLowest: FormioColors.background,
      surfaceContainerLow: FormioColors.card,
      surfaceContainer: FormioColors.card,
      surfaceContainerHigh: FormioColors.surface,
      surfaceContainerHighest: FormioColors.surface,
      outline: FormioColors.border,
      outlineVariant: FormioColors.border,
      error: FormioColors.redHighlight,
      onError: FormioColors.background,
      shadow: Colors.transparent,
    );

    const display = FormioFonts.display;
    final textTheme = const TextTheme(
      displayLarge: TextStyle(fontFamily: display, fontWeight: FontWeight.w700, fontSize: 48, letterSpacing: -1),
      displayMedium: TextStyle(fontFamily: display, fontWeight: FontWeight.w700, fontSize: 36, letterSpacing: -0.8),
      displaySmall: TextStyle(fontFamily: display, fontWeight: FontWeight.w600, fontSize: 30, letterSpacing: -0.5),
      headlineLarge: TextStyle(fontFamily: display, fontWeight: FontWeight.w600, fontSize: 28),
      headlineMedium: TextStyle(fontFamily: display, fontWeight: FontWeight.w600, fontSize: 24),
      headlineSmall: TextStyle(fontFamily: display, fontWeight: FontWeight.w600, fontSize: 20),
      titleLarge: TextStyle(fontFamily: display, fontWeight: FontWeight.w600, fontSize: 20),
      titleMedium: TextStyle(fontFamily: display, fontWeight: FontWeight.w600, fontSize: 16),
      titleSmall: TextStyle(fontFamily: FormioFonts.body, fontWeight: FontWeight.w600, fontSize: 14),
      bodyLarge: TextStyle(fontFamily: FormioFonts.body, fontSize: 16),
      bodyMedium: TextStyle(fontFamily: FormioFonts.body, fontSize: 14),
      bodySmall: TextStyle(fontFamily: FormioFonts.body, fontSize: 12, color: FormioColors.textSecondary),
      labelLarge: TextStyle(fontFamily: FormioFonts.body, fontWeight: FontWeight.w600, fontSize: 14),
      labelMedium: TextStyle(fontFamily: FormioFonts.body, fontWeight: FontWeight.w500, fontSize: 12),
      labelSmall: TextStyle(fontFamily: FormioFonts.body, fontWeight: FontWeight.w500, fontSize: 11),
    ).apply(bodyColor: FormioColors.textPrimary, displayColor: FormioColors.textPrimary);

    final roundedBorder = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(FormioRadii.md),
    );
    OutlineInputBorder inputBorder(Color c) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(FormioRadii.md),
          borderSide: BorderSide(color: c),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      fontFamily: FormioFonts.body,
      textTheme: textTheme,
      scaffoldBackgroundColor: FormioColors.background,
      canvasColor: FormioColors.background,
      dividerColor: FormioColors.border,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: const AppBarTheme(
        backgroundColor: FormioColors.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: FormioColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: display,
          fontWeight: FontWeight.w600,
          fontSize: 18,
          color: FormioColors.textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: FormioColors.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FormioRadii.lg),
          side: const BorderSide(color: FormioColors.border),
        ),
      ),
      dividerTheme: const DividerThemeData(color: FormioColors.border, thickness: 1, space: 1),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: FormioColors.card,
        surfaceTintColor: Colors.transparent,
        // Activo: ícono relleno #F4F4F5 sobre #2A1215 con borde rojo de acento.
        indicatorColor: FormioColors.navIndicator,
        indicatorShape: const StadiumBorder(side: BorderSide(color: FormioColors.redDeep)),
        elevation: 0,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontFamily: FormioFonts.body,
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
            color: s.contains(WidgetState.selected)
                ? FormioColors.textPrimary
                : FormioColors.textSecondary,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            size: 24,
            color: s.contains(WidgetState.selected) ? FormioColors.textPrimary : FormioColors.textSecondary,
          ),
        ),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: FormioColors.textPrimary,
        unselectedLabelColor: FormioColors.textSecondary,
        indicatorColor: FormioColors.red,
        dividerColor: FormioColors.border,
        labelStyle: TextStyle(fontFamily: FormioFonts.body, fontWeight: FontWeight.w600),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: FormioColors.surface,
        labelStyle: const TextStyle(color: FormioColors.textSecondary),
        hintStyle: const TextStyle(color: FormioColors.textDisabled),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: inputBorder(FormioColors.border),
        enabledBorder: inputBorder(FormioColors.border),
        focusedBorder: inputBorder(FormioColors.red),
        errorBorder: inputBorder(FormioColors.redHighlight),
        focusedErrorBorder: inputBorder(FormioColors.redHighlight),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: FormioColors.red,
          foregroundColor: FormioColors.textPrimary,
          disabledBackgroundColor: FormioColors.surface,
          disabledForegroundColor: FormioColors.textDisabled,
          minimumSize: const Size(64, 48),
          shape: roundedBorder,
          textStyle: textTheme.labelLarge,
        ).copyWith(
          overlayColor: const WidgetStatePropertyAll(FormioColors.redDeep),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: FormioColors.textPrimary,
          side: const BorderSide(color: FormioColors.border),
          minimumSize: const Size(64, 48),
          shape: roundedBorder,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: FormioColors.redHighlight),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: FormioColors.textPrimary),
      ),
      // Segmento elegido: fondo carbón rojizo con borde rojo y texto principal,
      // como el indicador de la barra inferior.
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 40)),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontFamily: FormioFonts.body, fontSize: 14, fontWeight: FontWeight.w600),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? FormioColors.navIndicator : Colors.transparent,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? FormioColors.textPrimary : FormioColors.textSecondary,
          ),
          side: const WidgetStatePropertyAll(BorderSide(color: FormioColors.border)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(FormioRadii.md)),
          ),
          overlayColor: WidgetStatePropertyAll(FormioColors.red.withValues(alpha: 0.12)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: FormioColors.surface,
        side: const BorderSide(color: FormioColors.border),
        labelStyle: const TextStyle(fontFamily: FormioFonts.body, fontSize: 12, color: FormioColors.textPrimary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(FormioRadii.sm)),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: FormioColors.surface,
        foregroundColor: FormioColors.textPrimary,
        // FAB "Coach": círculo de 48 dp.
        smallSizeConstraints: BoxConstraints.tightFor(width: FormioSpace.fabSize, height: FormioSpace.fabSize),
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: FormioColors.card,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: FormioColors.border,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: FormioColors.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FormioRadii.lg),
          side: const BorderSide(color: FormioColors.border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: FormioColors.surface,
        contentTextStyle: const TextStyle(color: FormioColors.textPrimary, fontFamily: FormioFonts.body),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FormioRadii.md),
          side: const BorderSide(color: FormioColors.border),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: FormioColors.red,
        linearTrackColor: FormioColors.surface,
        circularTrackColor: FormioColors.surface,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? FormioColors.textPrimary : FormioColors.textSecondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? FormioColors.red : FormioColors.surface,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(FormioColors.border),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: FormioColors.textSecondary,
        textColor: FormioColors.textPrimary,
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: FormioColors.red,
        textColor: FormioColors.textPrimary,
      ),
    );
  }
}
