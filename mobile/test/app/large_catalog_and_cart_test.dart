import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/cart/domain/cart.dart';
import 'package:ecommerce_mobile/features/cart/presentation/pages/cart_page.dart';
import 'package:ecommerce_mobile/features/catalog/application/catalog_repository.dart';
import 'package:ecommerce_mobile/features/catalog/application/list_products.dart';
import 'package:ecommerce_mobile/features/catalog/application/find_product.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/catalog_view.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_thumbnail.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_tile.dart';
import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';

void main() {
  testWidgets(
    '10000-entry catalogue requests bounded pages and builds visible rows only',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = _LargeCatalogue();
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: CatalogView(
              listProducts: ListProducts(repository),
              itemBuilder: (p, layout) => ProductTile(
                product: p,
                layout: layout,
                onOpen: () {},
                onAdd: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(repository.cursors, [null]);
      expect(find.byType(ProductTile).evaluate().length, lessThan(20));
      final scroll = find.byKey(const Key('catalog-product-list'));
      // Reach the next page for the actual row height, including text/actions.
      for (var i = 0; i < 24 && repository.cursors.length == 1; i++) {
        await tester.drag(scroll, const Offset(0, -400));
        await tester.pumpAndSettle();
        expect(find.byType(ProductTile).evaluate().length, lessThan(20));
        expect(tester.takeException(), isNull);
      }
      expect(repository.cursors.length, greaterThan(1));
      expect(repository.cursors.skip(1).first, 20);
      expect(repository.returned, lessThan(150));
      expect(find.byTooltip('Página siguiente'), findsNothing);
      expect(find.byType(ProductTile).evaluate().length, lessThan(20));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'maximum cart loads thumbnails lazily and keeps total reachable',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final cart = Cart();
      for (var i = 1; i <= Cart.maxLines; i++) {
        cart.add(
          Product(
            id: i,
            name: 'Artículo $i',
            indicativePrice: 1,
            currency: 'USD',
          ),
        );
      }
      final reader = _Pictures();
      final findProduct = FindProduct(reader);
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: CartPage(
            cart: cart,
            onCheckout: () {},
            productPreviewBuilder: (p) => ProductThumbnail(
              id: p.id,
              name: p.name,
              findProduct: findProduct,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(reader.calls, lessThan(15));
      expect(find.text('100.00 USD'), findsOneWidget);
      expect(find.text('Revisar compra').hitTestable(), findsOneWidget);
      for (var i = 0; i < 8; i++) {
        await tester.drag(
          find
              .descendant(
                of: find.byType(ListView).first,
                matching: find.byType(Scrollable),
              )
              .first,
          const Offset(0, -400),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ProductThumbnail).evaluate().length, lessThan(15));
        expect(tester.takeException(), isNull);
      }
      expect(reader.calls, lessThan(Cart.maxLines));
      expect(find.text('Revisar compra').hitTestable(), findsOneWidget);
    },
  );
}

class _LargeCatalogue implements CatalogRepository {
  final cursors = <int?>[];
  int returned = 0;
  @override
  Future<List<Product>> list({
    required int offset,
    required int limit,
    int? categoryId,
    String? search,
    int? afterId,
  }) async {
    expect(limit, 21);
    expect(offset, 0);
    cursors.add(afterId);
    final start = afterId ?? 0;
    final count = (10000 - start).clamp(0, limit);
    returned += count;
    return List.generate(
      count,
      (i) => Product(
        id: start + i + 1,
        name: 'Artículo ${offset + i + 1} con nombre de catálogo',
        indicativePrice: 12,
      ),
    );
  }
}

class _Pictures implements ProductReader {
  int calls = 0;
  @override
  Future<Product?> find(int id) async {
    calls++;
    return Product(id: id, name: 'Artículo $id', indicativePrice: 1);
  }
}
