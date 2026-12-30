/// Reglas de la contraseña nueva, las mismas que la API y la web: mínimo 8
/// caracteres, al menos una letra y un número.
class PasswordRule {
  const PasswordRule(this.text, this.check);
  final String text;
  final bool Function(String value) check;
}

final passwordRules = <PasswordRule>[
  PasswordRule('Al menos 8 caracteres', (v) => v.length >= 8),
  PasswordRule('Al menos una letra', (v) => RegExp(r'[A-Za-zÁÉÍÓÚÜÑáéíóúüñ]').hasMatch(v)),
  PasswordRule('Al menos un número', (v) => RegExp(r'\d').hasMatch(v)),
];

/// null si cumple todas; si no, el texto de la primera que falla.
String? passwordProblem(String value) {
  for (final r in passwordRules) {
    if (!r.check(value)) return r.text;
  }
  return null;
}
