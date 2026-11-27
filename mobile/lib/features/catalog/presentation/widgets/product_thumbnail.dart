import 'package:flutter/material.dart';

import '../../application/find_product.dart';
import '../../domain/entities/product.dart';
import 'product_media.dart';

/// Resolves current public media independently of a durable cart snapshot.
class ProductThumbnail extends StatefulWidget {
  const ProductThumbnail({
    super.key,
    required this.id,
    required this.name,
    required this.findProduct,
    this.active = true,
    this.fitContainer = false,
  });
  final int id;
  final String name;
  final FindProduct findProduct;
  final bool active;
  final bool fitContainer;
  @override
  State<ProductThumbnail> createState() => _ProductThumbnailState();
}

class _ProductThumbnailState extends State<ProductThumbnail> {
  static const _freshness = Duration(minutes: 5);
  Future<Product?>? _product;
  DateTime? _requestedAt;
  @override
  void initState() {
    super.initState();
    if (widget.active) _load();
  }

  void _load() {
    _requestedAt = DateTime.now();
    _product = widget.findProduct(widget.id);
  }

  @override
  void didUpdateWidget(covariant ProductThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id ||
        oldWidget.findProduct != widget.findProduct) {
      _product = null;
    }
    if (widget.active &&
        (_product == null ||
            (!oldWidget.active &&
                DateTime.now().difference(_requestedAt!) >= _freshness))) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: FutureBuilder<Product?>(
        future: _product,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Center(
              child: SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  semanticsLabel: 'Cargando fotografía de ${widget.name}',
                ),
              ),
            );
          }
          if (snapshot.hasError) {
            return IconButton(
              tooltip: 'Reintentar fotografía de ${widget.name}',
              onPressed: widget.active ? () => setState(_load) : null,
              icon: const Icon(Icons.refresh),
            );
          }
          return ProductMedia(
            uri: snapshot.data?.imageUri,
            name: widget.name,
            compact: true,
          );
        },
      ),
    );
    if (widget.fitContainer) {
      return SizedBox.expand(child: content);
    }
    return SizedBox.square(dimension: 64, child: content);
  }
}
