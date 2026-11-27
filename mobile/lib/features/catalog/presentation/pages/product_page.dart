import 'package:flutter/material.dart';

import '../../application/favorites_service.dart';
import '../../application/find_product.dart';
import '../../application/variant_reader.dart';
import '../../../cart/domain/purchase_selection.dart';
import '../../domain/entities/product.dart';
import '../widgets/product_gallery.dart';
import '../widgets/purchase_selection_sheet.dart';
import '../../../../shared/presentation/app_motion.dart';
import '../../../../shared/presentation/section_panel.dart';

class ProductPage extends StatefulWidget {
  const ProductPage({
    super.key,
    required this.id,
    required this.findProduct,
    this.preview,
    this.onAdd,
    this.variants,
    this.onAddSelection,
  });
  final int id;
  final FindProduct findProduct;
  final Product? preview;
  final Future<void> Function(Product)? onAdd;
  final VariantReader? variants;
  final Future<bool> Function(int, PurchaseSelection, List<Product>)?
  onAddSelection;
  @override
  State<ProductPage> createState() => _ProductPageState();
}

class _ProductPageState extends State<ProductPage> {
  late Future<Product?> _product;
  bool _adding = false;

  bool _usesVariantSelector(Product product) =>
      product.templateId != null &&
      widget.variants != null &&
      widget.onAddSelection != null;

  Future<void> _add(Product product) async {
    if (_adding || widget.onAdd == null) return;
    setState(() => _adding = true);
    try {
      await widget.onAdd!(product);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo agregar el producto. Inténtalo de nuevo.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  void _showSizeGuide() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Guía de tallas de calzado',
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Medidas aproximadas de longitud del pie para calzado artesanal:',
                style: TextStyle(color: Color(0xff625f59)),
              ),
              const SizedBox(height: 16),
              Table(
                border:
                    TableBorder.all(color: const Color(0xffd9d6ce), width: 1),
                children: const [
                  TableRow(
                    decoration: BoxDecoration(color: Color(0xfff7f6f3)),
                    children: [
                      Padding(
                        padding: EdgeInsets.all(8),
                        child: Text(
                          'Talla (EC/EU)',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.all(8),
                        child: Text(
                          'Talla (US)',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.all(8),
                        child: Text(
                          'Largo del pie',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  TableRow(
                    children: [
                      Padding(padding: EdgeInsets.all(8), child: Text('37')),
                      Padding(padding: EdgeInsets.all(8), child: Text('5.5')),
                      Padding(
                        padding: EdgeInsets.all(8),
                        child: Text('23.5 cm'),
                      ),
                    ],
                  ),
                  TableRow(
                    children: [
                      Padding(padding: EdgeInsets.all(8), child: Text('38')),
                      Padding(padding: EdgeInsets.all(8), child: Text('6.5')),
                      Padding(
                        padding: EdgeInsets.all(8),
                        child: Text('24.2 cm'),
                      ),
                    ],
                  ),
                  TableRow(
                    children: [
                      Padding(padding: EdgeInsets.all(8), child: Text('39')),
                      Padding(padding: EdgeInsets.all(8), child: Text('7.5')),
                      Padding(
                        padding: EdgeInsets.all(8),
                        child: Text('24.8 cm'),
                      ),
                    ],
                  ),
                  TableRow(
                    children: [
                      Padding(padding: EdgeInsets.all(8), child: Text('40')),
                      Padding(padding: EdgeInsets.all(8), child: Text('8.5')),
                      Padding(
                        padding: EdgeInsets.all(8),
                        child: Text('25.5 cm'),
                      ),
                    ],
                  ),
                  TableRow(
                    children: [
                      Padding(padding: EdgeInsets.all(8), child: Text('41')),
                      Padding(padding: EdgeInsets.all(8), child: Text('9.5')),
                      Padding(
                        padding: EdgeInsets.all(8),
                        child: Text('26.2 cm'),
                      ),
                    ],
                  ),
                  TableRow(
                    children: [
                      Padding(padding: EdgeInsets.all(8), child: Text('42')),
                      Padding(padding: EdgeInsets.all(8), child: Text('10.5')),
                      Padding(
                        padding: EdgeInsets.all(8),
                        child: Text('27.0 cm'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Nota: Si te encuentras entre dos medidas, te recomendamos solicitar la talla mayor. Dispones de cambio gratuito.',
                style: TextStyle(
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                  color: Color(0xff625f59),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _product = widget.findProduct(widget.id);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Detalle del producto'),
      actions: [
        ValueListenableBuilder<Set<int>>(
          valueListenable: FavoritesService.instance.favoritesNotifier,
          builder: (context, favorites, _) {
            final isFav = favorites.contains(widget.id);
            return IconButton(
              tooltip: isFav ? 'Quitar de favoritos' : 'Guardar en favoritos',
              icon: Icon(
                isFav ? Icons.favorite : Icons.favorite_border,
                color: isFav ? const Color(0xffb3261e) : null,
              ),
              onPressed: () async {
                final added =
                    await FavoritesService.instance.toggleFavorite(widget.id);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      duration: const Duration(seconds: 2),
                      content: Text(
                        added
                            ? 'Guardado en tus favoritos'
                            : 'Eliminado de tus favoritos',
                      ),
                    ),
                  );
                }
              },
            );
          },
        ),
        IconButton(
          tooltip: 'Compartir producto',
          icon: const Icon(Icons.share_outlined),
          onPressed: () {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Enlace del producto listo para compartir.'),
              ),
            );
          },
        ),
      ],
    ),
    bottomNavigationBar: widget.onAdd == null
        ? null
        : FutureBuilder<Product?>(
            future: _product,
            builder: (context, snapshot) {
              final product = snapshot.data;
              if (snapshot.connectionState != ConnectionState.done ||
                  snapshot.hasError ||
                  product == null) {
                return const SizedBox.shrink();
              }
              if (_usesVariantSelector(product)) return const SizedBox.shrink();
              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton.icon(
                    key: const Key('detail-add-to-cart'),
                    onPressed: _adding ? null : () => _add(product),
                    icon: const Icon(Icons.add_shopping_cart_outlined),
                    label: Text(_adding ? 'Agregando…' : 'Agregar al carrito'),
                  ),
                ),
              );
            },
          ),
    body: SafeArea(
      child: FutureBuilder<Product?>(
        future: _product,
        initialData: widget.preview?.id == widget.id ? widget.preview : null,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done &&
              !snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Cargando producto',
              ),
            );
          }
          if (snapshot.hasError) {
            return Center(
              child: FilledButton(
                onPressed: () => setState(() {
                  _product = widget.findProduct(widget.id);
                }),
                child: const Text('No pudimos cargarlo. Reintentar'),
              ),
            );
          }
          final product = snapshot.data;
          if (product == null) {
            return const Center(
              child: Text('Este producto ya no está disponible.'),
            );
          }
          final header = <Widget>[
            ProductGallery(key: ValueKey(product.id), product: product),
            const SizedBox(height: 16),
            if (product.availablePairs != null &&
                product.availablePairs! > 0 &&
                product.availablePairs! <= 5) ...[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xfffff3cd),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xffffeeba)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.local_fire_department,
                      color: Color(0xff856404),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '¡Últimas unidades! Solo quedan ${product.availablePairs} pares en inventario.',
                        style: const TextStyle(
                          color: Color(0xff856404),
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            Text(
              product.name,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 12),
            Text(
              '${product.indicativePrice.toStringAsFixed(2)} ${product.currency}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('Verás el total antes de confirmar.'),
                TextButton.icon(
                  onPressed: _showSizeGuide,
                  icon: const Icon(Icons.straighten, size: 16),
                  label: const Text('Guía de tallas'),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ];
          final footer = <Widget>[
            SectionPanel(
              title: 'Detalles',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (product.availablePairs != null) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Disponibilidad', style: TextStyle(color: Color(0xff625f59))),
                        Text(
                          product.availablePairs == 0
                              ? 'Agotado'
                              : '${product.availablePairs} ${product.availablePairs == 1 ? "par" : "pares"}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (product.attributes.isNotEmpty) ...[
                    for (final value in product.attributes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(value.attribute, style: const TextStyle(color: Color(0xff625f59))),
                            Text(value.value, style: const TextStyle(fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                  ] else ...[
                    const Text(
                      'Modelo estándar de calzado artesanal.',
                      style: TextStyle(color: Color(0xff625f59)),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (product.description.trim().isNotEmpty)
              ExpansionTile(
                key: PageStorageKey('product-information-${product.id}'),
                title: const Text('Información del producto'),
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 20),
                expandedAlignment: Alignment.centerLeft,
                expansionAnimationStyle: AnimationStyle(
                  duration: AppMotion.stateChange(context),
                  reverseDuration: AppMotion.feedback(context),
                  curve: Curves.easeOutCubic,
                ),
                children: [Text(product.description)],
              )
            else
              const Text('Descripción no disponible.'),
            const SizedBox(height: 16),
            const SectionPanel(
              title: 'Garantías y Beneficios',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.local_shipping_outlined,
                        size: 20,
                        color: Color(0xff202223),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Envío a todo el Ecuador',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              'Entrega a domicilio en 24 a 48 horas con guía de rastreo.',
                              style: TextStyle(
                                color: Color(0xff625f59),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.verified_outlined,
                        size: 20,
                        color: Color(0xff202223),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '100% Cuero Genuino Ecuatoriano',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              'Elaboración artesanal de alta durabilidad y confort.',
                              style: TextStyle(
                                color: Color(0xff625f59),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.sync_outlined,
                        size: 20,
                        color: Color(0xff202223),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Garantía de cambio sin costo',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              'Primer cambio de talla gratis dentro de los primeros 7 días.',
                              style: TextStyle(
                                color: Color(0xff625f59),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ];
          if (_usesVariantSelector(product)) {
            return PurchaseSelectionSheet(
              key: ValueKey(product.templateId),
              product: product,
              reader: widget.variants!,
              embedded: true,
              header: header,
              footer: [const SizedBox(height: 24), ...footer],
              onAdd: (selection, variants) => widget.onAddSelection!(
                product.templateId!,
                selection,
                variants,
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [...header, ...footer],
          );
        },
      ),
    ),
  );
}
