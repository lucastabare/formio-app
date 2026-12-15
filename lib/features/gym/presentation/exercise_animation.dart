import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/formio_tokens.dart';
import 'gym_providers.dart';

/// Las 2 imágenes del ejercicio alternando cada [interval] como un GIF.
/// Ambas quedan montadas (una invisible) para que el cambio sea instantáneo.
///
/// Son URLs públicas (`/media/...`) que devuelve `GET /api/ejercicios/{id}`:
/// se bajan sin headers. Si no se pasan [imageUrls], se piden con el detalle
/// del ejercicio.
class ExerciseAnimation extends ConsumerStatefulWidget {
  const ExerciseAnimation({
    super.key,
    required this.ejercicioId,
    this.imageUrls,
    this.interval = const Duration(milliseconds: 600),
    this.aspectRatio = 4 / 3,
  });

  final String ejercicioId;
  final List<String>? imageUrls;
  final Duration interval;
  final double aspectRatio;

  @override
  ConsumerState<ExerciseAnimation> createState() => _ExerciseAnimationState();
}

class _ExerciseAnimationState extends ConsumerState<ExerciseAnimation> {
  Timer? _timer;
  int _frame = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.interval, (_) {
      if (mounted) setState(() => _frame = 1 - _frame);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final urls = widget.imageUrls ?? ref.watch(exerciseProvider(widget.ejercicioId)).value?.imagenes;

    Widget placeholder([IconData icon = Symbols.fitness_center_rounded]) => Container(
          color: FormioColors.surface,
          alignment: Alignment.center,
          child: Icon(icon, color: FormioColors.textDisabled, size: 36),
        );

    return AspectRatio(
      aspectRatio: widget.aspectRatio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(FormioRadii.md),
        child: urls == null || urls.isEmpty
            ? placeholder()
            : Stack(
                fit: StackFit.expand,
                children: [
                  for (var i = 0; i < urls.length && i < 2; i++)
                    Opacity(
                      opacity: (urls.length == 1 || i == _frame) ? 1 : 0,
                      child: CachedNetworkImage(
                        imageUrl: imageUrl(urls[i]),
                        fit: BoxFit.cover,
                        fadeInDuration: Duration.zero,
                        placeholder: (_, _) => placeholder(),
                        errorWidget: (_, _, _) => placeholder(Symbols.image_not_supported_rounded),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
