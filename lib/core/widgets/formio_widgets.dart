import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/formio_tokens.dart';

/// Logo "Formio" en Space Grotesk con el degradado metálico.
/// Wordmark horizontal (isotipo "F" + "Formio" en plata), dibujado desde
/// `assets/brand/formio_wordmark.svg`. [size] es la altura del texto aproximada.
class FormioLogo extends StatelessWidget {
  const FormioLogo({super.key, this.size = 22});
  final double size;

  static const asset = 'assets/brand/formio_wordmark.svg';

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Formio',
        image: true,
        child: SvgPicture.asset(asset, height: size * 1.15, excludeFromSemantics: true),
      );
}

/// Solo el isotipo "F".
class FormioIsotype extends StatelessWidget {
  const FormioIsotype({super.key, this.size = 48});
  final double size;

  @override
  Widget build(BuildContext context) =>
      SvgPicture.asset('assets/brand/formio_isotipo.svg', width: size, height: size, excludeFromSemantics: true);
}

/// Botón principal con degradado metálico ("+ Registrar", "Ingresar", etc.).
class MetallicButton extends StatelessWidget {
  const MetallicButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: FormioColors.textPrimary),
          )
        else ...[
          if (icon != null) ...[Icon(icon, size: 20, color: FormioColors.textPrimary), const SizedBox(width: 8)],
          Text(
            label,
            style: const TextStyle(
              fontFamily: FormioFonts.display,
              fontWeight: FontWeight.w600,
              fontSize: 16,
              color: FormioColors.textPrimary,
            ),
          ),
        ],
      ],
    );

    return Opacity(
      opacity: enabled || loading ? 1 : 0.45,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: FormioGradients.metallic,
          borderRadius: BorderRadius.circular(FormioRadii.md),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(FormioRadii.md),
            splashColor: FormioColors.redDeep,
            onTap: enabled ? onPressed : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

/// Card estándar: fondo #121215, borde sutil, sin sombra.
class FormioCard extends StatelessWidget {
  const FormioCard({super.key, required this.child, this.padding, this.onTap, this.accent});
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  /// Color de pilar opcional para una franja a la izquierda.
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    Widget body = Padding(padding: padding ?? const EdgeInsets.all(FormioSpace.lg), child: child);
    if (accent != null) {
      body = IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [Container(width: 3, color: accent), Expanded(child: body)],
        ),
      );
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? body : InkWell(onTap: onTap, child: body),
    );
  }
}

/// Título de sección dentro de una pantalla.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: FormioSpace.xl, bottom: FormioSpace.md),
      child: Row(
        children: [
          Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium)),
          ?trailing,
        ],
      ),
    );
  }
}

/// Chip con el color de un pilar.
class PillarChip extends StatelessWidget {
  const PillarChip({super.key, required this.pillar, this.label});
  final Pillar pillar;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: pillar.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(FormioRadii.sm),
        border: Border.all(color: pillar.color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(pillar.icon, size: 14, color: pillar.color),
          const SizedBox(width: 6),
          Text(label ?? pillar.label,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: pillar.color)),
        ],
      ),
    );
  }
}

/// Número grande en JetBrains Mono con unidad.
class MonoValue extends StatelessWidget {
  const MonoValue(this.value, {super.key, this.unit, this.size = 28, this.color});
  final String value;
  final String? unit;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: value, style: FormioText.mono(size: size, weight: FontWeight.w700, color: color ?? FormioColors.textPrimary)),
        if (unit != null)
          TextSpan(
            text: ' $unit',
            style: FormioText.mono(size: size * 0.5, color: FormioColors.textSecondary),
          ),
      ]),
    );
  }
}

/// Estado vacío / error / cargando, unificado.
class AsyncStateView extends StatelessWidget {
  const AsyncStateView.loading({super.key})
      : message = null,
        onRetry = null,
        icon = null,
        _loading = true;
  const AsyncStateView.error({super.key, required this.message, this.onRetry})
      : icon = Symbols.cloud_off_rounded,
        _loading = false;
  const AsyncStateView.empty({super.key, required this.message, this.icon = Symbols.inbox_rounded})
      : onRetry = null,
        _loading = false;

  final String? message;
  final VoidCallback? onRetry;
  final IconData? icon;
  final bool _loading;

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(FormioSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: FormioColors.textDisabled),
            const SizedBox(height: FormioSpace.md),
            Text(message ?? '', textAlign: TextAlign.center, style: const TextStyle(color: FormioColors.textSecondary)),
            if (onRetry != null) ...[
              const SizedBox(height: FormioSpace.lg),
              OutlinedButton(onPressed: onRetry, child: const Text('Reintentar')),
            ],
          ],
        ),
      ),
    );
  }
}

/// Barra de progreso con el degradado metálico rojo (0–1).
class GradientProgressBar extends StatelessWidget {
  const GradientProgressBar({super.key, required this.value, this.height = 10});
  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: FormioColors.surface),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: v,
              child: const DecoratedBox(decoration: BoxDecoration(gradient: FormioGradients.metallicHorizontal)),
            ),
          ],
        ),
      ),
    );
  }
}
