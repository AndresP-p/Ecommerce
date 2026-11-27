import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/catalog/application/catalog_repository.dart';
import 'package:ecommerce_mobile/features/catalog/application/list_categories.dart';
import 'package:ecommerce_mobile/features/catalog/application/list_products.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/category.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/catalog_view.dart';

void main() {
  testWidgets('catalog refresh fetches newly administered categories too', (
    tester,
  ) async {
    final source = _Source();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CatalogView(
            listProducts: ListProducts(source),
            listCategories: ListCategories(source),
            itemBuilder: (product, layout) => Text(product.name),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(source.categoryReads, 1);
    source.values = [const Category(3, 'Botines')];
    expect(find.byTooltip('Actualizar catálogo'), findsNothing);
    await tester.drag(
      find.byKey(const Key('catalog-refresh-empty')),
      const Offset(0, 350),
    );
    await tester.pumpAndSettle();
    expect(source.categoryReads, 2);
    expect(find.widgetWithText(TextButton, 'Botines'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _Source implements CatalogRepository, CategoryReader {
  int categoryReads = 0;
  List<Category> values = [];
  @override
  Future<List<Category>> categories() async {
    categoryReads++;
    return values;
  }

  @override
  Future<List<Product>> list({
    required int offset,
    required int limit,
    int? categoryId,
    String? search,
    int? afterId,
  }) async => [];
}
