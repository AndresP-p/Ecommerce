import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/catalog/application/catalog_repository.dart';
import 'package:ecommerce_mobile/features/catalog/application/list_categories.dart';
import 'package:ecommerce_mobile/features/catalog/application/list_products.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/category.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/catalog_view.dart';

void main() {
  testWidgets(
    'category tabs stay below search and apply its draft',
    (tester) async {
      final source = _Source();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              child: CatalogView(
                listProducts: ListProducts(source),
                listCategories: ListCategories(source),
                itemBuilder: (product, layout) => Text(product.name),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final search = tester.getRect(find.byKey(const Key('catalog-search')));
      final tab = tester.getRect(find.byKey(const ValueKey('category-tab-3')));
      expect(tab.top, greaterThanOrEqualTo(search.bottom));
      expect(find.byKey(const ValueKey('category-tab-3')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('catalog-search')), 'Alba');
      await tester.tap(find.byKey(const ValueKey('category-tab-3')));
      await tester.pumpAndSettle();
      expect(source.categoryId, 3);
      expect(source.search, 'Alba');
      expect(tester.takeException(), isNull);
    },
  );
}

class _Source implements CatalogRepository, CategoryReader {
  int? categoryId;
  String? search;
  @override
  Future<List<Category>> categories() async => [
    const Category(3, 'Casual'),
    const Category(4, 'Formal'),
  ];
  @override
  Future<List<Product>> list({
    required int offset,
    required int limit,
    int? categoryId,
    String? search,
    int? afterId,
  }) async {
    this.categoryId = categoryId;
    this.search = search;
    return [];
  }
}
