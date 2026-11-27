import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';

import 'dart:async';

import 'package:ecommerce_mobile/features/catalog/application/list_categories.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/category.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/app/storefront_page.dart';
import 'package:ecommerce_mobile/features/catalog/application/catalog_repository.dart';
import 'package:ecommerce_mobile/features/catalog/application/find_product.dart';
import 'package:ecommerce_mobile/features/catalog/application/variant_reader.dart';
import 'package:ecommerce_mobile/features/catalog/application/list_products.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product_attribute_value.dart';

class Repository implements CatalogRepository {
  int calls = 0;
  int? selectedCategory;
  int? lastOffset;
  Completer<List<Product>> result = Completer();
  @override
  Future<List<Product>> list({
    required int offset,
    required int limit,
    int? categoryId,
    String? search,
    int? afterId,
  }) {
    calls++;
    selectedCategory = categoryId;
    lastOffset = offset;
    return result.future;
  }
}

class Categories implements CategoryReader {
  @override
  Future<List<Category>> categories() async => [const Category(3, 'Bebidas')];
}

class AssortedModel implements ProductReader, VariantReader {
  static const products = [
    Product(
      id: 31,
      availablePairs: 6,
      templateId: 7,
      name: 'Zapato 38',
      indicativePrice: 12.5,
      currency: 'USD',
      attributes: [
        ProductAttributeValue(
          attributeId: 1,
          attribute: 'Talla',
          valueId: 38,
          value: '38',
        ),
      ],
    ),
    Product(
      id: 32,
      availablePairs: 6,
      templateId: 7,
      name: 'Zapato 39',
      indicativePrice: 15,
      currency: 'USD',
      attributes: [
        ProductAttributeValue(
          attributeId: 1,
          attribute: 'Talla',
          valueId: 39,
          value: '39',
        ),
      ],
    ),
  ];

  @override
  Future<Product?> find(int id) async =>
      products.singleWhere((p) => p.id == id);

  @override
  Future<List<Product>> listVariants(
    int templateId, {
    int? afterId,
    int limit = 50,
  }) async {
    expect(templateId, 7);
    return products.where((p) => p.id > (afterId ?? 0)).take(limit).toList();
  }
}

void main() {
  testWidgets(
    'model selection reaches the cart as two independently priced lines',
    (tester) async {
      final repository = Repository()..result.complete(AssortedModel.products);
      final model = AssortedModel();
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: StorefrontPage(
            listProducts: ListProducts(repository),
            findProduct: FindProduct(model),
            variants: model,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('view-product-31')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Media docena'),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Media docena'));
      await tester.pumpAndSettle();
      for (final id in [31, 32]) {
        final chip = find.byKey(ValueKey('size-$id'));
        await tester.scrollUntilVisible(chip, 120);
        await tester.tap(chip);
        await tester.pumpAndSettle();
      }
      for (final (size, count) in [(38, 2), (39, 4)]) {
        final plus = find.byTooltip('Sumar un par a $size');
        await tester.scrollUntilVisible(plus, 100);
        for (var index = 1; index < count; index++) {
          await tester.tap(plus);
          await tester.pumpAndSettle();
        }
      }
      await tester.tap(find.text('Agregar al carrito'));
      await tester.pumpAndSettle();
      expect(find.text('Detalle del producto'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Ver carrito'));
      await tester.pumpAndSettle();
      expect(find.text('Subtotal: 25.00 USD'), findsOneWidget);
      expect(find.text('Subtotal: 60.00 USD'), findsOneWidget);
      expect(find.text('85.00 USD'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('loading, error, retry and real product data remain distinct', (
    tester,
  ) async {
    final repository = Repository();
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: StorefrontPage(listProducts: ListProducts(repository)),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump();
    expect(repository.calls, 1);
    repository.result.completeError(const CatalogUnavailable());
    await tester.pumpAndSettle();
    expect(find.text('Reintentar'), findsOneWidget);
    repository.result = Completer();
    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    expect(repository.calls, 2);
    repository.result.complete([
      const Product(
        id: 1,
        name: 'Café real',
        indicativePrice: 12.5,
        currency: 'USD',
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Café real'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('add-to-cart-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('add-to-cart-1')));
    await tester.pump();
    await tester.tap(find.byTooltip('Ver carrito'));
    await tester.pumpAndSettle();
    expect(find.text('Subtotal: 12.50 USD'), findsOneWidget);
    await tester.tap(find.byTooltip('Aumentar cantidad de Café real'));
    await tester.pump();
    expect(find.text('Subtotal: 25.00 USD'), findsOneWidget);
    await tester.tap(find.byTooltip('Quitar Café real'));
    await tester.pump();
    expect(find.text('Tu carrito está vacío.'), findsOneWidget);

    expect(find.text('Reintentar'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('empty result is not a connection failure', (tester) async {
    final repository = Repository()..result.complete([]);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: StorefrontPage(listProducts: ListProducts(repository)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No hay productos para mostrar.'), findsOneWidget);
    expect(find.text('Reintentar'), findsNothing);
  });
  testWidgets('category selection reaches use case and resets pagination', (
    tester,
  ) async {
    final repository = Repository()..result.complete([]);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: StorefrontPage(
          listProducts: ListProducts(repository),
          listCategories: ListCategories(Categories()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bebidas').last);
    await tester.pumpAndSettle();
    expect(repository.selectedCategory, 3);
    expect(repository.lastOffset, 0);
    expect(find.text('No hay productos para mostrar.'), findsOneWidget);
  });
}
