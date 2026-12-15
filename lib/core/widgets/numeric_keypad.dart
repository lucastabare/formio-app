import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/formio_tokens.dart';

/// Texto numérico editado con el teclado propio (coma decimal es-AR).
class KeypadValue {
  const KeypadValue([this.text = '']);
  final String text;

  static const maxIntDigits = 3;
  static const maxDecimals = 2;

  factory KeypadValue.fromDouble(double? v, {int decimals = 1}) =>
      KeypadValue(v == null ? '' : v.toStringAsFixed(decimals).replaceAll('.', ','));

  double? get value => text.isEmpty || text == ',' ? null : double.tryParse(text.replaceAll(',', '.'));

  KeypadValue press(String key) {
    if (key == '⌫') return KeypadValue(text.isEmpty ? '' : text.substring(0, text.length - 1));
    if (key == ',') {
      if (text.contains(',')) return this;
      return KeypadValue(text.isEmpty ? '0,' : '$text,');
    }
    final parts = text.split(',');
    if (parts.length == 2) {
      if (parts[1].length >= maxDecimals) return this;
    } else {
      if (parts[0].length >= maxIntDigits) return this;
      if (parts[0] == '0') return KeypadValue(key); // sin ceros a la izquierda
    }
    return KeypadValue('$text$key');
  }
}

/// Teclado numérico grande para cargar peso/medidas/series con una mano.
class NumericKeypad extends StatelessWidget {
  const NumericKeypad({super.key, required this.onKey, this.allowDecimal = true});
  final ValueChanged<String> onKey;
  final bool allowDecimal;

  static const _keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', ',', '0', '⌫'];

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 3,
      mainAxisSpacing: FormioSpace.sm,
      crossAxisSpacing: FormioSpace.sm,
      childAspectRatio: 2.0,
      children: [
        for (final k in _keys)
          if (k == ',' && !allowDecimal)
            const SizedBox.shrink()
          else
            _Key(label: k, onTap: () {
              HapticFeedback.selectionClick();
              onKey(k);
            }),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: FormioColors.surface,
      borderRadius: BorderRadius.circular(FormioRadii.md),
      child: InkWell(
        key: Key('keypad.$label'),
        borderRadius: BorderRadius.circular(FormioRadii.md),
        onTap: onTap,
        child: Center(
          child: label == '⌫'
              ? const Icon(Symbols.backspace_rounded, color: FormioColors.textSecondary)
              : Text(label, style: FormioText.mono(size: 26, weight: FontWeight.w500)),
        ),
      ),
    );
  }
}
