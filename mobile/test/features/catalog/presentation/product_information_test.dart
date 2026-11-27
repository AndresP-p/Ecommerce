import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';
import 'package:flutter/material.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/catalog/application/find_product.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/pages/product_page.dart';

void main() {
  testWidgets(
    'detail adds the fetched product once while the cart operation is pending',
    (tester) async {
      final saved = Completer<void>();
      final added = <Product>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: ProductPage(
            id: 1,
            findProduct: FindProduct(_Reader()),
            onAdd: (product) {
              added.add(product);
              return saved.future;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.byKey(const Key('detail-add-to-cart'));
      await tester.tap(button);
      await tester.pump();
      expect(added.single.id, 1);
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      saved.complete();
      await tester.pumpAndSettle();
      expect(added.length, 1);
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'product information expands without hiding the price or changing data',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: ProductPage(id: 1, findProduct: FindProduct(_Reader())),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('12.50 USD'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Información del producto'),
        200,
      );
      await tester.tap(find.text('Información del producto'));
      await tester.pumpAndSettle();
      expect(
        find.text('Descripción comercial real de la prueba.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Información del producto'));
      await tester.pumpAndSettle();
      expect(
        find.text('Descripción comercial real de la prueba.'),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );
}

class _Reader implements ProductReader {
  @override
  Future<Product?> find(int id) async => const Product(
    id: 1,
    name: 'Café',
    indicativePrice: 12.5,
    currency: 'USD',
    description: 'Descripción comercial real de la prueba.',
  );
}
