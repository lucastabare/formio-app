import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/formio_symbols.dart';

import '../../../core/network/api_client.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/json.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../domain/meals.dart';
import 'meals_providers.dart';
import 'calories_history_tab.dart';

/// Abre el alta de comida para [fecha] (o agrega ítems a [comida]).
void openAddMeal(
  BuildContext context, {
  required DateTime fecha,
  Comida? comida,
  List<ItemDraft>? items,
  String? texto,
}) {
  final q = {
    'fecha': apiDate(fecha),
    if (comida != null) 'comidaId': comida.id,
    if (comida != null) 'tipo': comida.tipo.api,
    'texto': ?texto,
  };
  context.push(Uri(path: Routes.mealsAdd, queryParameters: q).toString(), extra: items);
}

/// Pestañas "Día" (comidas del día) e "Historial" (calorías por día).
class MealsScreen extends StatelessWidget {
  const MealsScreen({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        initialIndex: initialTab,
        child: const Column(
          children: [
            TabBar(tabs: [Tab(text: 'Día'), Tab(key: Key('meals.historyTab'), text: 'Historial')]),
            Expanded(child: TabBarView(children: [MealsDayTab(), CaloriesHistoryTab()])),
          ],
        ),
      );
}

class MealsDayTab extends ConsumerWidget {
  const MealsDayTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fecha = ref.watch(selectedMealDateProvider);
    final meals = ref.watch(dayMealsProvider(fecha));
    final summary = ref.watch(daySummaryProvider(fecha));
    final isToday = fecha == dateOnly(DateTime.now());

    return Column(
      children: [
        _DayNavigator(fecha: fecha, isToday: isToday),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(daySummaryProvider(fecha));
              ref.invalidate(dayMealsProvider(fecha));
              await ref.read(dayMealsProvider(fecha).future);
            },
            child: ListView(
              key: const Key('meals.list'),
              padding: kPagePadding.copyWith(top: FormioSpace.sm),
              children: [
                summary.when(
                  loading: () => const SizedBox(height: 150, child: AsyncStateView.loading()),
                  error: (e, _) => AsyncStateView.error(
                      message: '$e', onRetry: () => ref.invalidate(daySummaryProvider(fecha))),
                  data: (s) => _SummaryCard(s),
                ),
                const SizedBox(height: FormioSpace.md),
                MetallicButton(
                  key: const Key('meals.add'),
                  icon: Sym.add,
                  label: 'Agregar comida',
                  onPressed: () => openAddMeal(context, fecha: fecha),
                ),
                const SizedBox(height: FormioSpace.md),
                meals.when(
                  loading: () => const SizedBox(height: 120, child: AsyncStateView.loading()),
                  error: (e, _) =>
                      AsyncStateView.error(message: '$e', onRetry: () => ref.invalidate(dayMealsProvider(fecha))),
                  data: (list) => list.isEmpty
                      ? AsyncStateView.empty(
                          message: isToday ? 'Todavía no registraste comidas hoy.' : 'Sin comidas este día.',
                          icon: Sym.restaurant,
                        )
                      : Column(
                          children: [
                            for (final c in list) ...[
                              _MealCard(c),
                              const SizedBox(height: FormioSpace.md),
                            ],
                          ],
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

class _DayNavigator extends ConsumerWidget {
  const _DayNavigator({required this.fecha, required this.isToday});
  final DateTime fecha;
  final bool isToday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.read(selectedMealDateProvider.notifier);
    final yesterday = dateOnly(DateTime.now()).subtract(const Duration(days: 1));
    final label = isToday ? 'Hoy' : (fecha == yesterday ? 'Ayer' : Fmt.weekdayDayMonth(fecha));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: FormioSpace.sm, vertical: FormioSpace.xs),
      child: Row(
        children: [
          IconButton(
            key: const Key('meals.prevDay'),
            icon: const Icon(Sym.chevronLeft),
            onPressed: () => n.shift(-1),
          ),
          Expanded(
            child: TextButton(
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: fecha,
                  firstDate: DateTime(2024),
                  lastDate: DateTime.now(),
                );
                if (d != null) n.set(d);
              },
              child: Text(label,
                  style: const TextStyle(
                      fontFamily: FormioFonts.display,
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                      color: FormioColors.textPrimary)),
            ),
          ),
          IconButton(
            key: const Key('meals.nextDay'),
            icon: const Icon(Sym.chevronRight),
            onPressed: isToday ? null : () => n.shift(1),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard(this.s);
  final ResumenDia s;

  @override
  Widget build(BuildContext context) {
    final goal = s.kcalObjetivo ?? 0;
    return FormioCard(
      accent: Pillar.meals.color,
      child: Row(
        children: [
          ProgressRing(
            value: s.kcal,
            max: goal,
            color: Pillar.meals.color,
            size: 112,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(Fmt.integer(s.kcal), style: FormioText.mono(size: 22, weight: FontWeight.w700)),
                Text('de ${goal > 0 ? Fmt.integer(goal) : '—'}',
                    style: FormioText.mono(size: 10, color: FormioColors.textSecondary)),
                Text('kcal', style: FormioText.mono(size: 10, color: FormioColors.textSecondary)),
              ],
            ),
          ),
          const SizedBox(width: FormioSpace.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (s.restanteKcal != null)
                  Text(
                    s.restanteKcal! >= 0
                        ? 'Te quedan ${Fmt.integer(s.restanteKcal)} kcal'
                        : 'Pasaste por ${Fmt.integer(-s.restanteKcal!)} kcal',
                    style: TextStyle(
                      fontSize: 13,
                      color: s.restanteKcal! >= 0 ? FormioColors.textPrimary : FormioColors.redHighlight,
                    ),
                  ),
                const SizedBox(height: FormioSpace.sm),
                _MacroBar(label: 'Proteína', value: s.proteinaG, goal: s.proteinaObjetivoG, color: Pillar.meals.color),
                _MacroBar(label: 'Carbohidratos', value: s.carbohidratosG),
                _MacroBar(label: 'Grasas', value: s.grasaG),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroBar extends StatelessWidget {
  const _MacroBar({required this.label, required this.value, this.goal, this.color});
  final String label;
  final double value;
  final double? goal;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: const TextStyle(fontSize: 11, color: FormioColors.textSecondary))),
              Text(
                goal == null ? '${Fmt.integer(value)} g' : '${Fmt.integer(value)}/${Fmt.integer(goal)} g',
                style: FormioText.mono(size: 11),
              ),
            ],
          ),
          if (goal != null && goal! > 0) ...[
            const SizedBox(height: 3),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: (value / goal!).clamp(0, 1),
                minHeight: 5,
                color: color,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MealCard extends ConsumerWidget {
  const _MealCard(this.c);
  final Comida c;

  Future<void> _run(BuildContext context, Future<void> Function() f) async {
    try {
      await f();
    } on ApiException catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.userMessage)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(mealsActionsProvider);
    return FormioCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(FormioSpace.lg, FormioSpace.md, FormioSpace.xs, FormioSpace.xs),
            child: Row(
              children: [
                Icon(Pillar.meals.icon, size: 18, color: Pillar.meals.color),
                const SizedBox(width: FormioSpace.sm),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: c.tipo.label, style: Theme.of(context).textTheme.titleMedium),
                      if (c.horaCorta != null)
                        TextSpan(
                          text: '  ${c.horaCorta!}',
                          style: FormioText.mono(size: 12, color: FormioColors.textSecondary),
                        ),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: FormioSpace.sm),
                Text('${Fmt.integer(c.kcalTotal)} kcal',
                    style: FormioText.mono(size: 14, weight: FontWeight.w700, color: FormioColors.meals)),
                PopupMenuButton<String>(
                  tooltip: 'Opciones',
                  icon: const Icon(Sym.moreVert, color: FormioColors.textSecondary),
                  onSelected: (v) async {
                    if (v == 'add') openAddMeal(context, fecha: c.fecha, comida: c);
                    if (v == 'delete') {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Borrar comida'),
                          content: Text('¿Borrar ${c.tipo.label.toLowerCase()} y sus ${c.items.length} ítems?'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Borrar')),
                          ],
                        ),
                      );
                      if (ok == true && context.mounted) await _run(context, () => actions.delete(c));
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'add', child: Text('Agregar ítems')),
                    PopupMenuItem(value: 'delete', child: Text('Borrar comida')),
                  ],
                ),
              ],
            ),
          ),
          for (final i in c.items)
            Dismissible(
              key: ValueKey(i.id),
              direction: DismissDirection.endToStart,
              background: Container(
                color: FormioColors.redDeep,
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: FormioSpace.lg),
                child: const Icon(Sym.delete),
              ),
              confirmDismiss: (_) async {
                await _run(context, () => actions.removeItem(c, i));
                return false; // la lista se recarga desde la API
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: FormioSpace.lg, vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(i.descripcion, style: const TextStyle(fontSize: 14)),
                          Text(
                            '${Fmt.integer(i.gramos)} g · P ${Fmt.dec(i.proteinaG)} · C ${Fmt.dec(i.carbohidratosG)} · G ${Fmt.dec(i.grasaG)}',
                            style: FormioText.mono(size: 11, color: FormioColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    if (i.origen == 'ia')
                      const Padding(
                        padding: EdgeInsets.only(right: 6),
                        child: Icon(Sym.autoAwesome, size: 14, color: FormioColors.textDisabled),
                      ),
                    Text(Fmt.integer(i.kcal), style: FormioText.mono(size: 13)),
                  ],
                ),
              ),
            ),
          if (c.nota != null && c.nota!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(FormioSpace.lg, 4, FormioSpace.lg, 0),
              child: Text(c.nota!, style: const TextStyle(fontSize: 12, color: FormioColors.textSecondary)),
            ),
          const SizedBox(height: FormioSpace.md),
        ],
      ),
    );
  }
}
