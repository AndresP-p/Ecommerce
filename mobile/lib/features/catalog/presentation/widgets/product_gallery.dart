import 'package:flutter/material.dart';

import '../../domain/entities/product.dart';
import 'product_media.dart';

class ProductGallery extends StatefulWidget {
  const ProductGallery({super.key, required this.product});

  final Product product;

  @override
  State<ProductGallery> createState() => _ProductGalleryState();
}

class _ProductGalleryState extends State<ProductGallery> {
  int _page = 0;

  void _openFullscreen(Uri? uri, String name) {
    if (uri == null) return;
    showDialog<void>(
      context: context,
      builder: (context) => Dialog.fullscreen(
        backgroundColor: Colors.black.withValues(alpha: 0.95),
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Image.network(
                  uri.toString(),
                  fit: BoxFit.contain,
                  semanticLabel: 'Fotografía ampliada de $name',
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: IconButton(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final photos = [product.imageUri, ...product.galleryUris];
    Widget photoAt(int index) => ProductMedia(
      key: ValueKey(photos[index]),
      uri: photos[index],
      name: product.name,
      heroTag: index == 0 ? 'product-photo-${product.id}' : null,
    );
    final viewport = AspectRatio(
      aspectRatio: 1.0,
      child: Stack(
        children: [
          photos.length == 1
              ? photoAt(0)
              : PageView.builder(
                  itemCount: photos.length,
                  allowImplicitScrolling: true,
                  onPageChanged: (index) => setState(() => _page = index),
                  itemBuilder: (context, index) => photoAt(index),
                ),
          Positioned(
            bottom: 8,
            right: 8,
            child: IconButton.filledTonal(
              tooltip: 'Ver fotografía completa',
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xfffaf9f6).withValues(alpha: 0.85),
                foregroundColor: const Color(0xff202223),
              ),
              icon: const Icon(Icons.fullscreen, size: 20),
              onPressed: () => _openFullscreen(
                photos[_page.clamp(0, photos.length - 1)],
                product.name,
              ),
            ),
          ),
        ],
      ),
    );
    return Column(
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: viewport,
            ),
          ),
        ),
        if (photos.length > 1) ...[
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (int i = 0; i < photos.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: _page == i ? 16 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: _page == i
                        ? const Color(0xff202223)
                        : const Color(0xffd9d6ce),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Semantics(
            liveRegion: true,
            child: Text(
              'Foto ${_page.clamp(0, photos.length - 1) + 1} de ${photos.length}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ],
    );
  }
}
