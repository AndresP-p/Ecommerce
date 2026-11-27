import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_tile.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/catalog_layout_menu.dart';
import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';

void main() {
  for (final layout in CatalogLayout.values) {
    testWidgets('new badge shares style and preserves actions in ${layout.name}', (tester) async {
      var added = 0;
      await tester.pumpWidget(MaterialApp(theme: appTheme(), home: Scaffold(body: SizedBox(width: 320,
        child: ProductTile(product: const Product(id: 7, name: 'Botín Alba', indicativePrice: 58, currency: 'USD', isNew: true),
          layout: layout, onAdd: () => added++, onOpen: () {}),
      ))));
      expect(find.text('Nuevo'), findsOneWidget);
      expect(find.byKey(const ValueKey('view-product-7')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('add-to-cart-7')));
      expect(added, 1);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('old products do not get a promotional badge', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ProductTile(
      product: const Product(id: 7, name: 'Botín Alba', indicativePrice: 58), onAdd: () {},
    ))));
    expect(find.text('Nuevo'), findsNothing);
  });
}
