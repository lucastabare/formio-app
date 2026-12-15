import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/formio_tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/json.dart';
import '../../../core/widgets/formio_app_bar.dart';
import '../../../core/widgets/formio_widgets.dart';
import '../../meals/domain/meals.dart';
import '../../meals/presentation/meals_screen.dart';
import '../domain/coach.dart';
import '../domain/recipe_parser.dart';
import 'coach_controller.dart';

class CoachScreen extends ConsumerStatefulWidget {
  const CoachScreen({super.key});

  @override
  ConsumerState<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends ConsumerState<CoachScreen> {
  final _input = TextEditingController();

  static const _suggestions = [
    '¿Qué ceno hoy?',
    'Pasame una receta alta en proteína',
    '¿Cómo vengo esta semana?',
    '¿Qué hago si hoy no llego al gym?',
  ];

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _send([String? text]) async {
    final t = (text ?? _input.text).trim();
    if (t.isEmpty) return;
    _input.clear();
    final ok = await ref.read(coachControllerProvider.notifier).send(t);
    if (!ok && mounted && _input.text.isEmpty) _input.text = t;
  }

  void _showConversations() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final convs = ref.watch(conversationsProvider);
          return SafeArea(
            child: convs.when(
              loading: () => const SizedBox(height: 160, child: AsyncStateView.loading()),
              error: (e, _) => AsyncStateView.error(message: '$e'),
              data: (list) => ListView(
                shrinkWrap: true,
                children: [
                  ListTile(
                    leading: const Icon(Icons.add_comment_outlined, color: FormioColors.redHighlight),
                    title: const Text('Nueva conversación'),
                    onTap: () {
                      Navigator.pop(ctx);
                      ref.read(coachControllerProvider.notifier).newConversation();
                    },
                  ),
                  for (final c in list)
                    ListTile(
                      title: Text(c.titulo, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: c.fechaUltimoMensaje == null
                          ? null
                          : Text(Fmt.relative(c.fechaUltimoMensaje!),
                              style: FormioText.mono(size: 11, color: FormioColors.textSecondary)),
                      onTap: () {
                        Navigator.pop(ctx);
                        ref.read(coachControllerProvider.notifier).open(c.id);
                      },
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(coachControllerProvider);
    final s = state.value;
    return Scaffold(
      appBar: FormioAppBar(
        title: 'Coach',
        actions: [
          IconButton(tooltip: 'Conversaciones', icon: const Icon(Icons.forum_outlined), onPressed: _showConversations),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: state.when(
              loading: () => const AsyncStateView.loading(),
              error: (e, _) =>
                  AsyncStateView.error(message: '$e', onRetry: () => ref.invalidate(coachControllerProvider)),
              data: (s) => s.mensajes.isEmpty && !s.sending
                  ? _Empty(onPick: _send)
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(FormioSpace.lg),
                      itemCount: s.mensajes.length + (s.sending ? 1 : 0),
                      itemBuilder: (_, i) {
                        if (s.sending && i == 0) return const _Typing();
                        final m = s.mensajes[s.mensajes.length - 1 - (i - (s.sending ? 1 : 0))];
                        return _Bubble(m);
                      },
                    ),
            ),
          ),
          if (s?.error != null)
            Container(
              width: double.infinity,
              color: FormioColors.redDeep.withValues(alpha: 0.3),
              padding: const EdgeInsets.symmetric(horizontal: FormioSpace.lg, vertical: FormioSpace.sm),
              child: Text(s!.error!, key: const Key('coach.error'), style: const TextStyle(fontSize: 13)),
            ),
          _InputBar(controller: _input, sending: s?.sending ?? false, onSend: _send),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onPick});
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(FormioSpace.xl),
      children: [
        const SizedBox(height: FormioSpace.xxl),
        const Icon(Icons.auto_awesome, color: FormioColors.redHighlight, size: 40),
        const SizedBox(height: FormioSpace.md),
        Text('Tu coach conoce tu día', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: FormioSpace.sm),
        const Text(
          'Sabe tu peso, lo que comiste, tu rutina de hoy y lo que no comés. Preguntale lo que quieras.',
          textAlign: TextAlign.center,
          style: TextStyle(color: FormioColors.textSecondary),
        ),
        const SizedBox(height: FormioSpace.xl),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: FormioSpace.sm,
          runSpacing: FormioSpace.sm,
          children: [
            for (final q in _CoachScreenState._suggestions) ActionChip(label: Text(q), onPressed: () => onPick(q)),
          ],
        ),
      ],
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({required this.controller, required this.sending, required this.onSend});
  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(FormioSpace.md, FormioSpace.sm, FormioSpace.sm, FormioSpace.sm),
        decoration: const BoxDecoration(
          color: FormioColors.card,
          border: Border(top: BorderSide(color: FormioColors.border)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                key: const Key('coach.input'),
                controller: controller,
                minLines: 1,
                maxLines: 5,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Escribile al coach…', counterText: ''),
              ),
            ),
            const SizedBox(width: FormioSpace.sm),
            IconButton.filled(
              key: const Key('coach.send'),
              onPressed: sending ? null : onSend,
              style: IconButton.styleFrom(backgroundColor: FormioColors.red),
              icon: const Icon(Icons.arrow_upward_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _Typing extends StatelessWidget {
  const _Typing();

  @override
  Widget build(BuildContext context) => const Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: FormioSpace.sm),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2)),
              SizedBox(width: FormioSpace.sm),
              Text('El coach está pensando…', style: TextStyle(color: FormioColors.textSecondary, fontSize: 13)),
            ],
          ),
        ),
      );
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.m);
  final MensajeCoach m;

  @override
  Widget build(BuildContext context) {
    final maxW = MediaQuery.sizeOf(context).width * 0.82;
    if (m.esUsuario) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: BoxConstraints(maxWidth: maxW),
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: FormioColors.surface,
            borderRadius: BorderRadius.circular(FormioRadii.lg).copyWith(bottomRight: const Radius.circular(4)),
            border: Border.all(color: FormioColors.redDeep),
          ),
          child: Opacity(opacity: m.pending ? 0.7 : 1, child: Text(m.texto)),
        ),
      );
    }
    final segments = parseCoachResponse(m.texto, receta: m.receta);
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxW + 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final seg in segments)
              switch (seg) {
                TextSegment(:final text) => Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: FormioColors.card,
                      borderRadius: BorderRadius.circular(FormioRadii.lg).copyWith(bottomLeft: const Radius.circular(4)),
                      border: Border.all(color: FormioColors.border),
                    ),
                    child: SimpleMarkdown(text),
                  ),
                RecipeSegment(:final receta) => RecipeCard(receta),
              },
          ],
        ),
      ),
    );
  }
}

/// Markdown mínimo: **negrita**, encabezados `#` y viñetas.
class SimpleMarkdown extends StatelessWidget {
  const SimpleMarkdown(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final lines = text.trim().split('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final raw in lines)
          if (raw.trim().isEmpty)
            const SizedBox(height: 6)
          else
            _line(raw),
      ],
    );
  }

  Widget _line(String raw) {
    var l = raw.trimRight();
    var style = const TextStyle(fontSize: 14, height: 1.4, color: FormioColors.textPrimary);
    final h = RegExp(r'^\s*#{1,6}\s+').firstMatch(l);
    if (h != null) {
      l = l.substring(h.end);
      style = style.copyWith(fontFamily: FormioFonts.display, fontWeight: FontWeight.w600, fontSize: 15);
    }
    final bullet = RegExp(r'^\s*[-*•]\s+').firstMatch(l);
    if (bullet != null) l = '•  ${l.substring(bullet.end)}';
    final spans = <TextSpan>[];
    final parts = l.split('**');
    for (var i = 0; i < parts.length; i++) {
      spans.add(TextSpan(text: parts[i], style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w700) : null));
    }
    return Text.rich(TextSpan(style: style, children: spans));
  }
}

/// Card de receta con "Registrar como comida".
class RecipeCard extends StatelessWidget {
  const RecipeCard(this.r, {super.key});
  final Receta r;

  void _register(BuildContext context) {
    final items = <ItemDraft>[
      if (r.kcal != null)
        ItemDraft(
          descripcion: r.titulo,
          gramos: r.gramosEstimados ?? 300,
          kcal: r.kcal,
          proteinaG: r.proteinaG,
          origen: OrigenItem.ia,
        ),
    ];
    openAddMeal(
      context,
      fecha: dateOnly(DateTime.now()),
      items: items,
      texto: items.isEmpty ? r.ingredientes.join(', ') : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('coach.recipe'),
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: FormioColors.card,
        borderRadius: BorderRadius.circular(FormioRadii.lg),
        border: Border.all(color: FormioColors.meals.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(FormioSpace.lg, FormioSpace.lg, FormioSpace.lg, 0),
            child: Row(
              children: [
                const Icon(Icons.menu_book_rounded, color: FormioColors.meals, size: 20),
                const SizedBox(width: FormioSpace.sm),
                Expanded(child: Text(r.titulo, style: Theme.of(context).textTheme.titleMedium)),
              ],
            ),
          ),
          if (r.kcal != null || r.proteinaG != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(FormioSpace.lg, FormioSpace.sm, FormioSpace.lg, 0),
              child: Wrap(
                spacing: FormioSpace.sm,
                children: [
                  if (r.kcal != null) PillarChip(pillar: Pillar.meals, label: '≈ ${Fmt.integer(r.kcal)} kcal'),
                  if (r.proteinaG != null) PillarChip(pillar: Pillar.meals, label: '≈ ${Fmt.integer(r.proteinaG)} g proteína'),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(FormioSpace.lg, FormioSpace.md, FormioSpace.lg, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Ingredientes', style: TextStyle(fontWeight: FontWeight.w600, color: FormioColors.textSecondary)),
                const SizedBox(height: 4),
                for (final i in r.ingredientes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text('•  $i', style: const TextStyle(fontSize: 13)),
                  ),
                if (r.pasos.isNotEmpty) ...[
                  const SizedBox(height: FormioSpace.md),
                  const Text('Pasos', style: TextStyle(fontWeight: FontWeight.w600, color: FormioColors.textSecondary)),
                  const SizedBox(height: 4),
                  for (var k = 0; k < r.pasos.length; k++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 22,
                            child: Text('${k + 1}.', style: FormioText.mono(size: 13, color: FormioColors.meals)),
                          ),
                          Expanded(child: Text(r.pasos[k], style: const TextStyle(fontSize: 13))),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(FormioSpace.md),
            child: OutlinedButton.icon(
              key: const Key('coach.registerRecipe'),
              onPressed: () => _register(context),
              icon: const Icon(Icons.add, color: FormioColors.meals),
              label: const Text('Registrar como comida'),
            ),
          ),
        ],
      ),
    );
  }
}
