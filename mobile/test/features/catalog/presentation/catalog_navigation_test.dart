import 'package:ecommerce_mobile/features/catalog/presentation/widgets/catalog_category_tabs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/catalog/application/catalog_repository.dart';
import 'package:ecommerce_mobile/features/catalog/application/list_products.dart';
import 'package:ecommerce_mobile/features/catalog/application/list_categories.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/category.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/catalog_view.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_tile.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/catalog_layout_menu.dart';
import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';

void main() {
  Future<void> show(
    WidgetTester tester,
    _Source source, {
    int categories = 2,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: appTheme(),
      home: Scaffold(
        body: CatalogView(
          listProducts: ListProducts(source),
          listCategories: ListCategories(_Categories(categories)),
          itemBuilder: (p, layout) => ProductTile(
            product: p,
            layout: layout,
            onAdd: () {},
            onOpen: () {},
          ),
        ),
      ),
    ),
  );
  testWidgets(
    'three layouts reuse loaded results and expose one action of each kind',
    (tester) async {
      final source = _Source();
      await show(tester, source);
      await tester.pumpAndSettle();
      for (final layout in CatalogLayout.values) {
        await tester.tap(find.byKey(const Key('catalog-layout')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(layout.label));
        await tester.pumpAndSettle();
        expect(
          tester.widget<ProductTile>(find.byType(ProductTile).first).layout,
          layout,
        );
        expect(source.calls, 1);
        expect(find.byKey(const ValueKey('view-product-1')), findsOneWidget);
        expect(find.byKey(const ValueKey('add-to-cart-1')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      expect(find.byTooltip('Página siguiente'), findsNothing);
    },
  );

  testWidgets(
    'category selection applies visible search draft and stays bounded',
    (tester) async {
      final source = _Source();
      await show(tester, source);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('catalog-search')), ' Café ');
      await tester.tap(find.byKey(const ValueKey('category-tab-2')));
      await tester.pumpAndSettle();
      expect(source.search, 'Café');
      expect(source.category, 2);
      expect(find.text('Búsqueda: Café'), findsOneWidget);
      await tester.tap(find.byKey(const Key('catalog-layout')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Colección'));
      await tester.pumpAndSettle();
      expect(source.calls, 2);
      expect(source.category, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('many categories stay reachable by scrolling horizontally', (
    tester,
  ) async {
    final source = _Source();
    await show(tester, source, categories: 20);
    await tester.pumpAndSettle();
    final category = find.byKey(const ValueKey('category-tab-20'));
    await tester.scrollUntilVisible(
      category,
      300,
      scrollable: find.descendant(
        of: find.byType(CatalogCategoryTabs),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.ensureVisible(category);
    await tester.pumpAndSettle();
    await tester.tap(category);
    await tester.pumpAndSettle();
    expect(source.category, 20);
    expect(tester.takeException(), isNull);
  });
}

class _Source implements CatalogRepository {
  int calls = 0;
  String? search;
  int? category;
  @override
  Future<List<Product>> list({
    required int offset,
    required int limit,
    int? categoryId,
    String? search,
    int? afterId,
  }) async {
    calls++;
    this.search = search;
    category = categoryId;
    return List.generate(
      3,
      (i) => Product(
        id: i + 1,
        name: 'Artículo ${i + 1}',
        indicativePrice: 12,
        currency: 'USD',
      ),
    );
  }
}

class _Categories implements CategoryReader {
  _Categories(this.count);
  final int count;
  @override
  Future<List<Category>> categories() async =>
      List.generate(count, (i) => Category(i + 1, 'Categoría ${i + 1}'));
}
