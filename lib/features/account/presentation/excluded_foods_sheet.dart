import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../domain/account.dart';
import 'account_providers.dart';

Future<void> showExcludedFoodsSheet(BuildContext context, List<AlimentoNoConsumido> current) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ExcludedFoodsSheet(initial: current),
    );

/// Editor de "alimentos que no como": nombre y excepciones separadas por coma.
/// Guarda reemplazando la lista completa (PUT).
class ExcludedFoodsSheet extends ConsumerStatefulWidget {
  const ExcludedFoodsSheet({super.key, required this.initial});
  final List<AlimentoNoConsumido> initial;

  @override
  ConsumerState<ExcludedFoodsSheet> createState() => _ExcludedFoodsSheetState();
}

class _ExcludedFoodsSheetState extends ConsumerState<ExcludedFoodsSheet> {
  late final List<AlimentoNoConsumido> _items = [...widget.initial];
  final _name = TextEditingController();
  final _exc = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _exc.dispose();
    super.dispose();
  }

  void _add() {
    final n = _name.text.trim();
    if (n.isEmpty) return;
    final exc = _exc.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    setState(() {
      _items.removeWhere((i) => i.nombre.toLowerCase() == n.toLowerCase());
      _items.add(AlimentoNoConsumido(nombre: n, excepciones: exc));
      _name.clear();
      _exc.clear();
    });
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(accountActionsProvider).saveExcludedFoods(_items);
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
      padding: EdgeInsets.fromLTRB(
          FormioSpace.lg, 0, FormioSpace.lg, MediaQuery.viewInsetsOf(context).bottom + FormioSpace.lg),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Alimentos que no como', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: FormioSpace.md),
            for (var i = 0; i < _items.length; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_items[i].nombre),
                subtitle: _items[i].excepciones.isEmpty
                    ? null
                    : Text('Salvo: ${_items[i].excepciones.join(', ')}',
                        style: const TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
                trailing: IconButton(
                  icon: const Icon(Symbols.close_rounded, size: 18),
                  onPressed: () => setState(() => _items.removeAt(i)),
                ),
              ),
            const SizedBox(height: FormioSpace.sm),
            TextField(
              key: const Key('excluded.name'),
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Alimento o categoría (ej. Pescados)'),
            ),
            const SizedBox(height: FormioSpace.sm),
            TextField(
              controller: _exc,
              decoration: const InputDecoration(labelText: 'Excepciones, separadas por coma (opcional)', hintText: 'merluza, salmón, atún'),
              onSubmitted: (_) => _add(),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const Key('excluded.add'),
                onPressed: _add,
                icon: const Icon(Symbols.add_rounded),
                label: const Text('Agregar'),
              ),
            ),
            if (_error != null) Text(_error!, style: const TextStyle(color: FormioColors.redHighlight)),
            const SizedBox(height: FormioSpace.sm),
            MetallicButton(key: const Key('excluded.save'), label: 'Guardar', loading: _saving, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
