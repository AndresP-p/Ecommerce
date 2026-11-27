import 'package:flutter/material.dart';

import '../../application/favorites_service.dart';
import '../../application/find_product.dart';
import '../../domain/entities/product.dart';
import '../widgets/product_thumbnail.dart';

class FavoritesPage extends StatelessWidget {
  const FavoritesPage({
    super.key,
    this.findProduct,
    this.onOpenProduct,
    this.onAddToCart,
  });

  final FindProduct? findProduct;
  final ValueChanged<Product>? onOpenProduct;
  final ValueChanged<Product>? onAddToCart;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis favoritos'),
      ),
      body: SafeArea(
        child: ValueListenableBuilder<Set<int>>(
          valueListenable: FavoritesService.instance.favoritesNotifier,
          builder: (context, favorites, _) {
            if (favorites.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.favorite_border,
                        size: 64,
                        color: Color(0xffa8a29e),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Aún no tienes favoritos',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Explora el catálogo y presiona el corazón en los productos que más te gusten para guardarlos aquí.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xff625f59)),
                      ),
                      const SizedBox(height: 24),
                      FilledButton.tonal(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Explorar catálogo'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final list = favorites.toList();
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final id = list[index];
                final finder = findProduct;
                return FutureBuilder<Product?>(
                  future: finder == null ? Future.value(null) : finder(id),
                  builder: (context, snapshot) {
                    final product = snapshot.data;
                    if (product == null) {
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              if (finder != null)
                                ProductThumbnail(
                                  id: id,
                                  name: 'Producto $id',
                                  findProduct: finder,
                                )
                              else
                                const Icon(Icons.inventory_2_outlined, size: 40),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Text('Producto #$id'),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                tooltip: 'Quitar de favoritos',
                                onPressed: () =>
                                    FavoritesService.instance.toggleFavorite(id),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return Card(
                      child: InkWell(
                        onTap: onOpenProduct == null
                            ? null
                            : () => onOpenProduct!(product),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              if (finder != null)
                                ProductThumbnail(
                                  id: product.id,
                                  name: product.name,
                                  findProduct: finder,
                                )
                              else
                                const Icon(Icons.image_outlined, size: 40),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      product.name,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${product.indicativePrice.toStringAsFixed(2)} ${product.currency}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                    if (product.availablePairs != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        product.availablePairs == 0
                                            ? 'Agotado'
                                            : '${product.availablePairs} pares disponibles',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: product.availablePairs == 0
                                              ? const Color(0xffb3261e)
                                              : const Color(0xff2e7d32),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.favorite,
                                  color: Color(0xffb3261e),
                                ),
                                tooltip: 'Quitar de favoritos',
                                onPressed: () =>
                                    FavoritesService.instance.toggleFavorite(id),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}
