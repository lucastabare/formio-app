import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/formio_symbols.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../domain/auth_repository.dart';
import '../domain/password_rules.dart';
import 'session_controller.dart';

/// Cambio de contraseña obligatorio: la primera vez (contraseña temporal) o
/// después de que un profe o admin la reseteó. No se puede salir de acá salvo
/// cerrando la sesión.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  String? _error;
  Map<String, String> _fieldErrors = const {};

  @override
  void initState() {
    super.initState();
    _next.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _fieldErrors = const {});
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(sessionControllerProvider.notifier).changePassword(_current.text, _next.text);
    } on AuthFailure catch (e) {
      setState(() {
        _error = e.message;
        _fieldErrors = e.fields;
      });
      _form.currentState!.validate();
    } catch (_) {
      setState(() => _error = 'No pudimos conectar con el servidor.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Sym.lock),
        suffixIcon: IconButton(
          tooltip: _obscure ? 'Mostrar contraseña' : 'Ocultar contraseña',
          onPressed: () => setState(() => _obscure = !_obscure),
          icon: Icon(_obscure ? Sym.visibility : Sym.visibilityOff),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(FormioSpace.xl),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: FormioLogo(size: 40)),
                  const SizedBox(height: FormioSpace.xl),
                  Text('Elegí tu contraseña', style: text.titleLarge, textAlign: TextAlign.center),
                  const SizedBox(height: FormioSpace.sm),
                  Text(
                    'Entraste con una contraseña temporal. Cambiala para seguir.',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(color: FormioColors.textSecondary),
                  ),
                  const SizedBox(height: FormioSpace.xl),
                  TextFormField(
                    key: const Key('password.current'),
                    controller: _current,
                    obscureText: _obscure,
                    autofillHints: const [AutofillHints.password],
                    textInputAction: TextInputAction.next,
                    decoration: _decoration('Contraseña actual o temporal'),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Ingresá tu contraseña actual';
                      return _fieldErrors['passwordActual'];
                    },
                  ),
                  const SizedBox(height: FormioSpace.md),
                  TextFormField(
                    key: const Key('password.next'),
                    controller: _next,
                    obscureText: _obscure,
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.next,
                    decoration: _decoration('Contraseña nueva'),
                    validator: (v) {
                      final value = v ?? '';
                      final problem = passwordProblem(value);
                      if (problem != null) return 'Tiene que tener: ${problem.toLowerCase()}';
                      if (value == _current.text) return 'Tiene que ser distinta de la actual';
                      return _fieldErrors['passwordNueva'];
                    },
                  ),
                  const SizedBox(height: FormioSpace.md),
                  _Rules(value: _next.text),
                  const SizedBox(height: FormioSpace.md),
                  TextFormField(
                    key: const Key('password.confirm'),
                    controller: _confirm,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: _decoration('Repetí la contraseña nueva'),
                    validator: (v) => v != _next.text ? 'Las contraseñas no coinciden' : null,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: FormioSpace.md),
                    Text(_error!, key: const Key('password.error'), style: const TextStyle(color: FormioColors.redHighlight)),
                  ],
                  const SizedBox(height: FormioSpace.xl),
                  MetallicButton(
                    key: const Key('password.submit'),
                    label: 'Guardar contraseña',
                    loading: _loading,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: FormioSpace.sm),
                  TextButton.icon(
                    key: const Key('password.logout'),
                    onPressed: _loading ? null : () => ref.read(sessionControllerProvider.notifier).logout(),
                    icon: const Icon(Sym.logout, size: 18),
                    label: const Text('Salir'),
                    style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48), foregroundColor: FormioColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Rules extends StatelessWidget {
  const _Rules({required this.value});
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final r in passwordRules)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Semantics(
              label: '${r.text}: ${r.check(value) ? 'cumplido' : 'pendiente'}',
              excludeSemantics: true,
              child: Row(
                children: [
                  Icon(
                    r.check(value) ? SymFilled.checkCircle : Sym.checkCircle,
                    size: 18,
                    color: r.check(value) ? FormioColors.success : FormioColors.textDisabled,
                  ),
                  const SizedBox(width: FormioSpace.sm),
                  Expanded(
                    child: Text(
                      r.text,
                      style: TextStyle(fontSize: 13, color: r.check(value) ? FormioColors.textPrimary : FormioColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
