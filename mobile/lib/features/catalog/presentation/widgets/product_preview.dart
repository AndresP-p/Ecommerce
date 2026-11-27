import 'package:flutter/material.dart';

import '../../domain/entities/product.dart';
import 'product_media.dart';

/// Preview only: navigation belongs exclusively to the visible eye action.
class ProductPreview extends StatefulWidget {
  const ProductPreview({super.key, required this.product});
  final Product product;
  @override
  State<ProductPreview> createState() => _ProductPreviewState();
}

class _ProductPreviewState extends State<ProductPreview> {
  bool _hovered = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hovered = true),
    onExit: (_) => setState(() => _hovered = false),
    child: ProductMedia(
      uri: widget.product.imageUri,
      name: widget.product.name,
      heroTag: 'product-photo-${widget.product.id}',
      emphasized: _hovered,
      preview: true,
    ),
  );
}
