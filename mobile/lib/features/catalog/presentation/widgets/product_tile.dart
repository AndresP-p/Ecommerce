import 'package:flutter/material.dart';

import '../../application/favorites_service.dart';
import '../../domain/entities/product.dart';
import 'product_preview.dart';
import 'media_action.dart';
import 'catalog_layout_menu.dart';

/// One shared editorial composition; actions never cover the product photograph.
class ProductTile extends StatelessWidget {
  const ProductTile({
    super.key,
    required this.product,
    required this.onAdd,
    this.onOpen,
    this.layout = CatalogLayout.compact,
  });
  final Product product;
  final VoidCallback onAdd;
  final VoidCallback? onOpen;
  final CatalogLayout layout;

  Widget _actions({bool compact = false}) {
    return Wrap(
      spacing: compact ? 0 : 4,
      children: [
        if (onOpen != null) ...[
          MediaAction(
            key: ValueKey('view-product-${product.id}'),
            icon: Icons.visibility_outlined,
            label: 'Ver ${product.name}',
            caption: 'Ver',
            compact: compact,
            onPressed: onOpen!,
          ),
        ],
        MediaAction(
          key: ValueKey('add-to-cart-${product.id}'),
          icon: Icons.add_shopping_cart_outlined,
          label: 'Agregar ${product.name} al carrito',
          compact: compact,
          onPressed: onAdd,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final expandedText = MediaQuery.textScalerOf(context).scale(16) > 22;
      final horizontal =
          layout == CatalogLayout.compact &&
          constraints.maxWidth >= 280 &&
          !expandedText;
      final text = Theme.of(context).textTheme;
      final price =
          '${product.indicativePrice.toStringAsFixed(2)} ${product.currency}';
      final information = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (product.isNew)
                Badge(
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .secondaryContainer,
                  textColor: Theme.of(context).colorScheme.onSecondaryContainer,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  label: const Text('Nuevo'),
                )
              else if (product.availablePairs != null &&
                  product.availablePairs! > 0 &&
                  product.availablePairs! <= 5)
                Badge(
                  backgroundColor: const Color(0xfffff3cd),
                  textColor: const Color(0xff856404),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  label: Text('Últimos ${product.availablePairs}'),
                )
              else
                const SizedBox.shrink(),
              ValueListenableBuilder<Set<int>>(
                valueListenable: FavoritesService.instance.favoritesNotifier,
                builder: (context, favorites, _) {
                  final isFav = favorites.contains(product.id);
                  return IconButton(
                    key: ValueKey('favorite-product-${product.id}'),
                    tooltip: isFav
                        ? 'Quitar de favoritos'
                        : 'Guardar en favoritos',
                    iconSize: 18,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    icon: Icon(
                      isFav ? Icons.favorite : Icons.favorite_border,
                      color: isFav
                          ? const Color(0xffb3261e)
                          : const Color(0xff8a8a8a),
                    ),
                    onPressed: () =>
                        FavoritesService.instance.toggleFavorite(product.id),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 4),
          Tooltip(
            message: product.name,
            child: Text(
              product.name,
              maxLines: expandedText ? null : 2,
              overflow: expandedText
                  ? TextOverflow.visible
                  : TextOverflow.ellipsis,
              style: layout == CatalogLayout.grid
                  ? text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    )
                  : (layout == CatalogLayout.compact
                        ? text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          )
                        : text.titleLarge?.copyWith(fontSize: 19)),
            ),
          ),
          const SizedBox(height: 6),
          if (layout != CatalogLayout.compact &&
              product.description?.trim().isNotEmpty == true) ...[
            Text(
              product.description!,
              style: text.bodySmall,
              maxLines: expandedText ? null : 2,
              overflow: expandedText ? null : TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
          ],
          if (product.attributes.isNotEmpty) ...[
            Text(
              product.attributes
                  .map((value) => '${value.attribute}: ${value.value}')
                  .join(' · '),
              style: text.bodySmall,
              maxLines: horizontal ? 1 : null,
              overflow: horizontal ? TextOverflow.ellipsis : null,
            ),
            const SizedBox(height: 6),
          ],
          if (horizontal)
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      price,
                      style: text.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                _actions(compact: true),
              ],
            )
          else if (layout == CatalogLayout.grid) ...[
            Text(
              price,
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Align(alignment: AlignmentDirectional.centerEnd, child: _actions()),
          ] else ...[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  price,
                  style: layout == CatalogLayout.compact
                      ? text.bodyMedium?.copyWith(fontWeight: FontWeight.bold)
                      : text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                _actions(),
              ],
            ),
          ],
        ],
      );
      final content = horizontal
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: constraints.maxWidth * .38,
                  child: ProductPreview(product: product),
                ),
                const SizedBox(width: 16),
                Expanded(child: information),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ProductPreview(product: product),
                const SizedBox(height: 16),
                information,
              ],
            );
      return Container(
        key: ValueKey('product-container-${product.id}'),
        constraints: horizontal ? const BoxConstraints(minHeight: 176) : null,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: content,
      );
    },
  );
}
