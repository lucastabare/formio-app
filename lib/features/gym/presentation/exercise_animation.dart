import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/formio_symbols.dart';
import '../../../core/theme/formio_tokens.dart';
import 'gym_providers.dart';

/// Dibuja una imagen de red. Inyectable para que los tests no dependan de la
/// red ni del plugin de caché.
typedef NetworkImageBuilder = Widget Function(String url, {required Widget placeholder, required Widget error});

final networkImageBuilderProvider = Provider<NetworkImageBuilder>((ref) => _cachedImage);

Widget _cachedImage(String url, {required Widget placeholder, required Widget error}) => CachedNetworkImage(
      imageUrl: imageUrl(url),
      fit: BoxFit.cover,
      fadeInDuration: Duration.zero,
      placeholder: (_, _) => placeholder,
      errorWidget: (_, _, _) => error,
    );

/// Fondo con ícono para cuando no hay imagen (o todavía no cargó).
class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder({super.key, this.icon = Sym.fitnessCenter, this.size = 36});
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        color: FormioColors.surface,
        alignment: Alignment.center,
        child: Icon(icon, color: FormioColors.textDisabled, size: size),
      );
}

/// Las 2 imágenes del ejercicio alternando cada [interval] como un GIF.
/// Ambas quedan montadas (una invisible) para que el cambio sea instantáneo.
///
/// Son URLs públicas (`/media/...`) que vienen en la rutina del día, el plan
/// semanal y `GET /api/ejercicios/{id}`: se bajan sin headers. Si no se pasan
/// [imageUrls], se piden con el detalle del ejercicio.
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
    final given = widget.imageUrls;
    final urls = (given != null && given.isNotEmpty)
        ? given
        : ref.watch(exerciseProvider(widget.ejercicioId)).value?.imagenes;
    final image = ref.watch(networkImageBuilderProvider);

    return AspectRatio(
      aspectRatio: widget.aspectRatio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(FormioRadii.md),
        child: urls == null || urls.isEmpty
            ? const _ImagePlaceholder(key: Key('exercise.noImage'))
            : Stack(
                fit: StackFit.expand,
                children: [
                  for (var i = 0; i < urls.length && i < 2; i++)
                    Opacity(
                      key: Key('exercise.frame$i'),
                      opacity: (urls.length == 1 || i == _frame) ? 1 : 0,
                      child: image(
                        urls[i],
                        placeholder: const _ImagePlaceholder(),
                        error: const _ImagePlaceholder(icon: Sym.imageNotSupported),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

/// Miniatura del ejercicio (primera imagen), cuadrada con bordes redondeados.
/// Sin imagen: placeholder con ícono.
class ExerciseThumbnail extends ConsumerWidget {
  const ExerciseThumbnail({super.key, this.ejercicioId, this.imageUrls, this.size = 56});
  final String? ejercicioId;
  final List<String>? imageUrls;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final given = imageUrls;
    final id = ejercicioId;
    final urls = (given != null && given.isNotEmpty)
        ? given
        : (id == null ? null : ref.watch(exerciseProvider(id)).value?.imagenes);
    final image = ref.watch(networkImageBuilderProvider);
    const placeholder = _ImagePlaceholder(size: 24);
    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(FormioRadii.md),
        child: urls == null || urls.isEmpty
            ? placeholder
            : image(urls.first, placeholder: placeholder, error: const _ImagePlaceholder(icon: Sym.imageNotSupported, size: 24)),
      ),
    );
  }
}
