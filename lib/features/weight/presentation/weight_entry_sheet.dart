import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../domain/weight.dart';
import 'weight_providers.dart';

/// Abre la carga rápida de peso. Con [editing] edita un pesaje del historial.
Future<bool?> showWeightEntrySheet(BuildContext context, {double? lastKg, Pesaje? editing}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => WeightEntrySheet(lastKg: lastKg, editing: editing),
  );
}

class WeightEntrySheet extends ConsumerStatefulWidget {
  const WeightEntrySheet({super.key, this.lastKg, this.editing});
  final double? lastKg;
  final Pesaje? editing;

  @override
  ConsumerState<WeightEntrySheet> createState() => _WeightEntrySheetState();
}

class _WeightEntrySheetState extends ConsumerState<WeightEntrySheet> {
  late KeypadValue _input;
  DateTime? _fechaHora; // null = ahora
  String? _nota;
  bool _saving = false;
  String? _error;
  bool _touched = false;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _input = KeypadValue.fromDouble(e?.pesoKg ?? widget.lastKg);
    _fechaHora = e?.fechaHora;
    _nota = e?.nota;
  }

  void _onKey(String k) {
    setState(() {
      // El primer toque reemplaza el valor sugerido (último peso).
      if (!_touched && k != '⌫' && widget.editing == null) _input = const KeypadValue();
      _touched = true;
      _input = _input.press(k);
      _error = null;
    });
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final base = _fechaHora ?? now;
    final date = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: now.subtract(const Duration(days: 365 * 3)),
      lastDate: now,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(base));
    if (time == null) return;
    var picked = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (picked.isAfter(now)) picked = now; // la API rechaza fechas futuras
    setState(() => _fechaHora = picked);
  }

  Future<void> _editNote() async {
    final ctrl = TextEditingController(text: _nota);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nota'),
        content: TextField(controller: ctrl, autofocus: true, maxLength: 200),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Listo')),
        ],
      ),
    );
    if (res != null) setState(() => _nota = res.isEmpty ? null : res);
  }

  Future<void> _save() async {
    final kg = _input.value;
    if (kg == null || kg < 30 || kg > 300) {
      setState(() => _error = 'El peso debe estar entre 30 y 300 kg.');
      return;
    }
    setState(() => _saving = true);
    try {
      final actions = ref.read(weightActionsProvider);
      if (widget.editing != null) {
        await actions.edit(widget.editing!, kg, fechaHora: _fechaHora, nota: _nota);
      } else {
        await actions.add(kg, fechaHora: _fechaHora, nota: _nota);
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kg = _input.value;
    final delta = (kg != null && widget.lastKg != null && widget.editing == null) ? kg - widget.lastKg! : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(FormioSpace.lg, 0, FormioSpace.lg, FormioSpace.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const PillarChip(pillar: Pillar.weight, label: 'Peso'),
              const Spacer(),
              Text(widget.editing == null ? 'Cargar peso' : 'Editar peso', style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: FormioSpace.lg),
          Center(
            child: Text.rich(
              key: const Key('weight.display'),
              TextSpan(children: [
                TextSpan(
                  text: _input.text.isEmpty ? '0' : _input.text,
                  style: FormioText.mono(
                    size: 64,
                    weight: FontWeight.w700,
                    color: _input.text.isEmpty ? FormioColors.textDisabled : FormioColors.weight,
                  ),
                ),
                TextSpan(text: ' kg', style: FormioText.mono(size: 22, color: FormioColors.textSecondary)),
              ]),
            ),
          ),
          SizedBox(
            height: 22,
            child: Center(
              child: delta == null
                  ? null
                  : Text(
                      '${Fmt.delta(delta)} kg vs último',
                      style: FormioText.mono(
                        size: 13,
                        color: delta <= 0 ? FormioColors.success : FormioColors.redHighlight,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: FormioSpace.sm),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: FormioSpace.sm,
            children: [
              ActionChip(
                avatar: const Icon(Symbols.schedule_rounded, size: 16),
                label: Text(_fechaHora == null ? 'Ahora' : Fmt.dateTime(_fechaHora!)),
                onPressed: _pickDateTime,
              ),
              ActionChip(
                avatar: const Icon(Symbols.edit_note_rounded, size: 16),
                label: Text(_nota == null ? 'Nota' : (_nota!.length > 18 ? '${_nota!.substring(0, 18)}…' : _nota!)),
                onPressed: _editNote,
              ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: FormioSpace.sm),
              child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: FormioColors.redHighlight)),
            ),
          const SizedBox(height: FormioSpace.md),
          NumericKeypad(onKey: _onKey),
          const SizedBox(height: FormioSpace.md),
          MetallicButton(
            key: const Key('weight.save'),
            label: 'Guardar',
            loading: _saving,
            onPressed: kg == null ? null : _save,
          ),
        ],
      ),
    );
  }
}
