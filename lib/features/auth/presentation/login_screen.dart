import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/formio_symbols.dart';

import '../../../core/config/env.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../domain/auth_repository.dart';
import 'session_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(sessionControllerProvider.notifier).login(_email.text.trim(), _password.text);
    } on AuthFailure catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'No pudimos conectar con el servidor.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final notice = ref.watch(sessionNoticeProvider);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(FormioSpace.xl),
            child: Form(
              key: _form,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: FormioLogo(size: 48)),
                  const SizedBox(height: FormioSpace.sm),
                  Text(
                    'Entrenamiento, peso y comidas.',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(color: FormioColors.textSecondary),
                  ),
                  const SizedBox(height: FormioSpace.xxl),
                  if (notice != null && _error == null) ...[
                    FormioCard(
                      key: const Key('login.notice'),
                      accent: FormioColors.red,
                      child: Text(notice, style: const TextStyle(color: FormioColors.textPrimary)),
                    ),
                    const SizedBox(height: FormioSpace.lg),
                  ],
                  TextFormField(
                    key: const Key('login.email'),
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Sym.alternateEmail)),
                    validator: (v) {
                      final s = v?.trim() ?? '';
                      if (s.isEmpty) return 'Ingresá tu email';
                      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) return 'Email inválido';
                      return null;
                    },
                  ),
                  const SizedBox(height: FormioSpace.md),
                  TextFormField(
                    key: const Key('login.password'),
                    controller: _password,
                    obscureText: _obscure,
                    autofillHints: const [AutofillHints.password],
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      prefixIcon: const Icon(Sym.lock),
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(_obscure ? Sym.visibility : Sym.visibilityOff),
                      ),
                    ),
                    validator: (v) => (v == null || v.isEmpty) ? 'Ingresá tu contraseña' : null,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: FormioSpace.md),
                    Text(_error!, style: const TextStyle(color: FormioColors.redHighlight)),
                  ],
                  if (!Env.isConfigured) ...[
                    const SizedBox(height: FormioSpace.md),
                    const Text(
                      'Build sin API_URL / FORMIO_API_KEY (--dart-define).',
                      style: TextStyle(color: FormioColors.meals, fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: FormioSpace.xl),
                  MetallicButton(
                    key: const Key('login.submit'),
                    label: 'Ingresar',
                    loading: _loading,
                    onPressed: _submit,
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
