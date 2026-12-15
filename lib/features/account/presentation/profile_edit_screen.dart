import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/widgets/formio_app_bar.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../domain/account.dart';
import 'account_providers.dart';

/// Edición de "Mis datos" (`PUT /api/perfil`).
class ProfileEditScreen extends ConsumerWidget {
  const ProfileEditScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(profileProvider);
    return Scaffold(
      appBar: const FormioAppBar(title: 'Mis datos'),
      body: p.when(
        loading: () => const AsyncStateView.loading(),
        error: (e, _) => AsyncStateView.error(message: '$e', onRetry: () => ref.invalidate(profileProvider)),
        data: (p) => ProfileForm(initial: p),
      ),
    );
  }
}

class ProfileForm extends ConsumerStatefulWidget {
  const ProfileForm({super.key, required this.initial});
  final Perfil initial;

  @override
  ConsumerState<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<ProfileForm> {
  final _form = GlobalKey<FormState>();
  late final _edad = TextEditingController(text: widget.initial.edad?.toString());
  late final _altura = TextEditingController(text: _num(widget.initial.alturaCm));
  late final _objetivo = TextEditingController(text: _num(widget.initial.pesoObjetivoKg));
  late Sexo? _sexo = widget.initial.sexo;
  late NivelActividad? _actividad = widget.initial.nivelActividad;
  late double _ritmo = widget.initial.ritmoObjetivoKgSemana ?? 0.5;
  late final Set<Dia> _dias = {...widget.initial.diasGym};
  late Dia? _cardio = widget.initial.diaCardio ?? Dia.sabado;
  late String _horaGym = widget.initial.horaGym ?? '19:00';
  late String _horaPeso = widget.initial.horaLimitePeso ?? '10:00';
  late bool _tieneCinta = widget.initial.tieneCinta;
  late final Set<Dia> _diasDaily = {...widget.initial.diasDaily};
  late String _horaDaily = widget.initial.horaDaily;
  bool _saving = false;
  String? _error;

  static String? _num(double? v) =>
      v == null ? null : (v == v.roundToDouble() ? v.toInt().toString() : v.toString().replaceAll('.', ','));
  static double? _parse(String s) => double.tryParse(s.trim().replaceAll(',', '.'));

  @override
  void dispose() {
    _edad.dispose();
    _altura.dispose();
    _objetivo.dispose();
    super.dispose();
  }

  Future<void> _pickTime(String current, ValueChanged<String> onPicked) async {
    final parts = current.split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.tryParse(parts[0]) ?? 0, minute: int.tryParse(parts.elementAtOrNull(1) ?? '') ?? 0),
    );
    if (t != null) {
      onPicked('${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_sexo == null || _actividad == null) {
      setState(() => _error = 'Elegí sexo y nivel de actividad.');
      return;
    }
    final p = Perfil(
      edad: int.parse(_edad.text.trim()),
      sexo: _sexo,
      alturaCm: _parse(_altura.text),
      nivelActividad: _actividad,
      pesoObjetivoKg: _parse(_objetivo.text),
      ritmoObjetivoKgSemana: _ritmo,
      diasGym: Dia.values.where(_dias.contains).toList(),
      horaGym: _horaGym,
      diaCardio: _cardio,
      horaLimitePeso: _horaPeso,
      tieneCinta: _tieneCinta,
      diasDaily: Dia.values.where(_diasDaily.contains).toList(),
      horaDaily: _horaDaily,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(accountActionsProvider).saveProfile(p);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _range(String? v, num min, num max, String what) {
    final n = _parse(v ?? '');
    if (n == null) return 'Ingresá $what';
    if (n < min || n > max) return 'Entre $min y $max';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final numeric = [FilteringTextInputFormatter.allow(RegExp(r'[0-9,]'))];
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(FormioSpace.lg),
        children: [
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  key: const Key('profile.edad'),
                  controller: _edad,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: FormioText.mono(size: 16),
                  decoration: const InputDecoration(labelText: 'Edad', suffixText: 'años'),
                  validator: (v) => _range(v, 14, 100, 'la edad'),
                ),
              ),
              const SizedBox(width: FormioSpace.md),
              Expanded(
                child: TextFormField(
                  key: const Key('profile.altura'),
                  controller: _altura,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: numeric,
                  style: FormioText.mono(size: 16),
                  decoration: const InputDecoration(labelText: 'Altura', suffixText: 'cm'),
                  validator: (v) => _range(v, 120, 230, 'la altura'),
                ),
              ),
            ],
          ),
          const SizedBox(height: FormioSpace.lg),
          const Text('Sexo', style: TextStyle(color: FormioColors.textSecondary)),
          const SizedBox(height: FormioSpace.sm),
          SegmentedButton<Sexo>(
            emptySelectionAllowed: true,
            showSelectedIcon: false,
            segments: [for (final s in Sexo.values) ButtonSegment(value: s, label: Text(s.label))],
            selected: {?_sexo},
            onSelectionChanged: (s) => setState(() => _sexo = s.firstOrNull),
          ),
          const SizedBox(height: FormioSpace.lg),
          DropdownButtonFormField<NivelActividad>(
            initialValue: _actividad,
            isExpanded: true,
            dropdownColor: FormioColors.surface,
            decoration: const InputDecoration(labelText: 'Nivel de actividad'),
            items: [
              for (final n in NivelActividad.values)
                DropdownMenuItem(value: n, child: Text('${n.label} · ${n.detalle}', overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => _actividad = v),
          ),
          const SectionTitle('Objetivo'),
          TextFormField(
            key: const Key('profile.objetivo'),
            controller: _objetivo,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: numeric,
            style: FormioText.mono(size: 16),
            decoration: const InputDecoration(labelText: 'Peso objetivo', suffixText: 'kg'),
            validator: (v) => _range(v, 35, 250, 'el peso objetivo'),
          ),
          const SizedBox(height: FormioSpace.md),
          Row(
            children: [
              const Text('Ritmo', style: TextStyle(color: FormioColors.textSecondary)),
              Expanded(
                child: Slider(
                  value: _ritmo.clamp(0.1, 1.0),
                  min: 0.1,
                  max: 1.0,
                  divisions: 9,
                  onChanged: (v) => setState(() => _ritmo = (v * 10).roundToDouble() / 10),
                ),
              ),
              Text('${_ritmo.toStringAsFixed(1).replaceAll('.', ',')} kg/sem', style: FormioText.mono(size: 13)),
            ],
          ),
          const SectionTitle('Gym'),
          Wrap(
            spacing: FormioSpace.xs,
            children: [
              for (final d in Dia.values)
                FilterChip(
                  label: Text(d.corto),
                  selected: _dias.contains(d),
                  selectedColor: FormioColors.training.withValues(alpha: 0.2),
                  onSelected: (on) => setState(() => on ? _dias.add(d) : _dias.remove(d)),
                ),
            ],
          ),
          const SizedBox(height: FormioSpace.md),
          Row(
            children: [
              Expanded(
                child: _TimeField(label: 'Hora de gym', value: _horaGym, onTap: () => _pickTime(_horaGym, (v) => setState(() => _horaGym = v))),
              ),
              const SizedBox(width: FormioSpace.md),
              Expanded(
                child: DropdownButtonFormField<Dia>(
                  initialValue: _cardio,
                  isExpanded: true,
                  dropdownColor: FormioColors.surface,
                  decoration: const InputDecoration(labelText: 'Día de cardio'),
                  items: [for (final d in Dia.values) DropdownMenuItem(value: d, child: Text(d.label))],
                  onChanged: (v) => setState(() => _cardio = v),
                ),
              ),
            ],
          ),
          const SectionTitle('Recordatorio de peso'),
          _TimeField(
            label: 'Hora límite para pesarte',
            value: _horaPeso,
            onTap: () => _pickTime(_horaPeso, (v) => setState(() => _horaPeso = v)),
          ),
          const SectionTitle('Cinta en la daily'),
          SwitchListTile(
            key: const Key('profile.tieneCinta'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Tengo cinta en casa'),
            subtitle: const Text('Aviso 5 min antes de la daily con el objetivo del día',
                style: TextStyle(color: FormioColors.textSecondary, fontSize: 12)),
            value: _tieneCinta,
            onChanged: (v) => setState(() => _tieneCinta = v),
          ),
          if (_tieneCinta) ...[
            Wrap(
              spacing: FormioSpace.xs,
              children: [
                for (final d in Dia.values)
                  FilterChip(
                    key: Key('profile.daily.${d.name}'),
                    label: Text(d.corto),
                    selected: _diasDaily.contains(d),
                    selectedColor: FormioColors.treadmill.withValues(alpha: 0.2),
                    onSelected: (on) => setState(() => on ? _diasDaily.add(d) : _diasDaily.remove(d)),
                  ),
              ],
            ),
            const SizedBox(height: FormioSpace.md),
            _TimeField(
              label: 'Hora de la daily',
              value: _horaDaily,
              onTap: () => _pickTime(_horaDaily, (v) => setState(() => _horaDaily = v)),
            ),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: FormioSpace.md),
              child: Text(_error!, style: const TextStyle(color: FormioColors.redHighlight)),
            ),
          const SizedBox(height: FormioSpace.xl),
          MetallicButton(key: const Key('profile.save'), label: 'Guardar', loading: _saving, onPressed: _save),
          const SizedBox(height: FormioSpace.xl),
        ],
      ),
    );
  }
}

class _TimeField extends StatelessWidget {
  const _TimeField({required this.label, required this.value, required this.onTap});
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(FormioRadii.md),
        child: InputDecorator(
          decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Symbols.schedule_rounded, size: 18)),
          child: Text(value, style: FormioText.mono(size: 16)),
        ),
      );
}
