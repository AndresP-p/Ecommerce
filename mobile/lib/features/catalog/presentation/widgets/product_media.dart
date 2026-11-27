import 'package:flutter/material.dart';

import '../../../../shared/presentation/app_motion.dart';

/// Media state and retry are shared by catalogue and detail.
class ProductMedia extends StatefulWidget {
  const ProductMedia({
    super.key,
    required this.uri,
    required this.name,
    this.heroTag,
    this.emphasized = false,
    this.compact = false,
    this.preview = false,
  });
  final Uri? uri;
  final String name;
  final Object? heroTag;
  final bool emphasized, compact, preview;
  @override
  State<ProductMedia> createState() => _ProductMediaState();
}

class _ProductMediaState extends State<ProductMedia> {
  int _attempt = 0;
  int get _cacheWidth => widget.compact ? 128 : (widget.preview ? 256 : 512);
  Future<void> _retry() async {
    final uri = widget.uri;
    if (uri == null) return;
    await ResizeImage.resizeIfNeeded(
      _cacheWidth,
      null,
      NetworkImage(uri.toString()),
    ).evict();
    if (mounted) setState(() => _attempt++);
  }

  Widget _state(Widget child) => Center(child: child);
  @override
  Widget build(BuildContext context) {
    final uri = widget.uri;
    final photo = ClipRRect(
      borderRadius: BorderRadius.circular(widget.compact ? 6 : 8),
      child: AspectRatio(
        aspectRatio: 1.0,
        child: ColoredBox(
          color: Colors.white,
          child: Padding(
            padding: EdgeInsets.zero,
            child: uri == null
                ? _missing()
                : Image.network(
                    uri.toString(),
                    key: ValueKey('$uri-$_attempt'),
                    fit: BoxFit.contain,
                    cacheWidth: _cacheWidth,
                    semanticLabel: 'Fotografía de ${widget.name}',
                    frameBuilder: (context, child, frame, synchronous) =>
                        synchronous || frame != null
                        ? ClipRect(
                            child: AnimatedScale(
                              scale:
                                  !MediaQuery.disableAnimationsOf(context) &&
                                      widget.emphasized
                                  ? 1.035
                                  : 1,
                              duration: AppMotion.feedback(context),
                              curve: Curves.easeOutCubic,
                              child: child,
                            ),
                          )
                        : widget.preview
                        ? _missing()
                        : _state(
                            const CircularProgressIndicator(
                              semanticsLabel: 'Cargando fotografía',
                            ),
                          ),
                    errorBuilder: (context, error, stack) {
                      final absent =
                          error is NetworkImageLoadException &&
                          error.statusCode == 404;
                      if (absent) return _missing();
                      if (widget.compact) {
                        return IconButton(
                          tooltip: 'Reintentar fotografía de ${widget.name}',
                          onPressed: _retry,
                          icon: const Icon(Icons.refresh),
                        );
                      }
                      final retry = TextButton(
                        onPressed: _retry,
                        child: const Text(
                          'Reintentar fotografía',
                          textAlign: TextAlign.center,
                        ),
                      );
                      return _state(
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'No se pudo cargar la fotografía',
                                textAlign: TextAlign.center,
                              ),
                              retry,
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ),
    );
    if (widget.heroTag == null || uri == null) return photo;
    return HeroMode(
      enabled: !MediaQuery.disableAnimationsOf(context),
      child: Hero(
        tag: widget.heroTag!,
        child: Material(type: MaterialType.transparency, child: photo),
      ),
    );
  }

  Widget _missing() => _state(
    Semantics(
      label: 'Sin fotografía de ${widget.name}',
      child: const Icon(Icons.image_outlined, size: 24),
    ),
  );
}
