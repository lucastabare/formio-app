import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../domain/account.dart';
import 'account_providers.dart';

Future<void> showInitialWeightSheet(BuildContext context, Calculados c) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: InitialWeightSheet(c),
      ),
    );

/// Peso de partida (`PUT /api/perfil/peso-inicial`): un valor y fecha propios
/// o volver a tomar el primer pesaje.
class InitialWeightSheet extends ConsumerStatefulWidget {
  const InitialWeightSheet(this.c, {super.key});
  final Calculados c;

  @override
  ConsumerState<InitialWeightSheet> createState() => _InitialWeightSheetState();
}

class _InitialWeightSheetState extends ConsumerState<InitialWeightSheet> {
  late final _kg = TextEditingController(text: widget.c.pesoInicialKg == null ? '' : Fmt.kgPrecise(widget.c.pesoInicialKg));
  late DateTime? _fecha = widget.c.fechaPesoInicial;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _kg.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _fecha ?? now,
      firstDate: DateTime(now.year - 10),
      lastDate: now,
    );
    if (d != null) setState(() => _fecha = d);
  }

  Future<void> _save({bool useFirstWeighing = false}) async {
    double? kg;
    if (!useFirstWeighing) {
      kg = double.tryParse(_kg.text.trim().replaceAll(',', '.'));
      if (kg == null || kg < 30 || kg > 300) return setState(() => _error = 'El peso debe estar entre 30 y 300 kg.');
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(accountActionsProvider).setInitialWeight(pesoKg: kg, fecha: useFirstWeighing ? null : _fecha);
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(FormioSpace.lg, 0, FormioSpace.lg, FormioSpace.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Peso inicial', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            widget.c.pesoInicialManual
                ? 'Cargado a mano. Los kg bajados y el % se calculan desde acá.'
                : 'Hoy se toma del primer pesaje. Si empezaste antes de usar Formio, cargá tu peso de partida.',
            style: const TextStyle(color: FormioColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: FormioSpace.lg),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('initialWeight.kg'),
                  controller: _kg,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]'))],
                  style: FormioText.mono(size: 22, weight: FontWeight.w700, color: FormioColors.weight),
                  decoration: const InputDecoration(labelText: 'Peso', suffixText: 'kg'),
                ),
              ),
              const SizedBox(width: FormioSpace.md),
              Expanded(
                child: OutlinedButton(
                  key: const Key('initialWeight.date'),
                  onPressed: _pickDate,
                  child: Text(_fecha == null ? 'Fecha' : Fmt.dateShort(_fecha!)),
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: FormioSpace.sm),
            Text(_error!, style: const TextStyle(color: FormioColors.redHighlight)),
          ],
          const SizedBox(height: FormioSpace.lg),
          MetallicButton(
            key: const Key('initialWeight.save'),
            label: 'Guardar',
            loading: _saving,
            onPressed: _saving ? null : () => _save(),
          ),
          if (widget.c.pesoInicialManual)
            TextButton(
              key: const Key('initialWeight.reset'),
              onPressed: _saving ? null : () => _save(useFirstWeighing: true),
              child: const Text('Usar el primer pesaje'),
            ),
        ],
      ),
    );
  }
}
