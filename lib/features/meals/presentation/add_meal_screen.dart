import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/json.dart';
import '../../../core/widgets/formio_app_bar.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../domain/meals.dart';
import 'meals_providers.dart';

enum _Source { catalogo, texto }

/// Alta de comida: buscar en el catálogo o escribir texto libre → la IA
/// estima → revisar y editar → guardar. Con [comidaId] agrega ítems a una
/// comida existente.
class AddMealScreen extends ConsumerStatefulWidget {
  const AddMealScreen({
    super.key,
    required this.fecha,
    this.comidaId,
    this.tipo,
    this.initialItems = const [],
    this.initialText,
  });

  final DateTime fecha;
  final String? comidaId;
  final TipoComida? tipo;
  final List<ItemDraft> initialItems;
  final String? initialText;

  @override
  ConsumerState<AddMealScreen> createState() => _AddMealScreenState();
}

class _AddMealScreenState extends ConsumerState<AddMealScreen> {
  late TipoComida _tipo = widget.tipo ?? TipoComida.forHour(DateTime.now().hour);
  late TimeOfDay _hora = TimeOfDay.now();
  late _Source _source = widget.initialText != null ? _Source.texto : _Source.catalogo;
  late final List<ItemDraft> _items = [...widget.initialItems];
  final _search = TextEditingController();
  late final _text = TextEditingController(text: widget.initialText);
  String _query = '';
  bool _estimating = false;
  bool _saving = false;
  String? _estimateInfo;

  bool get _isNew => widget.comidaId == null;

  @override
  void dispose() {
    _search.dispose();
    _text.dispose();
    super.dispose();
  }

  void _snack(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 2)));

  Future<void> _estimate() async {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _estimating = true;
      _estimateInfo = null;
    });
    try {
      final e = await ref.read(mealsActionsProvider).estimate(t);
      setState(() {
        _items.addAll(e.items);
        _estimateInfo = e.items.isEmpty
            ? 'No reconocimos alimentos en el texto. Probá con otras palabras o agregalos a mano.'
            : e.origen == 'ia'
                ? 'Estimado con IA: revisá cantidades antes de guardar.'
                : 'La IA no está disponible: estimado con el catálogo.';
      });
    } on ApiException catch (e) {
      setState(() => _estimateInfo = e.userMessage);
    } finally {
      if (mounted) setState(() => _estimating = false);
    }
  }

  Future<void> _editItem(int? index) async {
    final res = await showModalBottomSheet<ItemDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ItemEditSheet(initial: index == null ? null : _items[index]),
    );
    if (res == null) return;
    setState(() => index == null ? _items.add(res) : _items[index] = res);
  }

  Future<void> _save() async {
    if (_items.isEmpty) return;
    setState(() => _saving = true);
    final actions = ref.read(mealsActionsProvider);
    try {
      if (_isNew) {
        final hh = _hora.hour.toString().padLeft(2, '0');
        final mm = _hora.minute.toString().padLeft(2, '0');
        await actions.create(fecha: widget.fecha, tipo: _tipo, hora: '$hh:$mm', items: _items);
      } else {
        await actions.addItems(widget.comidaId!, widget.fecha, _items);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      _snack(e.userMessage);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalKcal = _items.fold<double>(0, (a, i) => a + (i.kcal ?? 0));
    final totalProt = _items.fold<double>(0, (a, i) => a + (i.proteinaG ?? 0));
    final isToday = dateOnly(widget.fecha) == dateOnly(DateTime.now());

    return Scaffold(
      appBar: FormioAppBar(title: _isNew ? 'Nueva comida' : 'Agregar a ${_tipo.label.toLowerCase()}'),
      body: ListView(
        padding: const EdgeInsets.all(FormioSpace.lg),
        children: [
          if (!isToday)
            Padding(
              padding: const EdgeInsets.only(bottom: FormioSpace.md),
              child: Text(Fmt.weekdayDayMonth(widget.fecha), style: const TextStyle(color: FormioColors.meals)),
            ),
          if (_isNew) ...[
            Wrap(
              spacing: FormioSpace.sm,
              runSpacing: FormioSpace.sm,
              children: [
                for (final t in TipoComida.values)
                  ChoiceChip(
                    label: Text(t.label),
                    selected: _tipo == t,
                    selectedColor: FormioColors.meals.withValues(alpha: 0.2),
                    onSelected: (_) => setState(() => _tipo = t),
                  ),
                ActionChip(
                  avatar: const Icon(Symbols.schedule_rounded, size: 16),
                  label: Text(_hora.format(context)),
                  onPressed: () async {
                    final t = await showTimePicker(context: context, initialTime: _hora);
                    if (t != null) setState(() => _hora = t);
                  },
                ),
              ],
            ),
            const SizedBox(height: FormioSpace.lg),
          ],
          SegmentedButton<_Source>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: _Source.catalogo, icon: Icon(Symbols.search_rounded, size: 18), label: Text('Catálogo')),
              ButtonSegment(value: _Source.texto, icon: Icon(Symbols.auto_awesome_rounded, size: 18), label: Text('Texto libre')),
            ],
            selected: {_source},
            onSelectionChanged: (s) => setState(() => _source = s.first),
          ),
          const SizedBox(height: FormioSpace.md),
          if (_source == _Source.catalogo) _catalog() else _freeText(),
          SectionTitle(
            'Para guardar',
            trailing: TextButton.icon(
              onPressed: () => _editItem(null),
              icon: const Icon(Symbols.add_rounded, size: 18),
              label: const Text('Manual'),
            ),
          ),
          if (_items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: FormioSpace.lg),
              child: Text('Agregá alimentos del catálogo o estimá un texto.',
                  textAlign: TextAlign.center, style: TextStyle(color: FormioColors.textSecondary)),
            )
          else
            FormioCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < _items.length; i++) ...[
                    if (i > 0) const Divider(),
                    ListTile(
                      key: Key('draft.$i'),
                      onTap: () => _editItem(i),
                      title: Text(_items[i].descripcion),
                      subtitle: Text(
                        '${Fmt.integer(_items[i].gramos)} g · P ${Fmt.dec(_items[i].proteinaG)} g',
                        style: FormioText.mono(size: 11, color: FormioColors.textSecondary),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${Fmt.integer(_items[i].kcal)} kcal', style: FormioText.mono(size: 13)),
                          IconButton(
                            icon: const Icon(Symbols.close_rounded, size: 18, color: FormioColors.textDisabled),
                            onPressed: () => setState(() => _items.removeAt(i)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 120),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(FormioSpace.lg, FormioSpace.md, FormioSpace.lg, FormioSpace.md),
          decoration: const BoxDecoration(
            color: FormioColors.card,
            border: Border(top: BorderSide(color: FormioColors.border)),
          ),
          child: Row(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${Fmt.integer(totalKcal)} kcal',
                      style: FormioText.mono(size: 18, weight: FontWeight.w700, color: FormioColors.meals)),
                  Text('${Fmt.integer(totalProt)} g proteína',
                      style: FormioText.mono(size: 11, color: FormioColors.textSecondary)),
                ],
              ),
              const SizedBox(width: FormioSpace.lg),
              Expanded(
                child: MetallicButton(
                  key: const Key('meal.save'),
                  label: 'Guardar',
                  loading: _saving,
                  onPressed: _items.isEmpty ? null : _save,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _catalog() {
    final results = ref.watch(foodSearchProvider(_query));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('meal.search'),
          controller: _search,
          decoration: const InputDecoration(hintText: 'Buscar alimento (ej. huevo, arroz)', prefixIcon: Icon(Symbols.search_rounded)),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: FormioSpace.sm),
        results.when(
          loading: () => const Padding(padding: EdgeInsets.all(FormioSpace.lg), child: AsyncStateView.loading()),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(FormioSpace.md),
            child: Text('$e', style: const TextStyle(color: FormioColors.redHighlight)),
          ),
          data: (list) => list.isEmpty
              ? (_query.trim().length >= 2
                  ? Padding(
                      padding: const EdgeInsets.all(FormioSpace.md),
                      child: Text('Sin resultados para "$_query". Probá con texto libre.',
                          style: const TextStyle(color: FormioColors.textSecondary)),
                    )
                  : const SizedBox.shrink())
              : FormioCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final a in list)
                        ListTile(
                          dense: true,
                          title: Text(a.nombre),
                          subtitle: Text(
                            '${Fmt.integer(a.kcalPor100g)} kcal/100 g'
                            '${a.gramosPorUnidad != null ? ' · ${a.nombreUnidad ?? 'unidad'} ${Fmt.integer(a.gramosPorUnidad)} g' : ''}',
                            style: FormioText.mono(size: 11, color: FormioColors.textSecondary),
                          ),
                          trailing: const Icon(Symbols.add_circle_rounded, color: FormioColors.meals),
                          onTap: () {
                            setState(() => _items.add(a.toDraft()));
                            _snack('${a.nombre} agregado');
                          },
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Widget _freeText() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('meal.text'),
          controller: _text,
          minLines: 3,
          maxLines: 6,
          maxLength: 1000,
          decoration: const InputDecoration(hintText: 'Ej: 2 huevos revueltos, una tostada con queso y un café con leche'),
        ),
        OutlinedButton.icon(
          key: const Key('meal.estimate'),
          onPressed: _estimating ? null : _estimate,
          icon: _estimating
              ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Symbols.auto_awesome_rounded, color: FormioColors.meals),
          label: Text(_estimating ? 'Estimando…' : 'Estimar'),
        ),
        if (_estimateInfo != null)
          Padding(
            padding: const EdgeInsets.only(top: FormioSpace.sm),
            child: Text(_estimateInfo!, style: const TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
          ),
      ],
    );
  }
}

/// Edición de un ítem antes de guardarlo. Si solo cambian los gramos, kcal y
/// macros se escalan en proporción.
class ItemEditSheet extends StatefulWidget {
  const ItemEditSheet({super.key, this.initial});
  final ItemDraft? initial;

  @override
  State<ItemEditSheet> createState() => _ItemEditSheetState();
}

class _ItemEditSheetState extends State<ItemEditSheet> {
  late final ItemDraft? _i = widget.initial;
  late final _desc = TextEditingController(text: _i?.descripcion);
  late final _g = TextEditingController(text: _fmt(_i?.gramos ?? 100));
  late final _kcal = TextEditingController(text: _fmt(_i?.kcal));
  late final _p = TextEditingController(text: _fmt(_i?.proteinaG));
  late final _c = TextEditingController(text: _fmt(_i?.carbohidratosG));
  late final _f = TextEditingController(text: _fmt(_i?.grasaG));
  late final _macrosOriginal = [_kcal.text, _p.text, _c.text, _f.text];
  String? _error;

  static String _fmt(double? v) => v == null ? '' : Fmt.dec(v).replaceAll('.', '');
  static double? _parse(String s) => double.tryParse(s.trim().replaceAll('.', '').replaceAll(',', '.'));

  @override
  void dispose() {
    for (final c in [_desc, _g, _kcal, _p, _c, _f]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final g = _parse(_g.text);
    final desc = _desc.text.trim();
    if (desc.isEmpty) return setState(() => _error = 'Poné una descripción.');
    if (g == null || g < 1 || g > 3000) return setState(() => _error = 'Los gramos van de 1 a 3000.');
    final macrosEdited = [_kcal.text, _p.text, _c.text, _f.text].join() != _macrosOriginal.join();
    ItemDraft out;
    if (_i != null && !macrosEdited && g != _i.gramos) {
      out = _i.withGrams(g).copyWith(descripcion: desc);
    } else {
      final kcal = _parse(_kcal.text);
      if (kcal == null || kcal < 0) return setState(() => _error = 'Indicá las kcal.');
      out = ItemDraft(
        alimentoId: _i?.alimentoId,
        descripcion: desc,
        gramos: g,
        kcal: kcal,
        proteinaG: _parse(_p.text) ?? 0,
        carbohidratosG: _parse(_c.text) ?? 0,
        grasaG: _parse(_f.text) ?? 0,
        // Si se tocaron los nutrientes a mano, ya no es la estimación original.
        origen: macrosEdited || _i == null ? OrigenItem.manual : _i.origen,
      );
    }
    Navigator.pop(context, out);
  }

  Widget _num(TextEditingController c, String label, String suffix, {Key? key}) => TextField(
        key: key,
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9,]'))],
        style: FormioText.mono(size: 16),
        decoration: InputDecoration(labelText: label, suffixText: suffix),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          FormioSpace.lg, 0, FormioSpace.lg, MediaQuery.viewInsetsOf(context).bottom + FormioSpace.lg),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_i == null ? 'Ítem manual' : 'Editar ítem', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: FormioSpace.md),
            TextField(
              key: const Key('item.desc'),
              controller: _desc,
              decoration: const InputDecoration(labelText: 'Descripción'),
            ),
            const SizedBox(height: FormioSpace.md),
            Row(children: [
              Expanded(child: _num(_g, 'Gramos', 'g', key: const Key('item.grams'))),
              const SizedBox(width: FormioSpace.md),
              Expanded(child: _num(_kcal, 'Kcal', 'kcal', key: const Key('item.kcal'))),
            ]),
            const SizedBox(height: FormioSpace.md),
            Row(children: [
              Expanded(child: _num(_p, 'Proteína', 'g')),
              const SizedBox(width: FormioSpace.sm),
              Expanded(child: _num(_c, 'Carbos', 'g')),
              const SizedBox(width: FormioSpace.sm),
              Expanded(child: _num(_f, 'Grasas', 'g')),
            ]),
            if (_i != null)
              const Padding(
                padding: EdgeInsets.only(top: FormioSpace.sm),
                child: Text('Si solo cambiás los gramos, kcal y macros se ajustan solos.',
                    style: TextStyle(fontSize: 11, color: FormioColors.textDisabled)),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: FormioSpace.sm),
                child: Text(_error!, style: const TextStyle(color: FormioColors.redHighlight)),
              ),
            const SizedBox(height: FormioSpace.lg),
            FilledButton(key: const Key('item.ok'), onPressed: _submit, child: const Text('Listo')),
          ],
        ),
      ),
    );
  }
}
